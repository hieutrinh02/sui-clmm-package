#[test_only]
module sui_clmm_package::events_tests;

use sui::event;
use sui_clmm_package::events::{
    Self,
    Collect,
    FactoryCreated,
    PoolCreated,
    PositionMinted,
    PositionModified,
    Swap
};

public struct X {}
public struct Y {}

#[test]
fun test_emit_factory_created_happy_path() {
    // Setup
    let factory_id = object::id_from_address(@0x1);

    // Interact
    events::emit_factory_created(factory_id, @0xA11CE, 30, 60);

    // Assert
    assert!(event::events_by_type<FactoryCreated>().length() == 1);
    assert!(event::num_events() == 1);
}

#[test]
fun test_emit_pool_created_happy_path() {
    // Setup
    let factory_id = object::id_from_address(@0x1);
    let pool_id = object::id_from_address(@0x2);

    // Interact
    events::emit_pool_created<X, Y>(factory_id, pool_id, @0xA11CE, 30, 60, 100, 10, 1);

    // Assert
    assert!(event::events_by_type<PoolCreated<X, Y>>().length() == 1);
    assert!(event::num_events() == 1);
}

#[test]
fun test_emit_position_minted_happy_path() {
    // Setup
    let pool_id = object::id_from_address(@0x1);
    let position_id = object::id_from_address(@0x2);

    // Interact
    events::emit_position_minted<X, Y>(pool_id, position_id, @0xA11CE, 10, 20, 100, 50, 75);

    // Assert
    assert!(event::events_by_type<PositionMinted<X, Y>>().length() == 1);
    assert!(event::num_events() == 1);
}

#[test]
fun test_emit_position_modified_happy_path() {
    // Setup
    let pool_id = object::id_from_address(@0x1);
    let position_id = object::id_from_address(@0x2);

    // Interact
    events::emit_position_modified<X, Y>(pool_id, position_id, 100, false, 50, 75);

    // Assert
    assert!(event::events_by_type<PositionModified<X, Y>>().length() == 1);
    assert!(event::num_events() == 1);
}

#[test]
fun test_emit_swap_happy_path() {
    // Setup
    let pool_id = object::id_from_address(@0x1);

    // Interact
    events::emit_swap<X, Y>(pool_id, @0xA11CE, true, 100, 95, 5, 1000, 2000, 10);

    // Assert
    assert!(event::events_by_type<Swap<X, Y>>().length() == 1);
    assert!(event::num_events() == 1);
}

#[test]
fun test_emit_collect_happy_path() {
    // Setup
    let pool_id = object::id_from_address(@0x1);
    let position_id = object::id_from_address(@0x2);

    // Interact
    events::emit_collect<X, Y>(pool_id, position_id, @0xA11CE, 50, 75);

    // Assert
    assert!(event::events_by_type<Collect<X, Y>>().length() == 1);
    assert!(event::num_events() == 1);
}
