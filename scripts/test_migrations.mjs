// Runs every SQL migration, in order, on an in-memory Postgres (PGlite) with a
// stub of Supabase's `auth` schema, then checks the rules the server must hold.
//   npm install --prefix <dir> @electric-sql/pglite
//   node scripts/test_migrations.mjs <dir>
import { readFileSync, readdirSync } from "node:fs";
import { join, resolve, dirname } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const modDir = resolve(process.argv[2] ?? ".");
const { PGlite } = await import(pathToFileURL(join(modDir, "node_modules/@electric-sql/pglite/dist/index.js")).href);
const db = new PGlite();
let passed = 0, failed = 0;
const check = (cond, msg) => { cond ? passed++ : (failed++, console.log("  FAIL:", msg)); };
const one = async (sql, args = []) => (await db.query(sql, args)).rows[0];

await db.exec(`
  create role anon; create role authenticated;
  create schema auth;
  create table auth.users (id uuid primary key, created_at timestamptz not null default now());
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('request.jwt.claim.sub', true), '')::uuid $$;
  grant usage on schema auth, public to anon, authenticated;
  grant execute on function auth.uid() to anon, authenticated;
`);
const dir = join(root, "supabase/migrations");
const files = readdirSync(dir).filter((f) => f.endsWith(".sql")).sort();
for (const f of files) await db.exec(readFileSync(join(dir, f), "utf8"));
// Applying the newest migration twice must be safe: the owner pastes it by hand.
await db.exec(readFileSync(join(dir, files.at(-1)), "utf8"));
console.log(`applied ${files.length} migrations`);

const asUser = async (uid, sql, args = [], role = "authenticated") => {
  // One transaction per request, like PostgREST, so set_config(..., true) stays local.
  return db.transaction(async (tx) => {
    await tx.query("select set_config('request.jwt.claim.sub', $1, true)", [uid]);
    await tx.exec(`set local role ${role}`);
    return (await tx.query(sql, args)).rows;
  });
};
const attempt = async (...a) => { try { return { rows: await asUser(...a) }; } catch (e) { return { error: e.message }; } };
const save = (uid, state) => attempt(uid,
  `insert into player_saves (user_id, save_version, state_json) values ($1, 6, $2)
   on conflict (user_id) do update set state_json = excluded.state_json, save_version = excluded.save_version`, [uid, state]);
const rpc = async (uid, call, args = []) => {
  const r = await attempt(uid, `select ${call} as r`, args);
  return r.error ? r : r.rows[0].r;
};
const stateOf = async (uid) => (await one("select state_json s from player_saves where user_id = $1", [uid])).s;
const raw = async (sql, args) => { // bypass triggers to move the clock
  await db.exec("set session_replication_role = replica");
  await db.query(sql, args);
  await db.exec("set session_replication_role = origin");
};
const bn = (m, e = 0) => ({ m, e });
const newUser = async (n, ageDays = 30) => {
  const id = `00000000-0000-4000-8000-${String(n).padStart(12, "0")}`;
  await db.query("insert into auth.users values ($1, now() - $2 * interval '1 day')", [id, ageDays]);
  return id;
};
const base = (o = {}) => ({
  version: 6, gold: bn(5, 9), diamonds: bn(3, 2), shards: bn(1, 1), exp: bn(0), level: 90,
  stage: 120, max_stage_reached: 120, wave_kills: 3, promotion_rank: 4, bosses_defeated: 119,
  enhance_levels: { atk: 200 }, growth_alloc: { luk: 10 }, ascensions: 0, embers: 0, ember_nodes: {}, ...o,
});

// --- Older clients keep working -------------------------------------------
const old = await newUser(1);
const v5 = base({ version: 5 });
delete v5.ascensions; delete v5.embers; delete v5.ember_nodes;
check(!(await save(old, v5)).error, "a v0.3 save without Ascension fields is accepted");
check(!(await save(old, v5)).error, "a v0.3 client can save again");
check((await stateOf(old)).ascensions === 0, "the trigger fills in the missing fields");

// --- Edited Embers are ignored ---------------------------------------------
const a = await newUser(2);
await save(a, base({ embers: 999999, ascensions: 50, ember_nodes: { gilded_ash: 40 } }));
let s = await stateOf(a);
check(s.embers === 0 && s.ascensions === 0 && !s.ember_nodes.gilded_ash, "Embers edited into a save are ignored");
check(!!(await attempt(a, "update ascension_ledger set embers = 5")).error, "clients cannot write the ledger");
check(!!(await attempt(a, "insert into ascension_ledger (user_id, embers) values ($1, 5)", [a])).error, "clients cannot insert into the ledger");
check(!!(await attempt(a, "select rpc_ascend(0)", [], "anon")).error, "anon cannot ascend");

// --- Ascend ----------------------------------------------------------------
check((await rpc(a, "rpc_buy_ember_node('gilded_ash', 0)")).error === "INSUFFICIENT_EMBERS", "no Embers before the first Ascension");
let r = await rpc(a, "rpc_ascend(0)");
check(r.ok && r.embers_gained === 14 && r.embers === 14 && r.ascensions === 1 && r.start_stage === 1, `Stage 120 pays 14 Embers: ${JSON.stringify(r)}`);
s = await stateOf(a);
check(s.stage === 1 && s.wave_kills === 0 && Number(s.gold.m) === 0 && Object.keys(s.enhance_levels).length === 0, "stage, wave, Gold and enhancements reset");
check(s.max_stage_reached === 120 && s.level === 90 && s.promotion_rank === 4 && s.embers === 14 && Number(s.diamonds.m) === 3, "the rest is kept");

// --- One run pays once -----------------------------------------------------
check((await rpc(a, "rpc_ascend(0)")).error === "STALE_RUN", "a repeated request is refused");
check((await rpc(a, "rpc_ascend(1)")).error === "STAGE_TOO_LOW", "the new run has to reach the unlock stage");
check((await save(a, base())).error?.includes("STALE_RUN"), "a save from before the Ascension is refused");
check((await save(a, v5)).error?.includes("STALE_RUN"), "an old client cannot bring the finished run back");
check((await stateOf(a)).stage === 1, "the refused save changed nothing");
await save(a, base({ ascensions: 1 }));
check((await rpc(a, "rpc_ascend(1)")).error === "TOO_SOON", "an edited stage right after an Ascension is refused");
await raw("update ascension_ledger set last_ascended_at = now() - interval '1 day' where user_id = $1", [a]);
await save(a, base({ ascensions: 1, stage: 500 }));
r = await rpc(a, "rpc_ascend(1)");
check(r.ok && r.from_stage === 120, "the stage is limited by the lifetime best");

// --- Nodes -----------------------------------------------------------------
r = await rpc(a, "rpc_buy_ember_node('gilded_ash', 0)");
check(r.ok && r.embers === 27 && r.ember_nodes.gilded_ash === 1, `first level costs 1: ${JSON.stringify(r)}`);
check((await stateOf(a)).ember_nodes.gilded_ash === 1, "the save shows the new node");
r = await rpc(a, "rpc_buy_ember_node('gilded_ash', 0)");
check(r.error === "LEVEL_CHANGED" && r.ember_nodes.gilded_ash === 1, "a retry does not buy twice and returns the true level");
r = await rpc(a, "rpc_buy_ember_node('gilded_ash', 1)");
check(r.ok && r.embers === 24, "second level costs 3");
check((await rpc(a, "rpc_buy_ember_node('nope', 0)")).error === "UNKNOWN_NODE", "unknown nodes are refused");
await raw("update ascension_ledger set embers = 100000, ember_nodes = '{}' where user_id = $1", [a]);
const defs = JSON.parse(readFileSync(join(root, "godot/data/ascension.json"), "utf8"));
for (const n of defs.nodes) {
  let lv = 0, spent = 0, res;
  const before = Number((await one("select embers e from ascension_ledger where user_id = $1", [a])).e);
  while ((res = await rpc(a, "rpc_buy_ember_node($1, $2)", [n.id, lv])).ok) lv++;
  for (let i = 0; i < n.max_level; i++) spent += n.cost_base + n.cost_step * i;
  check(lv === n.max_level && res.error === "MAX_LEVEL" && before - res.embers === spent, `${n.id}: max level and total cost match ascension.json`);
  const eff = Number((await one("select ember_effect($1, $2) v", [{ [n.id]: lv + 5 }, n.effect])).v);
  check(Math.abs(eff - n.per_level * n.max_level) < 1e-9, `${n.id}: effect matches ascension.json`);
}
await save(a, base({ ascensions: 2, embers: 7 }));
await raw("update ascension_ledger set last_ascended_at = now() - interval '1 day' where user_id = $1", [a]);
check((await rpc(a, "rpc_ascend(2)")).start_stage === 61, "Long Stride moves the start stage");
for (const [stage, want] of [[100, 10], [150, 26], [200, 72], [1000, null], [1500, null]]) {
  const u = await newUser(100 + stage);
  await save(u, base({ stage, max_stage_reached: stage }));
  r = await rpc(u, "rpc_ascend(0)");
  const cap = Math.min(stage, 1000) - defs.unlock_stage;
  check(r.ok && r.embers_gained === (want ?? Math.floor(defs.ember_base * defs.ember_growth ** cap)), `Embers at Stage ${stage}: ${JSON.stringify(r)}`);
}

// --- Offline reward --------------------------------------------------------
const claim = async (n, nodes, sec) => {
  const u = await newUser(n);
  await save(u, base({ stage: 60, max_stage_reached: 60 }));
  await raw("insert into ascension_ledger (user_id, ember_nodes) values ($1, $2)", [u, nodes]);
  await save(u, base({ stage: 60, max_stage_reached: 60 }));
  await raw("update player_saves set last_seen_at = now() - $2 * interval '1 second' where user_id = $1", [u, sec]);
  await save(u, base({ stage: 60, max_stage_reached: 60 })); // banks the gap, like the client's flush
  return rpc(u, "rpc_claim_offline_reward()");
};
const val = (b) => Number(b.m) * 10 ** Number(b.e);
const near = (x, y) => Math.abs(x / y - 1) < 1e-6;
const plain = await claim(3, {}, 90000);
const boosted = await claim(4, { gilded_ash: 5, ember_lore: 2, shardglow: 10 }, 90000);
const longer = await claim(5, { banked_coals: 4 }, 90000);
const clientCap = Number(readFileSync(join(root, "godot/src/systems/OfflineProgress.gd"), "utf8").match(/MAX_OFFLINE_SEC: int = (\d+)/)[1]);
check(plain.elapsed_sec === 64800 && clientCap === 64800, "18 h cap without nodes, same as the client");
check(near(val(boosted.gold) / val(plain.gold), 2.0), "Gilded Ash Lv.5 doubles offline Gold");
check(near(val(boosted.exp) / val(plain.exp), 1.3), "Ember Lore Lv.2 gives +30% offline EXP");
check(val(plain.shards) === 37 && val(boosted.shards) === 75, `Shardglow Lv.10 doubles offline Shards: ${val(plain.shards)}, ${val(boosted.shards)}`);
check(longer.elapsed_sec === 79200, "Banked Coals raises the cap to 22 h");
// The client computes the same numbers; test_runner.gd checks these constants too.
console.log("offline reference (Stage 60, rank 4, LUK 10, 18 h, nodes 5/2/10):", JSON.stringify([boosted.gold, boosted.exp, boosted.shards]));

// --- Leaderboard -----------------------------------------------------------
const lb = (uid, stage, asc) => attempt(uid,
  `insert into leaderboard_entries (user_id, display_name, max_stage_reached, level, bosses_defeated${asc === undefined ? "" : ", ascensions"})
   values ($1, 'Tester', $2, 1, 0${asc === undefined ? "" : ", " + asc}) on conflict (user_id) do update set max_stage_reached = excluded.max_stage_reached`, [uid, stage]);
check(!(await lb(a, 120, 99)).error, "leaderboard entry accepted");
check((await one("select ascensions x from leaderboard_entries where user_id = $1", [a])).x === 3, "the Ascension count comes from the ledger");
check(!(await lb(old, 120)).error, "an old client can still post its entry");
check(!!(await lb(old, 121)).error, "entries still cannot exceed the save");

// --- Rules from earlier migrations -----------------------------------------
check((await save(old, { ...v5, diamonds: bn(1, 9) })).error?.includes("diamonds"), "Diamond growth limit still applies");
check((await save(old, { ...v5, max_stage_reached: 900 })).error?.includes("max_stage_reached"), "stage growth limit still applies");
check((await rpc(old, "rpc_summon('weapon', 1)")).ok && (await rpc(old, "rpc_claim_daily('login')")).ok, "summon and daily claim still work");
s = await stateOf(a);
await rpc(a, "rpc_summon('skill', 1)");
check((await stateOf(a)).embers === s.embers && (await stateOf(a)).ascensions === 3, "summoning keeps the Ascension fields");

// --- Skill pool (0010) -----------------------------------------------------
const u10 = await newUser(6);
const OLD_POOL = ["ember_arc", "frost_lance", "cinder_burst", "static_chain", "gale_tempo", "iron_resolve", "battle_trance", "last_stand"];
await raw("insert into player_saves (user_id, save_version, state_json) values ($1, 6, $2)", [u10, base({ diamonds: bn(1, 9), skill_levels: { ember_arc: 1 } })]);
const pulls = async (args) => {
  const seen = {};
  for (let i = 0; i < 60; i++) {
    const p = await rpc(u10, `rpc_summon(${args})`);
    for (const [k, v] of Object.entries(p.results ?? {})) seen[k] = (seen[k] ?? 0) + v;
  }
  return seen;
};
let seen = await pulls("p_kind => 'skill', p_count => 10");
check(Object.values(seen).reduce((x, y) => x + y, 0) === 600 && Object.keys(seen).every((k) => OLD_POOL.includes(k)), "older clients only get the eight skills they know");
seen = await pulls("p_kind => 'skill', p_count => 10, p_pool => 2");
const skills = JSON.parse(readFileSync(join(root, "godot/data/skills.json"), "utf8")).skills;
check(Object.keys(seen).every((k) => skills.some((x) => x.id === k)), "pool 2 only contains known skills");
check(["windshear_fan", "hoarfrost_ring", "still_waters"].every((k) => seen[k] > 20), `new skills are pulled: ${JSON.stringify(seen)}`);
check((await rpc(u10, "rpc_summon(p_kind => 'weapon', p_count => 10, p_pool => 2)")).ok, "weapon pulls accept p_pool");
s = await stateOf(u10);
check(s.skill_levels.ember_arc <= 50 && Number(s.shards.e) >= 1, "Lv.50 cap still converts extras into Shards");

// --- Weekly Rift (0011) ----------------------------------------------------
const u11 = await newUser(7);
const week = (await one("select floor((extract(epoch from now()) + 25200 - 345600) / 604800)::integer w")).w;
check((await one("select extract(isodow from (to_timestamp($1::bigint * 604800 + 345600 - 25200) at time zone 'UTC') + interval '7 hours')::int d", [week])).d === 1, "Rift weeks start on a Monday in WIB");
await raw("insert into player_saves (user_id, save_version, state_json) values ($1, 6, $2)", [u11, base({ diamonds: bn(1, 2), max_stage_reached: 29 })]);
check((await rpc(u11, `rpc_rift_result(${week}, 9)`)).error === "LOCKED", "the Rift is locked before Stage 30");
await raw("update player_saves set state_json = state_json || '{\"max_stage_reached\": 30}' where user_id = $1", [u11]);
let rr = await rpc(u11, `rpc_rift_result(${week - 1}, 9)`);
check(rr.error === "WEEK_CHANGED" && rr.week === week && rr.best === 0, `last week's result is refused: ${JSON.stringify(rr)}`);
rr = await rpc(u11, `rpc_rift_result(${week}, 3)`);
check(rr.ok && rr.reward_dia === 30 && rr.tiers === 2, `3 layers pay two tiers: ${JSON.stringify(rr)}`);
rr = await rpc(u11, `rpc_rift_result(${week}, 3)`);
check(rr.ok && rr.reward_dia === 0, "a repeated report pays nothing");
rr = await rpc(u11, `rpc_rift_result(${week}, 1)`);
check(rr.best === 3 && rr.tiers === 2, "a worse result does not lower the best");
rr = await rpc(u11, `rpc_rift_result(${week}, 9999)`);
check(rr.best === 10 && rr.reward_dia === 30, "layers are capped and the last tier is paid once");
s = await stateOf(u11);
check(Math.abs(s.diamonds.m * 10 ** s.diamonds.e - 160) < 1e-6 && s.rift_tiers === 3 && s.rift_week === week, "one week pays 60 Diamonds in total");
check("error" in (await attempt(u11, "insert into rift_results values ($1, 1, 10, 0)", [u11])), "clients cannot write results");
check((await attempt(u10, "select * from rift_results")).rows.length === 0, "results of other players are hidden");
check("error" in (await attempt(u11, `select rpc_rift_result(${week}, 1)`, [], "anon")), "anon cannot report a result");
await raw("update player_saves set state_json = jsonb_set(state_json, '{diamonds}', '{\"m\": 9.99999999999999, \"e\": 0}') where user_id = $1", [u11]);
check((await rpc(u11, "rpc_summon(p_kind => 'weapon', p_count => 1)")).ok, "10 Diamonds with a rounding error still pay 10");
const cmp = async (a, b) => (await one("select bn_cmp($1::jsonb, $2::jsonb) c", [JSON.stringify(a), JSON.stringify(b)])).c;
check((await cmp(bn(9.9, 0), bn(1, 1))) === -1 && (await cmp(bn(1, 1), bn(9.9, 0))) === 1 && (await cmp(bn(1, 3), bn(9.99999999999999, 1))) === 1, "real differences still count");

console.log(`${passed} passed, ${failed} failed`);
process.exit(failed ? 1 : 0);
