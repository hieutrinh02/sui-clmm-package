#[test_only]
module sui_clmm_package::clmm_math_tests;

use sui_clmm_package::clmm_math;
use sui_clmm_package::constants;

#[test]
fun test_amount_x_delta_happy_path() {
    // Setup
    let q64 = constants::q64();
    let lower = q64;
    let upper = q64 * 2;

    // Interact
    let amount = clmm_math::amount_x_delta(lower, upper, 100, false);
    let reversed = clmm_math::amount_x_delta(upper, lower, 100, false);

    // Assert
    assert!(amount == 50);
    assert!(reversed == 50);
    assert!(clmm_math::amount_x_delta(lower, lower, 100, true) == 0);
    assert!(clmm_math::amount_x_delta(lower, upper, 0, true) == 0);
}

#[test]
fun test_amount_x_delta_round_up_happy_path() {
    // Setup
    let q64 = constants::q64();
    let lower = q64;
    let upper = q64 + (q64 / 2);

    // Interact
    let rounded_down = clmm_math::amount_x_delta(lower, upper, 100, false);
    let rounded_up = clmm_math::amount_x_delta(lower, upper, 100, true);

    // Assert
    assert!(rounded_down == 33);
    assert!(rounded_up == 34);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::clmm_math)]
fun test_amount_x_delta_revert_zero_price() {
    // Interact
    clmm_math::amount_x_delta(0, constants::q64(), 100, false);
}

#[test]
fun test_amount_y_delta_happy_path() {
    // Setup
    let q64 = constants::q64();
    let lower = q64;
    let upper = q64 * 2;

    // Interact
    let amount = clmm_math::amount_y_delta(lower, upper, 100, false);
    let reversed = clmm_math::amount_y_delta(upper, lower, 100, false);

    // Assert
    assert!(amount == 100);
    assert!(reversed == 100);
    assert!(clmm_math::amount_y_delta(lower, lower, 100, true) == 0);
    assert!(clmm_math::amount_y_delta(lower, upper, 0, true) == 0);
}

#[test]
fun test_amount_y_delta_round_up_happy_path() {
    // Setup
    let q64 = constants::q64();
    let lower = q64;
    let upper = q64 + (q64 / 3);

    // Interact
    let rounded_down = clmm_math::amount_y_delta(lower, upper, 100, false);
    let rounded_up = clmm_math::amount_y_delta(lower, upper, 100, true);

    // Assert
    assert!(rounded_down == 33);
    assert!(rounded_up == 34);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::clmm_math)]
fun test_amount_y_delta_revert_u64_overflow() {
    // Interact
    clmm_math::amount_y_delta(constants::q64(), constants::q64() * 2, 18446744073709551616, false);
}

#[test]
fun test_next_sqrt_price_from_x_input_direct_happy_path() {
    // Setup
    let price = constants::q64();

    // Interact
    let next_price = clmm_math::next_sqrt_price_from_x_input(price, 100, 10);
    let unchanged_price = clmm_math::next_sqrt_price_from_x_input(price, 100, 0);

    // Assert
    assert!(next_price < price);
    assert!(unchanged_price == price);
}

#[test]
fun test_next_sqrt_price_from_x_input_fallback_happy_path() {
    // Setup
    let price = 1000000000000000000000000;
    let liquidity = 23012265295255187899058267899625901;
    let amount_x_in = 1000000000;
    let numerator1 = (liquidity as u256) * (constants::q64() as u256);
    let price_u256 = price as u256;
    let max_u256 = 0xffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffff;

    // Interact
    let next_price = clmm_math::next_sqrt_price_from_x_input(price, liquidity, amount_x_in);

    // Assert
    assert!(numerator1 > max_u256 / price_u256);
    assert!(next_price == 999999999999999999997645);
    assert!(next_price < price);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::clmm_math)]
fun test_next_sqrt_price_from_x_input_revert_zero_price() {
    // Interact
    clmm_math::next_sqrt_price_from_x_input(0, 0, 10);
}

#[test]
fun test_next_sqrt_price_from_y_input_happy_path() {
    // Setup
    let price = constants::q64();

    // Interact
    let next_price = clmm_math::next_sqrt_price_from_y_input(price, 100, 10);
    let unchanged_price = clmm_math::next_sqrt_price_from_y_input(price, 100, 0);

    // Assert
    assert!(next_price > price);
    assert!(unchanged_price == price);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::clmm_math)]
fun test_next_sqrt_price_from_y_input_revert_zero_liquidity() {
    // Interact
    clmm_math::next_sqrt_price_from_y_input(constants::q64(), 0, 10);
}

#[test]
fun test_compute_swap_step_one_for_zero_happy_path_reaches_target() {
    // Setup
    let q64 = constants::q64();

    // Interact
    let (next_price, amount_in, amount_out, fee_amount) = clmm_math::compute_swap_step(
        q64,
        q64 * 2,
        100,
        200,
        constants::default_fee_bps(),
    );

    // Assert
    assert!(next_price == q64 * 2);
    assert!(amount_in == 100);
    assert!(amount_out == 50);
    assert!(fee_amount == 1);
}

#[test]
fun test_compute_swap_step_one_for_zero_happy_path_partial() {
    // Setup
    let q64 = constants::q64();

    // Interact
    let (next_price, amount_in, amount_out, fee_amount) = clmm_math::compute_swap_step(
        q64,
        q64 * 2,
        100,
        10,
        constants::default_fee_bps(),
    );

    // Assert
    assert!(next_price > q64);
    assert!(next_price < q64 * 2);
    assert!(amount_in == 9);
    assert!(amount_out == 8);
    assert!(fee_amount == 1);
}

#[test]
fun test_compute_swap_step_zero_for_one_happy_path_reaches_target() {
    // Setup
    let q64 = constants::q64();

    // Interact
    let (next_price, amount_in, amount_out, fee_amount) = clmm_math::compute_swap_step(
        q64 * 2,
        q64,
        100,
        200,
        constants::default_fee_bps(),
    );

    // Assert
    assert!(next_price == q64);
    assert!(amount_in == 50);
    assert!(amount_out == 100);
    assert!(fee_amount == 1);
}

#[test]
fun test_compute_swap_step_zero_for_one_happy_path_partial() {
    // Setup
    let q64 = constants::q64();

    // Interact
    let (next_price, amount_in, amount_out, fee_amount) = clmm_math::compute_swap_step(
        q64 * 2,
        q64,
        100,
        10,
        constants::default_fee_bps(),
    );

    // Assert
    assert!(next_price > q64);
    assert!(next_price < q64 * 2);
    assert!(amount_in == 9);
    assert!(amount_out == 30);
    assert!(fee_amount == 1);
}

#[test, expected_failure(arithmetic_error, location = sui_clmm_package::clmm_math)]
fun test_compute_swap_step_revert_invalid_fee() {
    // Interact
    clmm_math::compute_swap_step(constants::q64(), constants::q64() * 2, 100, 10, 10001);
}
