#[test_only]
module sui_clmm_package::errors_tests;

use sui_clmm_package::errors;

#[test]
fun test_error_codes_happy_path() {
    // Assert
    assert!(errors::invalid_tick() == 0);
    assert!(errors::invalid_tick_range() == 1);
    assert!(errors::tick_not_aligned() == 2);
    assert!(errors::invalid_sqrt_price() == 3);
    assert!(errors::invalid_liquidity() == 4);
    assert!(errors::wrong_pool() == 5);
    assert!(errors::invalid_amount() == 6);
    assert!(errors::slippage() == 7);
    assert!(errors::insufficient_liquidity() == 8);
    assert!(errors::max_liquidity_per_tick_exceeded() == 9);
    assert!(errors::pool_already_exists() == 10);
    assert!(errors::identical_coin_types() == 11);
}
