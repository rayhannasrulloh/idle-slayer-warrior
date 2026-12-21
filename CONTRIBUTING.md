# Contributing to IDLE SLAYER WARRIOR

Thanks for helping out! Both code and pixel-art contributions are welcome.

## Licensing Agreement

By submitting a Pull Request, you agree that:
- Code/config/docs contributions are licensed under the **MIT License** (`LICENSE`).
- Original art/audio contributions under `art_source/` or `godot/assets/` are dedicated to the public domain under **CC0 1.0** (`LICENSE-ASSETS`).
- Do **not** submit ripped, AI-cloned, or copyrighted assets/names from other games.

## Code Guidelines

- Godot version: **4.6.2** (`Compatibility` renderer, **Thread Support OFF** for web compatibility).
- Keep the game working in `LOCAL_ONLY` mode when `SUPABASE_URL` is empty.
- Add or update headless unit tests in `godot/tests/` for math, `BigNumber`, progression, or combine logic.
- Avoid `instantiate()`/`queue_free()` per hit inside combat loops — use object pooling.
- All currency/damage quantities that can exceed `1e15` must use `BigNumber`.

## Pixel Art Guidelines

- Follow canvas sizes, tag names, and the 32-color palette in [docs/ASSET_SPEC.md](docs/ASSET_SPEC.md).
- Commit **both** the source `.aseprite` file (in `art_source/`) and its exported `.png`/`.json` (in `godot/assets/`).
- No paid Aseprite required — **LibreSprite** and direct PNG edits are welcome.
