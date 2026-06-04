module sui_clmm_package::tick_math;

use sui_clmm_package::constants;
use sui_clmm_package::errors;
use sui_clmm_package::signed_math::{Self, I32, I256};

// 2^128
// 340282366920938463463374607431768211456
const Q128: u256 = 0x100000000000000000000000000000000;

// 2^64 * 1 / log_2(sqrt(1.0001))
const LOG_SQRT10001_MULTIPLIER: u256 = 255738958999603826347141;

// ~ 0.01 tick
const TICK_LOW_OFFSET: u256 = 3402992956809132418596140100660247210;
// ~ 0.856 tick
const TICK_HIGH_OFFSET: u256 = 291339464771989622907027621153398088495;

// sqrt(1.0001^-1) * 2^128
// 340265354078544963557816517032075149313
const TICK_RATIO_000001: u256 = 0xfffcb933bd6fad37aa2d162d1a594001;

// sqrt(1.0001^-2) * 2^128
// 340248342086729790484326174814286782778
const TICK_RATIO_000002: u256 = 0xfff97272373d413259a46990580e213a;

// sqrt(1.0001^-4) * 2^128
// 340214320654664324051920982716015181260
const TICK_RATIO_000004: u256 = 0xfff2e50f5f656932ef12357cf3c7fdcc;

// sqrt(1.0001^-8) * 2^128
// 340146287995602323631171512101879684304
const TICK_RATIO_000008: u256 = 0xffe5caca7e10e4e61c3624eaa0941cd0;

// sqrt(1.0001^-16) * 2^128
// 340010263488231146823593991679159461444
const TICK_RATIO_000010: u256 = 0xffcb9843d60f6159c9db58835c926644;

// sqrt(1.0001^-32) * 2^128
// 339738377640345403697157401104375502016
const TICK_RATIO_000020: u256 = 0xff973b41fa98c081472e6896dfb254c0;

// sqrt(1.0001^-64) * 2^128
// 339195258003219555707034227454543997025
const TICK_RATIO_000040: u256 = 0xff2ea16466c96a3843ec78b326b52861;

// sqrt(1.0001^-128) * 2^128
// 338111622100601834656805679988414885971
const TICK_RATIO_000080: u256 = 0xfe5dee046a99a2a811c461f1969c3053;

// sqrt(1.0001^-256) * 2^128
// 335954724994790223023589805789778977700
const TICK_RATIO_000100: u256 = 0xfcbe86c7900a88aedcffc83b479aa3a4;

// sqrt(1.0001^-512) * 2^128
// 331682121138379247127172139078559817300
const TICK_RATIO_000200: u256 = 0xf987a7253ac413176f2b074cf7815e54;

// sqrt(1.0001^-1024) * 2^128
// 323299236684853023288211250268160618739
const TICK_RATIO_000400: u256 = 0xf3392b0822b70005940c7a398e4b70f3;

// sqrt(1.0001^-2048) * 2^128
// 307163716377032989948697243942600083929
const TICK_RATIO_000800: u256 = 0xe7159475a2c29b7443b29c7fa6e889d9;

// sqrt(1.0001^-4096) * 2^128
// 277268403626896220162999269216087595045
const TICK_RATIO_001000: u256 = 0xd097f3bdfd2022b8845ad8f792aa5825;

// sqrt(1.0001^-8192) * 2^128
// 225923453940442621947126027127485391333
const TICK_RATIO_002000: u256 = 0xa9f746462d870fdf8a65dc1f90e061e5;

// sqrt(1.0001^-16384) * 2^128
// 149997214084966997727330242082538205943
const TICK_RATIO_004000: u256 = 0x70d869a156d2a1b890bb3df62baf32f7;

// sqrt(1.0001^-32768) * 2^128
// 66119101136024775622716233608466517926
const TICK_RATIO_008000: u256 = 0x31be135f97d08fd981231505542fcfa6;

// sqrt(1.0001^-65536) * 2^128
// 12847376061809297530290974190478138313
const TICK_RATIO_010000: u256 = 0x9aa508b5b7a84e1c677de54f3e99bc9;

// sqrt(1.0001^-131072) * 2^128
// 485053260817066172746253684029974020
const TICK_RATIO_020000: u256 = 0x5d6af8dedb81196699c329225ee604;

// sqrt(1.0001^-262144) * 2^128
// 691415978906521570653435304214168
const TICK_RATIO_040000: u256 = 0x2216e584f5fa1ea926041bedfe98;

/// Convert custom signed tick into table-friendly encoded u32. Raw -443636 maps to 0, raw 0 maps to TICK_OFFSET, raw +443636 maps to max.
public fun encode_tick(tick: I32): u32 {
    let value = signed_math::value_i32(tick);
    assert!(value <= constants::max_tick_abs(), errors::invalid_tick());

    if (signed_math::is_negative_i32(tick)) {
        constants::tick_offset() - value
    } else {
        constants::tick_offset() + value
    }
}

/// Decode table-friendly tick back into signed semantic form.
public fun decode_tick(encoded_tick: u32): I32 {
    assert!(encoded_tick <= constants::max_encoded_tick(), errors::invalid_tick());

    if (encoded_tick < constants::tick_offset()) {
        signed_math::new_i32(constants::tick_offset() - encoded_tick, true)
    } else {
        signed_math::new_i32(encoded_tick - constants::tick_offset(), false)
    }
}

/// Return true if encoded tick is within supported bounds.
public fun is_valid_tick(encoded_tick: u32): bool {
    encoded_tick <= constants::max_encoded_tick()
}

/// Return true if encoded tick lies on the configured spacing grid.
public fun is_aligned_tick(encoded_tick: u32, tick_spacing: u32): bool {
    if (!is_valid_tick(encoded_tick) || tick_spacing == 0) {
        return false
    };

    let tick = decode_tick(encoded_tick);
    signed_math::value_i32(tick) % tick_spacing == 0
}

/// Abort unless lower/upper ticks are valid, ordered, and spacing-aligned.
public fun assert_valid_range(tick_lower: u32, tick_upper: u32, tick_spacing: u32) {
    assert!(is_valid_tick(tick_lower), errors::invalid_tick());
    assert!(is_valid_tick(tick_upper), errors::invalid_tick());
    assert!(tick_lower < tick_upper, errors::invalid_tick_range());
    assert!(is_aligned_tick(tick_lower, tick_spacing), errors::tick_not_aligned());
    assert!(is_aligned_tick(tick_upper, tick_spacing), errors::tick_not_aligned());
}

/// Return encoded zero-tick offset.
public fun offset(): u32 {
    constants::tick_offset()
}

/// Return maximum supported encoded tick.
public fun max_encoded_tick(): u32 {
    constants::max_encoded_tick()
}

/// Return absolute raw tick value for an encoded tick.
public fun abs_tick(encoded_tick: u32): u32 {
    let tick = decode_tick(encoded_tick);
    signed_math::value_i32(tick)
}

/// Return true if encoded tick represents a negative raw tick.
public fun is_negative_tick(encoded_tick: u32): bool {
    encoded_tick < constants::tick_offset()
}

/// Convert encoded tick to exact Q64.64 sqrt price.
public fun sqrt_price_at_tick_x64(encoded_tick: u32): u128 {
    // Validate tick
    assert!(is_valid_tick(encoded_tick), errors::invalid_tick());

    // Compute sqrt(1.0001^abs_tick) as Q128.128 ratio
    let abs = abs_tick(encoded_tick);
    let mut ratio = if (abs & 1 != 0) { TICK_RATIO_000001 } else { Q128 };
    if (abs & 2 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000002) };
    if (abs & 4 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000004) };
    if (abs & 8 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000008) };
    if (abs & 16 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000010) };
    if (abs & 32 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000020) };
    if (abs & 64 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000040) };
    if (abs & 128 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000080) };
    if (abs & 256 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000100) };
    if (abs & 512 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000200) };
    if (abs & 1024 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000400) };
    if (abs & 2048 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_000800) };
    if (abs & 4096 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_001000) };
    if (abs & 8192 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_002000) };
    if (abs & 16384 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_004000) };
    if (abs & 32768 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_008000) };
    if (abs & 65536 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_010000) };
    if (abs & 131072 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_020000) };
    if (abs & 262144 != 0) { ratio = mul_shift_128(ratio, TICK_RATIO_040000) };

    // Invert ratio for positive ticks
    if (!is_negative_tick(encoded_tick)) {
        ratio = max_u256() / ratio;
    };

    // Convert Q128.128 ratio to Q64.64 sqrt price, rounding up
    round_up_shift_64(ratio)
}

/// Convert Q64.64 sqrt price to the greatest encoded tick whose price is not greater.
public fun tick_at_sqrt_price_x64(sqrt_price_x64: u128): u32 {
    // Validate price bounds
    assert!(sqrt_price_x64 >= min_sqrt_price_x64(), errors::invalid_sqrt_price());
    assert!(sqrt_price_x64 <= max_sqrt_price_x64(), errors::invalid_sqrt_price());

    // Promote Q64.64 sqrt price to Q128.128 ratio
    let ratio = (sqrt_price_x64 as u256) << 64;

    // Compute fixed-point binary logarithm
    let log_2 = log2_x64(ratio);
    // Fixed-point Q128.128 tick
    let log_sqrt10001 = signed_math::mul_i256_u256(log_2, LOG_SQRT10001_MULTIPLIER);

    // Convert log estimate into low/high candidate ticks
    let tick_low = clamp_tick(
        signed_math::floor_shift_i256_to_i32(
            signed_math::sub_u256(log_sqrt10001, TICK_LOW_OFFSET),
            128,
        ),
    );
    let tick_high = clamp_tick(
        signed_math::floor_shift_i256_to_i32(
            signed_math::add_u256(log_sqrt10001, TICK_HIGH_OFFSET),
            128,
        ),
    );
    let encoded_low = encode_tick(tick_low);
    let encoded_high = encode_tick(tick_high);

    // Pick the greatest candidate whose sqrt price is not greater than input
    if (encoded_low == encoded_high) {
        encoded_low
    } else if (sqrt_price_at_tick_x64(encoded_high) <= sqrt_price_x64) {
        encoded_high
    } else {
        encoded_low
    }
}

/// Compute log2(ratio) as a signed 64.64 fixed-point value.
fun log2_x64(ratio: u256): I256 {
    // Find most significant bit
    let msb = most_significant_bit(ratio);

    // Normalize ratio into [1 * 2^127, 2 * 2^127)
    let mut r = if (msb >= 128) {
        // Ex
        // ratio = 13.2 * 2^128
        //       = 1.65 * 2^3 * 2^128
        //       = 1.65 * 2^131
        // r = 1.65 * 2^127
        ratio >> (msb - 127)
    } else {
        // Ex
        // ratio = 0.2 * 2^128
        //       = 1.6 * 2^-3 * 2^128
        //       = 1.6 * 2^125
        // r = 1.6 * 2^127
        ratio << (127 - msb)
    };

    // Seed integer log2 component
    let mut log_2 = if (msb >= 128) {
        // Ex
        // log_2 = 3.0 (3 * 2^64, negative = false)
        signed_math::new_i256(((msb - 128) as u256) << 64, false)
    } else {
        // Ex
        // log_2 = -3.0 (3 * 2^64, negative = true)
        signed_math::new_i256(((128 - msb) as u256) << 64, true)
    };

    // Compute fractional log2 bits
    (r, log_2) = log2_step(r, log_2, 63);
    (r, log_2) = log2_step(r, log_2, 62);
    (r, log_2) = log2_step(r, log_2, 61);
    (r, log_2) = log2_step(r, log_2, 60);
    (r, log_2) = log2_step(r, log_2, 59);
    (r, log_2) = log2_step(r, log_2, 58);
    (r, log_2) = log2_step(r, log_2, 57);
    (r, log_2) = log2_step(r, log_2, 56);
    (r, log_2) = log2_step(r, log_2, 55);
    (r, log_2) = log2_step(r, log_2, 54);
    (r, log_2) = log2_step(r, log_2, 53);
    (r, log_2) = log2_step(r, log_2, 52);
    (r, log_2) = log2_step(r, log_2, 51);
    (_, log_2) = log2_step(r, log_2, 50);

    log_2
}

/// Compute one fractional bit of log2.
fun log2_step(r: u256, log_2: I256, bit: u8): (u256, I256) {
    // Square normalized ratio
    // a = [1, 2)
    // x = log_2(a)
    // r = a * 2^127
    // r * r = a^2 * 2^254
    // (r * r) >> 127 = a^2 * 2^127
    let mut next_r = (r * r) >> 127;
    // a^2 = (2^x)^2 = 2^(2x)
    // Case 1: If a^2 < 2 => 2x < 1 <=> x < 0.5 => current bit off
    // Case 2: If a^2 >= 2 => 2x >= 1 <=> x >= 0.5 => current bit on
    // We want to know if a^2 >= 2?
    let f = next_r >> 128;
    let mut next_log_2 = log_2;

    // Add fractional bit and renormalize
    if (f != 0) {
        next_log_2 = signed_math::add_u256(next_log_2, 1u256 << bit);
        next_r = next_r >> 1;
    };

    // Case 1: If bit = 0 (off) 
    //    => a_next = a^2
    //    => x_next = 2x
    // Case 2: If bit = 1 (on)
    //    => a_next = a^2 / 2
    //    => x_next = 2x - 1
    (next_r, next_log_2)
}

/// Return the most significant set bit of a positive u256.
fun most_significant_bit(x: u256): u8 {
    // Scan by powers of two
    let mut r = x;
    let mut msb: u8 = 0;
    // 2^128 = 340282366920938463463374607431768211456
    if (r >= 0x100000000000000000000000000000000) { r = r >> 128; msb = msb + 128 };
    // 2^64 = 18446744073709551616
    if (r >= 0x10000000000000000) { r = r >> 64; msb = msb + 64 };
    // 2^32 = 4294967296
    if (r >= 0x100000000) { r = r >> 32; msb = msb + 32 };
    // 2^16 = 65536
    if (r >= 0x10000) { r = r >> 16; msb = msb + 16 };
    // 2^8 = 256
    if (r >= 0x100) { r = r >> 8; msb = msb + 8 };
    // 2^4= 16
    if (r >= 0x10) { r = r >> 4; msb = msb + 4 };
    // 2^2 = 4
    if (r >= 0x4) { r = r >> 2; msb = msb + 2 };
    // 2^1 = 2
    if (r >= 0x2) { msb = msb + 1 };
    msb
}

/// Return minimum supported Q64.64 sqrt price.
public fun min_sqrt_price_x64(): u128 {
    sqrt_price_at_tick_x64(0)
}

/// Return maximum supported Q64.64 sqrt price.
public fun max_sqrt_price_x64(): u128 {
    sqrt_price_at_tick_x64(constants::max_encoded_tick())
}

/// Multiply two Q128.128 ratios and keep Q128.128 precision.
fun mul_shift_128(a: u256, b: u256): u256 {
    // Multiply then downshift
    (a * b) >> 128
}

/// Shift Q128.128 to Q64.64 and round up when fractional bits remain.
fun round_up_shift_64(ratio: u256): u128 {
    // Divide by Q64
    let q64 = constants::q64() as u256;
    let result = ratio / q64;

    // Round up
    if (ratio % q64 != 0) {
        ((result + 1) as u128)
    } else {
        (result as u128)
    }
}

/// Return maximum u256 value.
fun max_u256(): u256 {
    0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff
}

/// Clamp signed tick into the supported protocol range.
fun clamp_tick(tick: I32): I32 {
    // Clamp magnitude
    let value = signed_math::value_i32(tick);
    if (value > constants::max_tick_abs()) {
        signed_math::new_i32(constants::max_tick_abs(), signed_math::is_negative_i32(tick))
    } else {
        tick
    }
}
