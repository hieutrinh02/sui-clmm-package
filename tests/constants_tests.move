#[test_only]
module sui_clmm_package::constants_tests;

use sui_clmm_package::constants;

#[test]
fun test_defaults_happy_path() {
    // Assert
    assert!(constants::default_fee_bps() == 30);
    assert!(constants::default_tick_spacing() == 60);
    assert!(
        constants::default_max_liquidity_per_tick()
            == 23012265295255187899058267899625901,
    );
}

#[test]
fun test_tick_bounds_happy_path() {
    // Assert
    assert!(constants::max_tick_abs() == 443636);
    assert!(constants::tick_offset() == 443636);
    assert!(constants::max_encoded_tick() == 887272);
}

#[test]
fun test_q64_happy_path() {
    // Assert
    assert!(constants::q64() == 18446744073709551616);
}
