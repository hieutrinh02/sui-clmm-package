module sui_clmm_package::constants;

const DEFAULT_FEE_BPS: u64 = 30;
const DEFAULT_TICK_SPACING: u32 = 60;
const DEFAULT_MAX_LIQUIDITY_PER_TICK: u128 = 23012265295255187899058267899625901;

const MAX_TICK_ABS: u32 = 443636;
const TICK_OFFSET: u32 = 443636;

const Q64: u128 = 18446744073709551616;

/// Return default swap fee in basis points.
public fun default_fee_bps(): u64 {
    DEFAULT_FEE_BPS
}

/// Return default tick spacing.
public fun default_tick_spacing(): u32 {
    DEFAULT_TICK_SPACING
}

/// Return default max liquidity allowed per tick.
public fun default_max_liquidity_per_tick(): u128 {
    DEFAULT_MAX_LIQUIDITY_PER_TICK
}

/// Return max absolute raw tick supported by this package.
public fun max_tick_abs(): u32 {
    MAX_TICK_ABS
}

/// Return encoded zero-tick offset.
public fun tick_offset(): u32 {
    TICK_OFFSET
}

/// Return max supported encoded tick.
public fun max_encoded_tick(): u32 {
    TICK_OFFSET + MAX_TICK_ABS
}

/// Return Q64 fixed-point scale.
public fun q64(): u128 {
    Q64
}
