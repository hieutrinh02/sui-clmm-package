module sui_clmm_package::tick_bitmap;

use sui::table::{Self, Table};
use sui_clmm_package::constants;
use sui_clmm_package::tick_math;

const WORD_SIZE: u32 = 256;

/// Create an empty tick bitmap table.
public(package) fun new(ctx: &mut TxContext): Table<u32, u256> {
    table::new<u32, u256>(ctx)
}

/// Flip an initialized tick bit in the bitmap.
public(package) fun flip_tick(bitmap: &mut Table<u32, u256>, encoded_tick: u32, tick_spacing: u32) {
    // Compress tick
    let compressed = compress(encoded_tick, tick_spacing);
    let (word_pos, bit_pos) = position(compressed);

    // Read word
    let word = if (table::contains(bitmap, word_pos)) {
        *table::borrow(bitmap, word_pos)
    } else {
        0
    };

    // Flip bit
    let next_word = word ^ bit_mask(bit_pos);

    // Write word
    if (table::contains(bitmap, word_pos)) {
        *table::borrow_mut(bitmap, word_pos) = next_word;
    } else {
        table::add(bitmap, word_pos, next_word);
    };
}

/// Return the closest initialized tick strictly below the current encoded tick.
public(package) fun next_below(
    bitmap: &Table<u32, u256>,
    current_tick: u32,
    tick_spacing: u32,
): (bool, u32) {
    // Initialize search
    let current_compressed = compress(current_tick, tick_spacing);
    let mut word_pos = current_compressed / WORD_SIZE;
    let mut bit_pos = current_compressed % WORD_SIZE;

    // Search words
    loop {
        // Read current word
        let word = if (table::contains(bitmap, word_pos)) {
            *table::borrow(bitmap, word_pos)
        } else {
            0
        };

        // Search below current bit within this word
        if (bit_pos > 0) {
            let next_bit = next_bit_below(word, bit_pos - 1);
            if (next_bit < WORD_SIZE) {
                return (true, decompress(word_pos * WORD_SIZE + next_bit, tick_spacing))
            };
        };

        if (word_pos == 0) {
            return (false, 0)
        };

        // Move to previous word
        word_pos = word_pos - 1;
        bit_pos = WORD_SIZE;
    }
}

/// Return the closest initialized tick strictly above the current encoded tick.
public(package) fun next_above(
    bitmap: &Table<u32, u256>,
    current_tick: u32,
    tick_spacing: u32,
): (bool, u32) {
    // Initialize search
    let current_compressed = compress(current_tick, tick_spacing);
    let max_compressed = max_compressed(tick_spacing);
    let mut word_pos = current_compressed / WORD_SIZE;
    let mut bit_pos = (current_compressed % WORD_SIZE) + 1;

    // Search words
    loop {
        // Stop once search passes the usable bitmap range
        if (word_pos * WORD_SIZE + bit_pos > max_compressed) {
            return (false, 0)
        };

        // Read current word
        let word = if (table::contains(bitmap, word_pos)) {
            *table::borrow(bitmap, word_pos)
        } else {
            0
        };

        // Search above current bit within this word
        if (bit_pos < WORD_SIZE) {
            let next_bit = next_bit_above(word, bit_pos);
            if (next_bit < WORD_SIZE) {
                let compressed = word_pos * WORD_SIZE + next_bit;
                if (compressed <= max_compressed) {
                    return (true, decompress(compressed, tick_spacing))
                };
                return (false, 0)
            };
        };

        // Move to next word
        word_pos = word_pos + 1;
        bit_pos = 0;
    }
}

/// Return the word position and bit position of a compressed tick
fun position(compressed_tick: u32): (u32, u32) {
    // Split compressed tick into bitmap word and bit offset
    (compressed_tick / WORD_SIZE, compressed_tick % WORD_SIZE)
}

/// Return the closest set bit below or at start_bit, or WORD_SIZE when absent.
fun next_bit_below(word: u256, start_bit: u32): u32 {
    // Scan downward
    let mut i = start_bit + 1;
    while (i > 0) {
        let bit = i - 1;
        if ((word & bit_mask(bit)) != 0) {
            return bit
        };
        i = bit;
    };
    WORD_SIZE
}

/// Return the closest set bit above or at start_bit, or WORD_SIZE when absent.
fun next_bit_above(word: u256, start_bit: u32): u32 {
    // Scan upward
    let mut i = start_bit;
    while (i < WORD_SIZE) {
        if ((word & bit_mask(i)) != 0) {
            return i
        };
        i = i + 1;
    };
    WORD_SIZE
}

/// Compress an encoded tick into a non-negative bitmap index.
fun compress(encoded_tick: u32, tick_spacing: u32): u32 {
    // Read compressed distance from zero tick
    let max_abs_compressed = constants::max_tick_abs() / tick_spacing;
    let abs_compressed = tick_math::abs_tick(encoded_tick) / tick_spacing;

    // Place negative ticks below center and positive ticks above center
    if (tick_math::is_negative_tick(encoded_tick)) {
        max_abs_compressed - abs_compressed
    } else {
        max_abs_compressed + abs_compressed
    }
}

/// Decompress a bitmap index back into an encoded usable tick.
fun decompress(compressed_tick: u32, tick_spacing: u32): u32 {
    // Read bitmap center
    let max_abs_compressed = constants::max_tick_abs() / tick_spacing;

    // Decode lower or upper side of zero tick
    if (compressed_tick <= max_abs_compressed) {
        constants::tick_offset() - ((max_abs_compressed - compressed_tick) * tick_spacing)
    } else {
        constants::tick_offset() + ((compressed_tick - max_abs_compressed) * tick_spacing)
    }
}

/// Return the maximum compressed bitmap index for the configured spacing.
fun max_compressed(tick_spacing: u32): u32 {
    // Count both sides of the zero tick
    (constants::max_tick_abs() / tick_spacing) * 2
}

/// Return a u256 mask with exactly one bit set.
fun bit_mask(bit: u32): u256 {
    // Shift one into the requested bit position
    1u256 << (bit as u8)
}
