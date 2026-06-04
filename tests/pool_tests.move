#[test_only]
module sui_clmm_package::pool_tests;

use sui::coin;
use sui::test_scenario;
use sui_clmm_package::clmm_math;
use sui_clmm_package::constants;
use sui_clmm_package::pool::{Self, Pool};
use sui_clmm_package::position;
use sui_clmm_package::signed_math;
use sui_clmm_package::tick_math;

public struct X {}
public struct Y {}

#[test]
fun test_new_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();

    // Interact
    let (pool_id, current_tick) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    scenario.next_tx(@0xA11CE);
    let pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);
    let id = pool::id(&pool);
    let fee_bps = pool::fee_bps(&pool);
    let tick_spacing = pool::tick_spacing(&pool);
    let max_liquidity_per_tick = pool::max_liquidity_per_tick(&pool);
    let pool_sqrt_price = pool::sqrt_price_x64(&pool);
    let pool_current_tick = pool::current_tick(&pool);
    let liquidity = pool::liquidity(&pool);
    let fee_growth_global_x = pool::fee_growth_global_x_x128(&pool);
    let fee_growth_global_y = pool::fee_growth_global_y_x128(&pool);
    let balance_x = pool::balance_x(&pool);
    let balance_y = pool::balance_y(&pool);
    test_scenario::return_shared(pool);
    scenario.end();

    // Assert
    assert!(id == pool_id);
    assert!(fee_bps == constants::default_fee_bps());
    assert!(tick_spacing == constants::default_tick_spacing());
    assert!(max_liquidity_per_tick == constants::default_max_liquidity_per_tick());
    assert!(pool_sqrt_price == sqrt_price);
    assert!(current_tick == tick_math::offset());
    assert!(pool_current_tick == tick_math::offset());
    assert!(liquidity == 0);
    assert!(fee_growth_global_x == 0);
    assert!(fee_growth_global_y == 0);
    assert!(balance_x == 0);
    assert!(balance_y == 0);
}

#[test, expected_failure(abort_code = 3, location = sui_clmm_package::pool)]
fun test_new_revert_invalid_sqrt_price() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);

    // Interact
    pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        0,
        scenario.ctx(),
    );
    scenario.end();
}

#[test]
fun test_modify_position_below_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, false));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(120, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_x = clmm_math::amount_x_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        true,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, false),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, true));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == expected_x);
    assert!(amount_y == 0);
    assert!(pool_liquidity == 0);
    assert!(position_liquidity == 100);
}

#[test]
fun test_modify_position_in_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_x = clmm_math::amount_x_delta(
        sqrt_price,
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        true,
    );
    let expected_y = clmm_math::amount_y_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        sqrt_price,
        100,
        true,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, false),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, true));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == expected_x);
    assert!(amount_y == expected_y);
    assert!(pool_liquidity == 100);
    assert!(position_liquidity == 100);
}

#[test]
fun test_modify_position_above_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(120, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, true));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_y = clmm_math::amount_y_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        true,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, false),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, true));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == 0);
    assert!(amount_y == expected_y);
    assert!(pool_liquidity == 0);
    assert!(position_liquidity == 100);
}

#[test]
fun test_modify_position_decrease_below_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, false));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(120, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_x = clmm_math::amount_x_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        false,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, true),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == expected_x);
    assert!(amount_y == 0);
    assert!(pool_liquidity == 0);
    assert!(position_liquidity == 0);
}

#[test]
fun test_modify_position_decrease_in_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_x = clmm_math::amount_x_delta(
        sqrt_price,
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        false,
    );
    let expected_y = clmm_math::amount_y_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        sqrt_price,
        100,
        false,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, true),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == expected_x);
    assert!(amount_y == expected_y);
    assert!(pool_liquidity == 0);
    assert!(position_liquidity == 0);
}

#[test]
fun test_modify_position_decrease_above_range_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(120, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, true));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let expected_y = clmm_math::amount_y_delta(
        tick_math::sqrt_price_at_tick_x64(tick_lower),
        tick_math::sqrt_price_at_tick_x64(tick_upper),
        100,
        false,
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(100, true),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == 0);
    assert!(amount_y == expected_y);
    assert!(pool_liquidity == 0);
    assert!(position_liquidity == 0);
}

#[test]
fun test_modify_position_zero_delta_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    let (amount_x, amount_y) = pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::zero_i128(),
    );
    let pool_liquidity = pool::liquidity(&pool);
    let position_liquidity = position::liquidity(&position);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, true));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(amount_x == 0);
    assert!(amount_y == 0);
    assert!(pool_liquidity == 100);
    assert!(position_liquidity == 100);
}

#[test, expected_failure(abort_code = 5, location = sui_clmm_package::pool)]
fun test_modify_position_revert_wrong_pool() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let (other_pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut other_pool = scenario.take_shared_by_id<Pool<X, Y>>(other_pool_id);

    // Interact
    pool::modify_position(&mut other_pool, &mut position, signed_math::new_i128(100, false));
    test_scenario::return_shared(other_pool);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 1, location = sui_clmm_package::tick_math)]
fun test_modify_position_revert_invalid_tick_range() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, false));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, true));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 2, location = sui_clmm_package::tick_math)]
fun test_modify_position_revert_unaligned_tick() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(1, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100, false));
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 9, location = sui_clmm_package::tick)]
fun test_modify_position_revert_max_liquidity_per_tick() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    pool::modify_position(
        &mut pool,
        &mut position,
        signed_math::new_i128(constants::default_max_liquidity_per_tick() + 1, false),
    );
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();
}

#[test]
fun test_swap_x_for_y_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let coin_x_vault = coin::mint_for_testing<X>(1000000, scenario.ctx());
    let coin_y_vault = coin::mint_for_testing<Y>(1000000, scenario.ctx());
    let coin_in = coin::mint_for_testing<X>(100, scenario.ctx());
    let target_price = tick_math::sqrt_price_at_tick_x64(tick_lower);
    let (expected_price, expected_in, expected_out, expected_fee) = clmm_math::compute_swap_step(
        sqrt_price,
        target_price,
        100000,
        100,
        constants::default_fee_bps(),
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);
    pool::deposit(&mut pool, coin_x_vault, coin_y_vault);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, false));

    // Interact
    let (coin_out, refund_coin, amount_consumed, amount_out, fee_amount) = pool::swap_x_for_y(
        &mut pool,
        coin_in,
        target_price,
        scenario.ctx(),
    );
    let next_price = pool::sqrt_price_x64(&pool);
    let current_tick = pool::current_tick(&pool);
    let fee_growth_global_x = pool::fee_growth_global_x_x128(&pool);
    let fee_growth_global_y = pool::fee_growth_global_y_x128(&pool);
    let balance_x = pool::balance_x(&pool);
    let balance_y = pool::balance_y(&pool);
    let coin_out_value = coin::burn_for_testing(coin_out);
    let refund_value = coin::burn_for_testing(refund_coin);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, true));
    position::collect(&mut position, 18446744073709551615, 18446744073709551615);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(expected_price < sqrt_price);
    assert!(next_price == expected_price);
    assert!(current_tick == tick_math::tick_at_sqrt_price_x64(expected_price));
    assert!(amount_consumed == expected_in + expected_fee);
    assert!(amount_out == expected_out);
    assert!(fee_amount == expected_fee);
    assert!(coin_out_value == expected_out);
    assert!(refund_value == 0);
    assert!(fee_growth_global_x > 0);
    assert!(fee_growth_global_y == 0);
    assert!(balance_x == 1000000 + amount_consumed);
    assert!(balance_y == 1000000 - amount_out);
}

#[test]
fun test_swap_y_for_x_happy_path() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let coin_x_vault = coin::mint_for_testing<X>(1000000, scenario.ctx());
    let coin_y_vault = coin::mint_for_testing<Y>(1000000, scenario.ctx());
    let coin_in = coin::mint_for_testing<Y>(100, scenario.ctx());
    let target_price = tick_math::sqrt_price_at_tick_x64(tick_upper);
    let (expected_price, expected_in, expected_out, expected_fee) = clmm_math::compute_swap_step(
        sqrt_price,
        target_price,
        100000,
        100,
        constants::default_fee_bps(),
    );
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);
    pool::deposit(&mut pool, coin_x_vault, coin_y_vault);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, false));

    // Interact
    let (coin_out, refund_coin, amount_consumed, amount_out, fee_amount) = pool::swap_y_for_x(
        &mut pool,
        coin_in,
        target_price,
        scenario.ctx(),
    );
    let next_price = pool::sqrt_price_x64(&pool);
    let current_tick = pool::current_tick(&pool);
    let fee_growth_global_x = pool::fee_growth_global_x_x128(&pool);
    let fee_growth_global_y = pool::fee_growth_global_y_x128(&pool);
    let balance_x = pool::balance_x(&pool);
    let balance_y = pool::balance_y(&pool);
    let coin_out_value = coin::burn_for_testing(coin_out);
    let refund_value = coin::burn_for_testing(refund_coin);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, true));
    position::collect(&mut position, 18446744073709551615, 18446744073709551615);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();

    // Assert
    assert!(expected_price > sqrt_price);
    assert!(next_price == expected_price);
    assert!(current_tick == tick_math::tick_at_sqrt_price_x64(expected_price));
    assert!(amount_consumed == expected_in + expected_fee);
    assert!(amount_out == expected_out);
    assert!(fee_amount == expected_fee);
    assert!(coin_out_value == expected_out);
    assert!(refund_value == 0);
    assert!(fee_growth_global_x == 0);
    assert!(fee_growth_global_y > 0);
    assert!(balance_x == 1000000 - amount_out);
    assert!(balance_y == 1000000 + amount_consumed);
}

#[test, expected_failure(abort_code = 6, location = sui_clmm_package::pool)]
fun test_swap_x_for_y_revert_zero_amount() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let coin_in = coin::mint_for_testing<X>(0, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    let (coin_out, refund_coin, _, _, _) = pool::swap_x_for_y(
        &mut pool,
        coin_in,
        tick_math::min_sqrt_price_x64() + 1,
        scenario.ctx(),
    );
    coin::burn_for_testing(coin_out);
    coin::burn_for_testing(refund_coin);
    test_scenario::return_shared(pool);
    scenario.end();
}

#[test, expected_failure(abort_code = 8, location = sui_clmm_package::pool)]
fun test_swap_x_for_y_revert_insufficient_liquidity() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let coin_in = coin::mint_for_testing<X>(100, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);

    // Interact
    let (coin_out, refund_coin, _, _, _) = pool::swap_x_for_y(
        &mut pool,
        coin_in,
        tick_math::min_sqrt_price_x64() + 1,
        scenario.ctx(),
    );
    coin::burn_for_testing(coin_out);
    coin::burn_for_testing(refund_coin);
    test_scenario::return_shared(pool);
    scenario.end();
}

#[test, expected_failure(abort_code = 3, location = sui_clmm_package::pool)]
fun test_swap_x_for_y_revert_invalid_price_limit() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let coin_in = coin::mint_for_testing<X>(100, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, false));

    // Interact
    let (coin_out, refund_coin, _, _, _) = pool::swap_x_for_y(
        &mut pool,
        coin_in,
        sqrt_price,
        scenario.ctx(),
    );
    coin::burn_for_testing(coin_out);
    coin::burn_for_testing(refund_coin);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, true));
    position::collect(&mut position, 18446744073709551615, 18446744073709551615);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();
}

#[test, expected_failure(abort_code = 3, location = sui_clmm_package::pool)]
fun test_swap_y_for_x_revert_invalid_price_limit() {
    // Setup
    let mut scenario = test_scenario::begin(@0xA11CE);
    let sqrt_price = constants::q64();
    let (pool_id, _) = pool::new<X, Y>(
        constants::default_fee_bps(),
        constants::default_tick_spacing(),
        constants::default_max_liquidity_per_tick(),
        sqrt_price,
        scenario.ctx(),
    );
    let tick_lower = tick_math::encode_tick(signed_math::new_i32(60, true));
    let tick_upper = tick_math::encode_tick(signed_math::new_i32(60, false));
    let mut position = position::mint<X, Y>(pool_id, tick_lower, tick_upper, scenario.ctx());
    let coin_in = coin::mint_for_testing<Y>(100, scenario.ctx());
    scenario.next_tx(@0xA11CE);
    let mut pool = scenario.take_shared_by_id<Pool<X, Y>>(pool_id);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, false));

    // Interact
    let (coin_out, refund_coin, _, _, _) = pool::swap_y_for_x(
        &mut pool,
        coin_in,
        sqrt_price,
        scenario.ctx(),
    );
    coin::burn_for_testing(coin_out);
    coin::burn_for_testing(refund_coin);
    pool::modify_position(&mut pool, &mut position, signed_math::new_i128(100000, true));
    position::collect(&mut position, 18446744073709551615, 18446744073709551615);
    test_scenario::return_shared(pool);
    position::burn_empty(position);
    scenario.end();
}
