module sui_clmm_package::clmm_math;

use sui_clmm_package::constants;

const MAX_U256: u256 = 115792089237316195423570985008687907853269984665640564039457584007913129639935;

/// Token X amount required to move between two sqrt prices for a given liquidity.
public fun amount_x_delta(
    sqrt_price_a_x64: u128,
    sqrt_price_b_x64: u128,
    liquidity: u128,
    round_up: bool,
): u64 {
    let (sqrt_lower, sqrt_upper) = sort_prices(sqrt_price_a_x64, sqrt_price_b_x64);
    let diff = sqrt_upper - sqrt_lower;
    if (diff == 0 || liquidity == 0) {
        return 0
    };

    let numerator = (liquidity as u256) * (diff as u256) * (constants::q64() as u256);
    let denominator = (sqrt_upper as u256) * (sqrt_lower as u256);
    div_to_u64(numerator, denominator, round_up)
}

/// Token Y amount required to move between two sqrt prices for a given liquidity.
public fun amount_y_delta(
    sqrt_price_a_x64: u128,
    sqrt_price_b_x64: u128,
    liquidity: u128,
    round_up: bool,
): u64 {
    let (sqrt_lower, sqrt_upper) = sort_prices(sqrt_price_a_x64, sqrt_price_b_x64);
    let diff = sqrt_upper - sqrt_lower;
    if (diff == 0 || liquidity == 0) {
        return 0
    };

    let numerator = (liquidity as u256) * (diff as u256);
    div_to_u64(numerator, constants::q64() as u256, round_up)
}

/// Price movement for exact X input. Adding token X moves sqrt price down.
public fun next_sqrt_price_from_x_input(
    sqrt_price_x64: u128,
    liquidity: u128,
    amount_x_in: u64,
): u128 {
    if (amount_x_in == 0) {
        return sqrt_price_x64
    };

    let q64 = constants::q64();
    let numerator1 = (liquidity as u256) * (q64 as u256);
    let sqrt_price = sqrt_price_x64 as u256;
    let amount = amount_x_in as u256;
    let product = amount * sqrt_price;
    let denominator = numerator1 + product;

    if (numerator1 <= MAX_U256 / sqrt_price) {
        div_to_u128(numerator1 * sqrt_price, denominator, true)
    } else {
        div_to_u128(numerator1, (numerator1 / sqrt_price) + amount, true)
    }
}

/// Price movement for exact Y input. Adding token Y moves sqrt price up.
public fun next_sqrt_price_from_y_input(
    sqrt_price_x64: u128,
    liquidity: u128,
    amount_y_in: u64,
): u128 {
    if (amount_y_in == 0) {
        return sqrt_price_x64
    };

    let delta = (((amount_y_in as u256) * (constants::q64() as u256)) / (liquidity as u256)) as u128;
    sqrt_price_x64 + delta
}

/// Compute one exact-input CLMM swap step, stopping at target price or input exhaustion.
public fun compute_swap_step(
    sqrt_price_x64: u128,
    target_sqrt_price_x64: u128,
    liquidity: u128,
    amount_remaining: u64,
    fee_bps: u64,
): (u128, u64, u64, u64) {
    // Determine swap direction
    let zero_for_one = sqrt_price_x64 >= target_sqrt_price_x64;

    // Discount fee from remaining input
    let amount_remaining_less_fee =
        div_to_u64(
            (amount_remaining as u256) * ((10000 - fee_bps) as u256),
            10000,
            false,
        );

    // Compute input needed to reach target
    let amount_in_target = if (zero_for_one) {
        amount_x_delta(target_sqrt_price_x64, sqrt_price_x64, liquidity, true)
    } else {
        amount_y_delta(sqrt_price_x64, target_sqrt_price_x64, liquidity, true)
    };

    // Compute next price
    let next_price = if (amount_remaining_less_fee >= amount_in_target) {
        target_sqrt_price_x64
    } else if (zero_for_one) {
        next_sqrt_price_from_x_input(sqrt_price_x64, liquidity, amount_remaining_less_fee)
    } else {
        next_sqrt_price_from_y_input(sqrt_price_x64, liquidity, amount_remaining_less_fee)
    };
    let reached_target = next_price == target_sqrt_price_x64;

    // Compute input and output amounts
    let amount_in = if (reached_target) {
        amount_in_target
    } else if (zero_for_one) {
        amount_x_delta(next_price, sqrt_price_x64, liquidity, true)
    } else {
        amount_y_delta(sqrt_price_x64, next_price, liquidity, true)
    };
    let amount_out = if (zero_for_one) {
        amount_y_delta(next_price, sqrt_price_x64, liquidity, false)
    } else {
        amount_x_delta(sqrt_price_x64, next_price, liquidity, false)
    };

    // Compute fee amount
    let fee_amount = if (!reached_target) {
        amount_remaining - amount_in
    } else {
        div_to_u64(
            (amount_in as u256) * (fee_bps as u256),
            (10000 - fee_bps) as u256,
            true,
        )
    };

    // Return step result
    (next_price, amount_in, amount_out, fee_amount)
}

fun sort_prices(a: u128, b: u128): (u128, u128) {
    if (a > b) {
        (b, a)
    } else {
        (a, b)
    }
}

/// Divide and cast to u64, optionally rounding up.
fun div_to_u64(numerator: u256, denominator: u256, round_up: bool): u64 {
    let result = numerator / denominator;
    if (round_up && numerator % denominator != 0) {
        ((result + 1) as u64)
    } else {
        (result as u64)
    }
}

/// Divide and cast to u128, optionally rounding up.
fun div_to_u128(numerator: u256, denominator: u256, round_up: bool): u128 {
    let result = numerator / denominator;
    if (round_up && numerator % denominator != 0) {
        ((result + 1) as u128)
    } else {
        (result as u128)
    }
}
