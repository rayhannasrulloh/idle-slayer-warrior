class_name BigNumber
extends RefCounted
## Arbitrary-exponent decimal number for idle RPG scaling past int64 / 1e308.
## Normalized invariant: (m == 0.0 and e == 0) OR (1.0 <= abs(m) < 10.0).

const SUFFIXES: PackedStringArray = ["", "K", "M", "B", "T", "Qa", "Qi", "Sx"]
const MAX_SIG_DIFF: int = 15
const LN10: float = 2.302585092994046

## Display preference set by GameSettings: values from 1,000 up show as 1.23e4
## instead of 12.3K. Display only; never affects math.
static var scientific_notation: bool = false

var m: float = 0.0
var e: int = 0


func _init(mantissa: float = 0.0, exponent: int = 0) -> void:
	m = mantissa
	e = exponent
	_normalize()


func _normalize() -> void:
	if m == 0.0 or is_nan(m) or is_inf(m):
		m = 0.0
		e = 0
		return
	var abs_m: float = absf(m)
	if abs_m < 1.0 or abs_m >= 10.0:
		var shift: int = int(floor(log(abs_m) / LN10))
		if shift != 0:
			m /= pow(10.0, float(shift))
			e += shift
	# Correct rare float rounding drift at boundaries (e.g., 9.999999999999998 or 10.0).
	if absf(m) >= 10.0:
		m *= 0.1
		e += 1
	elif absf(m) < 1.0:
		m *= 10.0
		e -= 1


static func zero() -> BigNumber:
	return BigNumber.new(0.0, 0)


static func one() -> BigNumber:
	return BigNumber.new(1.0, 0)


static func from_float(val: float) -> BigNumber:
	if val == 0.0 or is_nan(val) or is_inf(val):
		return BigNumber.zero()
	return BigNumber.new(val, 0)


static func from_parts(mantissa: float, exponent: int) -> BigNumber:
	return BigNumber.new(mantissa, exponent)


static func from_dict(d: Variant) -> BigNumber:
	if d is Dictionary:
		return BigNumber.new(float(d.get("m", 0.0)), int(d.get("e", 0)))
	if d is float or d is int:
		return BigNumber.from_float(float(d))
	return BigNumber.zero()


func to_dict() -> Dictionary:
	return { "m": m, "e": e }


func to_float() -> float:
	if m == 0.0:
		return 0.0
	if e > 300:
		return INF if m > 0.0 else -INF
	if e < -300:
		return 0.0
	return m * pow(10.0, float(e))


func is_zero() -> bool:
	return m == 0.0


func clone() -> BigNumber:
	return BigNumber.new(m, e)


func add(other: BigNumber) -> BigNumber:
	if other == null or other.is_zero():
		return clone()
	if is_zero():
		return other.clone()
	var diff: int = e - other.e
	if diff > MAX_SIG_DIFF:
		return clone()
	if diff < -MAX_SIG_DIFF:
		return other.clone()
	if diff >= 0:
		return BigNumber.new(m + other.m * pow(10.0, float(-diff)), e)
	return BigNumber.new(m * pow(10.0, float(diff)) + other.m, other.e)


func sub(other: BigNumber) -> BigNumber:
	if other == null or other.is_zero():
		return clone()
	if is_zero():
		return BigNumber.new(-other.m, other.e)
	var diff: int = e - other.e
	if diff > MAX_SIG_DIFF:
		return clone()
	if diff < -MAX_SIG_DIFF:
		return BigNumber.new(-other.m, other.e)
	if diff >= 0:
		return BigNumber.new(m - other.m * pow(10.0, float(-diff)), e)
	return BigNumber.new(m * pow(10.0, float(diff)) - other.m, other.e)


func sub_clamped(other: BigNumber) -> BigNumber:
	var res: BigNumber = sub(other)
	if res.m < 0.0:
		return BigNumber.zero()
	return res


func mul(other: BigNumber) -> BigNumber:
	if other == null or is_zero() or other.is_zero():
		return BigNumber.zero()
	return BigNumber.new(m * other.m, e + other.e)


func mul_float(factor: float) -> BigNumber:
	if is_zero() or factor == 0.0 or is_nan(factor) or is_inf(factor):
		return BigNumber.zero()
	return mul(BigNumber.from_float(factor))


func div(other: BigNumber) -> BigNumber:
	if other == null or other.is_zero() or is_zero():
		return BigNumber.zero()
	return BigNumber.new(m / other.m, e - other.e)


func div_float(divisor: float) -> BigNumber:
	if divisor == 0.0 or is_nan(divisor) or is_inf(divisor) or is_zero():
		return BigNumber.zero()
	return div(BigNumber.from_float(divisor))


static func pow_base(base: float, power: float) -> BigNumber:
	if base <= 0.0:
		return BigNumber.zero()
	var log10_val: float = power * (log(base) / LN10)
	var exp_int: int = int(floor(log10_val))
	var mant: float = pow(10.0, log10_val - float(exp_int))
	return BigNumber.new(mant, exp_int)


func pow_int(n: int) -> BigNumber:
	if n == 0:
		return BigNumber.one()
	if is_zero():
		return BigNumber.zero()
	if n < 0:
		return BigNumber.one().div(pow_int(-n))
	var result: BigNumber = BigNumber.one()
	var base: BigNumber = clone()
	var exp_left: int = n
	while exp_left > 0:
		if (exp_left & 1) == 1:
			result = result.mul(base)
		base = base.mul(base)
		exp_left >>= 1
	return result


func floor_val() -> BigNumber:
	if is_zero():
		return BigNumber.zero()
	if e < 0:
		return BigNumber.zero() if m > 0.0 else BigNumber.new(-1.0, 0)
	if e > MAX_SIG_DIFF:
		return clone()
	return BigNumber.from_float(floor(to_float()))


func cmp(other: BigNumber) -> int:
	if other == null:
		return 1 if m > 0.0 else (-1 if m < 0.0 else 0)
	var sa: int = 0 if m == 0.0 else (1 if m > 0.0 else -1)
	var sb: int = 0 if other.m == 0.0 else (1 if other.m > 0.0 else -1)
	if sa != sb:
		return 1 if sa > sb else -1
	if sa == 0:
		return 0
	if e != other.e:
		# 9.99999999999999e0 is a 10 that lost its last digit to repeated subtraction;
		# without this a player with exactly 10 Diamonds could not pay 10.
		if absi(e - other.e) == 1:
			var gap: float = m * 10.0 - other.m if e > other.e else m - other.m * 10.0
			if absf(gap) <= 1e-11:
				return 0
		var gt_exp: bool = e > other.e
		return (1 if gt_exp else -1) * sa
	var diff: float = m - other.m
	if absf(diff) <= 1e-12:
		return 0
	return 1 if diff > 0.0 else -1


func eq(other: BigNumber) -> bool: return cmp(other) == 0
func gt(other: BigNumber) -> bool: return cmp(other) > 0
func gte(other: BigNumber) -> bool: return cmp(other) >= 0
func lt(other: BigNumber) -> bool: return cmp(other) < 0
func lte(other: BigNumber) -> bool: return cmp(other) <= 0


static func max_val(a: BigNumber, b: BigNumber) -> BigNumber:
	return a.clone() if a.gte(b) else b.clone()


static func min_val(a: BigNumber, b: BigNumber) -> BigNumber:
	return a.clone() if a.lte(b) else b.clone()


static func _suffix_for_group(group: int) -> String:
	if group < SUFFIXES.size():
		return SUFFIXES[group]
	var idx: int = group - SUFFIXES.size()
	if idx < 676:
		var c1: String = String.chr(97 + int(idx / 26))
		var c2: String = String.chr(97 + (idx % 26))
		return c1 + c2
	return ""


func format(decimals: int = 2) -> String:
	if is_zero():
		return "0"
	var sign_str: String = "-" if m < 0.0 else ""
	var abs_m: float = absf(m)
	if e < 3:
		if e < -2:
			return "%s%.2fe%d" % [sign_str, abs_m, e]
		var val: float = abs_m * pow(10.0, float(e))
		if is_equal_approx(val, round(val)) or val >= 100.0:
			return "%s%d" % [sign_str, int(round(val))]
		return ("%s%." + str(decimals) + "f") % [sign_str, val]

	if scientific_notation:
		return _format_scientific(sign_str, abs_m, e, decimals)

	var group: int = int(e / 3)
	var rem: int = e % 3
	var scaled: float = abs_m * pow(10.0, float(rem))
	var round_mult: float = pow(10.0, float(decimals))
	scaled = round(scaled * round_mult) / round_mult
	if scaled >= 1000.0:
		scaled *= 0.001
		group += 1

	var suffix: String = _suffix_for_group(group)
	if suffix.is_empty():
		return "%s%.2fe%d" % [sign_str, abs_m, e]

	var shown_dec: int = decimals
	if scaled >= 100.0:
		shown_dec = 0
	elif scaled >= 10.0 and decimals > 1:
		shown_dec = 1
	return ("%s%." + str(shown_dec) + "f%s") % [sign_str, scaled, suffix]


static func _format_scientific(sign_str: String, abs_m: float, exp10: int, decimals: int) -> String:
	var dec: int = maxi(decimals, 1)
	var round_mult: float = pow(10.0, float(dec))
	var mant: float = round(abs_m * round_mult) / round_mult
	var ex: int = exp10
	if mant >= 10.0:
		mant *= 0.1
		ex += 1
	return ("%s%." + str(dec) + "fe%d") % [sign_str, mant, ex]


func _to_string() -> String:
	return format()
