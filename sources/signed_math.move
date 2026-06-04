module sui_clmm_package::signed_math;

/// Signed 32-bit semantic value stored with unsigned Move primitives. The zero value is always normalized to `negative = false`.
public struct I32 has copy, drop, store {
    value: u32,
    negative: bool,
}

/// Signed 128-bit semantic value stored with unsigned Move primitives. The zero value is always normalized to `negative = false`.
public struct I128 has copy, drop, store {
    value: u128,
    negative: bool,
}

/// Signed 256-bit semantic value stored with unsigned Move primitives. The zero value is always normalized to `negative = false`.
public struct I256 has copy, drop, store {
    value: u256,
    negative: bool,
}

/// Create a normalized signed 32-bit semantic value.
public fun new_i32(value: u32, negative: bool): I32 {
    I32 {
        value,
        negative: negative && value != 0,
    }
}

/// Create a normalized signed 128-bit semantic value.
public fun new_i128(value: u128, negative: bool): I128 {
    I128 {
        value,
        negative: negative && value != 0,
    }
}

/// Create a normalized signed 256-bit semantic value.
public fun new_i256(value: u256, negative: bool): I256 {
    I256 {
        value,
        negative: negative && value != 0,
    }
}

/// Return signed zero as I32.
public fun zero_i32(): I32 {
    new_i32(0, false)
}

/// Return signed zero as I128.
public fun zero_i128(): I128 {
    new_i128(0, false)
}

/// Return signed zero as I256.
public fun zero_i256(): I256 {
    new_i256(0, false)
}

/// Return absolute value of an I32.
public fun value_i32(x: I32): u32 {
    x.value
}

/// Return absolute value of an I128.
public fun value_i128(x: I128): u128 {
    x.value
}

/// Return absolute value of an I256.
public fun value_i256(x: I256): u256 {
    x.value
}

/// Return true if I32 is negative.
public fun is_negative_i32(x: I32): bool {
    x.negative
}

/// Return true if I128 is negative.
public fun is_negative_i128(x: I128): bool {
    x.negative
}

/// Return true if I256 is negative.
public fun is_negative_i256(x: I256): bool {
    x.negative
}

/// Negate an I32.
public fun negate_i32(x: I32): I32 {
    new_i32(x.value, !x.negative)
}

/// Negate an I128.
public fun negate_i128(x: I128): I128 {
    new_i128(x.value, !x.negative)
}

/// Negate an I256.
public fun negate_i256(x: I256): I256 {
    new_i256(x.value, !x.negative)
}

/// Add unsigned delta to I128.
public fun add_u128(x: I128, delta: u128): I128 {
    // Add an unsigned delta to a signed value without native signed integers.
    if (!x.negative) {
        new_i128(x.value + delta, false)
    } else if (x.value > delta) {
        new_i128(x.value - delta, true)
    } else {
        new_i128(delta - x.value, false)
    }
}

/// Subtract unsigned delta from I128.
public fun sub_u128(x: I128, delta: u128): I128 {
    // Subtract an unsigned delta from a signed value without native signed integers.
    if (x.negative) {
        new_i128(x.value + delta, true)
    } else if (x.value >= delta) {
        new_i128(x.value - delta, false)
    } else {
        new_i128(delta - x.value, true)
    }
}

/// Add unsigned delta to I256.
public fun add_u256(x: I256, delta: u256): I256 {
    // Add an unsigned delta to a signed value without native signed integers.
    if (!x.negative) {
        new_i256(x.value + delta, false)
    } else if (x.value > delta) {
        new_i256(x.value - delta, true)
    } else {
        new_i256(delta - x.value, false)
    }
}

/// Subtract unsigned delta from I256.
public fun sub_u256(x: I256, delta: u256): I256 {
    // Subtract an unsigned delta from a signed value without native signed integers.
    if (x.negative) {
        new_i256(x.value + delta, true)
    } else if (x.value >= delta) {
        new_i256(x.value - delta, false)
    } else {
        new_i256(delta - x.value, true)
    }
}

/// Add two I128 values.
public fun add_i128(a: I128, b: I128): I128 {
    if (a.negative == b.negative) {
        new_i128(a.value + b.value, a.negative)
    } else if (a.value >= b.value) {
        new_i128(a.value - b.value, a.negative)
    } else {
        new_i128(b.value - a.value, b.negative)
    }
}

/// Subtract one I128 from another.
public fun sub_i128(a: I128, b: I128): I128 {
    add_i128(a, negate_i128(b))
}

/// Add a signed I128 delta to an unsigned u128 value.
public fun add_delta_u128(value: u128, delta: I128, underflow_error: u64): u128 {
    let delta_abs = value_i128(delta);
    if (is_negative_i128(delta)) {
        assert!(value >= delta_abs, underflow_error);
        value - delta_abs
    } else {
        value + delta_abs
    }
}

/// Add two I256 values.
public fun add_i256(a: I256, b: I256): I256 {
    if (a.negative == b.negative) {
        new_i256(a.value + b.value, a.negative)
    } else if (a.value >= b.value) {
        new_i256(a.value - b.value, a.negative)
    } else {
        new_i256(b.value - a.value, b.negative)
    }
}

/// Subtract one I256 from another.
public fun sub_i256(a: I256, b: I256): I256 {
    add_i256(a, negate_i256(b))
}

/// Multiply I32 by a u64 and return an I128.
public fun from_i32_times_u64(x: I32, multiplier: u64): I128 {
    new_i128((x.value as u128) * (multiplier as u128), x.negative)
}

/// Multiply I256 by a u256 and preserve the sign.
public fun mul_i256_u256(x: I256, multiplier: u256): I256 {
    // Multiply magnitude and preserve sign.
    new_i256(x.value * multiplier, x.negative)
}

/// Floor-divide I256 by 2^shift and return an I32.
public fun floor_shift_i256_to_i32(x: I256, shift: u8): I32 {
    // Shift magnitude.
    let scale = 1u256 << shift;
    let mut value = x.value >> shift;
    if (x.negative && x.value % scale != 0) {
        value = value + 1;
    };

    new_i32((value as u32), x.negative)
}
