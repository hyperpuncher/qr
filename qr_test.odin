#+build !js
#+build !freestanding
package qr

import "core:math/rand"
import "core:slice"
import "core:strings"
import "core:testing"

@(private = "file")
hash_qr :: proc(qrcode: []u8) -> u64 {
	sz := get_size(qrcode)
	h: u64 = 14695981039346656037
	for y in 0 ..< sz {
		for x in 0 ..< sz {
			h ~= u64(1 if get_module(qrcode, x, y) else 0)
			h *= 1099511628211
		}
	}
	return h
}

@(test)
test_encode_golden :: proc(t: ^testing.T) {
	Text_Case :: struct {
		text:      string,
		ecl:       Ecc,
		mask:      Mask,
		boost_ecl: bool,
		size:      int,
		hash:      u64,
	}
	alice ::
		"Alice was beginning to get very tired of sitting by her sister on the bank, " +
		"and of having nothing to do: once or twice she had peeped into the book her sister was reading, " +
		"but it had no pictures or conversations in it, 'and what is the use of a book,' thought Alice " +
		"'without pictures or conversations?' So she was considering in her own mind (as well as she could, " +
		"for the hot day made her feel very sleepy and stupid), whether the pleasure of making a " +
		"daisy-chain would be worth the trouble of getting up and picking the daisies, when suddenly " +
		"a White Rabbit with pink eyes ran close by her."

	cases := [?]Text_Case {
		{"Hello, world!", .Low, .Auto, true, 21, 0xA3DC391A77D556DB},
		{"Hello, world!", .Low, .Auto, false, 21, 0xDF4B912A15877921},
		{
			"314159265358979323846264338327950288419716939937510",
			.Medium,
			.Auto,
			true,
			25,
			0x8A2F04356F9D4EAF,
		},
		{
			"DOLLAR-AMOUNT:$39.87 PERCENTAGE:100.00% OPERATIONS:+-*/",
			.High,
			.Auto,
			true,
			37,
			0xA4899A8134782D3F,
		},
		{"こんにちwa、世界！ αβγδ", .Quartile, .Auto, true, 33, 0xDDA2AAC0808727A4},
		{"https://www.nayuki.io/", .High, .Auto, true, 29, 0x53702EC6D4D29CF2},
		{"https://www.nayuki.io/", .High, .Mask_3, true, 29, 0x8C178CC7CB51DC9D},
		{alice, .High, .Auto, true, 121, 0x8CB0239A861D0273},
	}

	qrcode: [BUFFER_LEN_MAX]u8
	temp: [BUFFER_LEN_MAX]u8
	for tc in cases {
		ok := encode_text(
			tc.text,
			temp[:],
			qrcode[:],
			tc.ecl,
			mask = tc.mask,
			boost_ecl = tc.boost_ecl,
		)
		testing.expect_value(t, ok, true)
		testing.expect_value(t, get_size(qrcode[:]), tc.size)
		testing.expect_value(t, hash_qr(qrcode[:]), tc.hash)
	}

	// Binary data with NUL byte, explicit version range, explicit mask, no ECC boost
	raw := [4]u8{0x00, 0xE3, 0x81, 0x82}
	ok := encode_binary(
		raw[:],
		temp[:],
		qrcode[:],
		.High,
		min_version = 2,
		max_version = 7,
		mask = .Mask_4,
		boost_ecl = false,
	)
	testing.expect_value(t, ok, true)
	testing.expect_value(t, get_size(qrcode[:]), 25)
	testing.expect_value(t, hash_qr(qrcode[:]), u64(0x303C01FB6504B7E9))

	// Aliasing temp_buffer as data in encode_binary still produces identical output
	copy(temp[:len(raw)], raw[:])
	ok = encode_binary(
		temp[:len(raw)],
		temp[:],
		qrcode[:],
		.High,
		min_version = 2,
		max_version = 7,
		mask = .Mask_4,
		boost_ecl = false,
	)
	testing.expect_value(t, ok, true)
	testing.expect_value(t, hash_qr(qrcode[:]), u64(0x303C01FB6504B7E9))

	// ECI + Byte segment
	eci_buf: [3]u8
	byte_buf: [3]u8
	msg := [3]u8{'A', 'B', 'C'}
	segs := [?]Segment{make_eci(26, eci_buf[:]), make_bytes(msg[:], byte_buf[:])}
	ok = encode_segments(segs[:], .Medium, temp[:], qrcode[:])
	testing.expect_value(t, ok, true)
	testing.expect_value(t, get_size(qrcode[:]), 21)
	testing.expect_value(t, hash_qr(qrcode[:]), u64(0xC7F87937629D0957))
}

@(test)
test_encode_boundaries :: proc(t: ^testing.T) {
	qrcode: [BUFFER_LEN_MAX]u8
	temp: [BUFFER_LEN_MAX]u8

	// Empty text encodes cleanly at version 1
	testing.expect_value(t, encode_text("", temp[:], qrcode[:], .Low), true)
	testing.expect_value(t, get_size(qrcode[:]), 21)

	// Out-of-bounds module reads return false
	testing.expect_value(t, get_module(qrcode[:], -1, 0), false)
	testing.expect_value(t, get_module(qrcode[:], 0, -1), false)
	testing.expect_value(t, get_module(qrcode[:], 21, 0), false)
	testing.expect_value(t, get_module(qrcode[:], 0, 21), false)
	testing.expect_value(t, get_module(nil, 0, 0), false)

	// Data too large for version 1 fails and zeroes size
	ok := encode_text(
		"This string is definitely too long for a version 1 QR code.",
		temp[:],
		qrcode[:],
		.High,
		min_version = 1,
		max_version = 1,
	)
	testing.expect_value(t, ok, false)
	testing.expect_value(t, qrcode[0], u8(0))

	// Max capacity numeric string (7089 digits) succeeds; 7090 fails
	digits := make([]u8, 7090)
	defer delete(digits)
	for i in 0 ..< len(digits) {
		digits[i] = '0' + u8(i % 10)
	}
	testing.expect_value(t, encode_text(string(digits[:7089]), temp[:], qrcode[:], .Low), true)
	testing.expect_value(t, get_size(qrcode[:]), 177)
	testing.expect_value(t, encode_text(string(digits), temp[:], qrcode[:], .Low), false)
	testing.expect_value(t, qrcode[0], u8(0))
}

@(private = "file")
add_ecc_and_interleave_reference :: proc(
	data: []u8,
	version: int,
	ecl: Ecc,
	allocator := context.allocator,
) -> []u8 {
	num_blocks := int(NUM_ERROR_CORRECTION_BLOCKS[ecl][version - 1])
	block_ecc_len := int(ECC_CODEWORDS_PER_BLOCK[ecl][version - 1])
	raw_codewords := get_num_raw_data_modules(version) / 8
	num_short_blocks := num_blocks - raw_codewords % num_blocks
	short_block_len := raw_codewords / num_blocks

	blocks := make([][]u8, num_blocks, allocator)
	defer {
		for b in blocks {
			delete(b, allocator)
		}
		delete(blocks, allocator)
	}
	generator := make([]u8, block_ecc_len, allocator)
	defer delete(generator, allocator)
	reed_solomon_compute_divisor(block_ecc_len, generator)

	k := 0
	for i in 0 ..< num_blocks {
		block := make([]u8, short_block_len + 1, allocator)
		dat_len := short_block_len - block_ecc_len + (0 if i < num_short_blocks else 1)
		copy(block[:dat_len], data[k:k + dat_len])
		reed_solomon_compute_remainder(
			data[k:k + dat_len],
			generator,
			block[short_block_len + 1 - block_ecc_len:],
		)
		k += dat_len
		blocks[i] = block
	}

	result := make([]u8, raw_codewords, allocator)
	out_idx := 0
	for i in 0 ..< short_block_len + 1 {
		for j in 0 ..< num_blocks {
			if i != short_block_len - block_ecc_len || j >= num_short_blocks {
				result[out_idx] = blocks[j][i]
				out_idx += 1
			}
		}
	}
	return result
}

@(test)
test_add_ecc_and_interleave_all_versions :: proc(t: ^testing.T) {
	rng := rand.create(0x1234_5678)
	gen := rand.default_random_generator(&rng)

	for version in VERSION_MIN ..= VERSION_MAX {
		for ecl in Ecc {
			data_len := get_num_data_codewords(version, ecl)
			pure_data := make([]u8, data_len)
			defer delete(pure_data)
			for i in 0 ..< data_len {
				pure_data[i] = u8(rand.uint32(gen) & 0xFF)
			}
			expect_output := add_ecc_and_interleave_reference(pure_data, version, ecl)
			defer delete(expect_output)

			data_and_ecc_len := get_num_raw_data_modules(version) / 8
			padded_data := make([]u8, data_and_ecc_len)
			defer delete(padded_data)
			copy(padded_data[:data_len], pure_data)

			actual_output := make([]u8, data_and_ecc_len)
			defer delete(actual_output)
			add_ecc_and_interleave(padded_data, version, ecl, actual_output)

			testing.expectf(
				t,
				slice.equal(actual_output, expect_output),
				"mismatch at ver=%d ecl=%v",
				version,
				ecl,
			)
		}
	}
}

@(test)
test_reed_solomon :: proc(t: ^testing.T) {
	mul_cases := [?][3]u8 {
		{0x00, 0x00, 0x00},
		{0x01, 0x01, 0x01},
		{0x02, 0x02, 0x04},
		{0x00, 0x6E, 0x00},
		{0xB2, 0xDD, 0xE6},
		{0x41, 0x11, 0x25},
		{0x05, 0x75, 0xBC},
		{0xFF, 0xFF, 0xE2},
	}
	for tc in mul_cases {
		testing.expect_value(t, reed_solomon_multiply(tc[0], tc[1]), tc[2])
	}

	gen30: [30]u8
	reed_solomon_compute_divisor(5, gen30[:5])
	testing.expect(t, slice.equal(gen30[:5], []u8{0x1F, 0xC6, 0x3F, 0x93, 0x74}))

	reed_solomon_compute_divisor(30, gen30[:])
	testing.expect_value(t, gen30[0], u8(0xD4))
	testing.expect_value(t, gen30[13], u8(0xD9))
	testing.expect_value(t, gen30[29], u8(0x96))

	data := [43]u8 {
		0x38,
		0x71,
		0xDB,
		0xF9,
		0xD7,
		0x28,
		0xF6,
		0x8E,
		0xFE,
		0x5E,
		0xE6,
		0x7D,
		0x7D,
		0xB2,
		0xA5,
		0x58,
		0xBC,
		0x28,
		0x23,
		0x53,
		0x14,
		0xD5,
		0x61,
		0xC0,
		0x20,
		0x6C,
		0xDE,
		0xDE,
		0xFC,
		0x79,
		0xB0,
		0x8B,
		0x78,
		0x6B,
		0x49,
		0xD0,
		0x1A,
		0xAD,
		0xF3,
		0xEF,
		0x52,
		0x7D,
		0x9A,
	}
	rem: [30]u8
	reed_solomon_compute_remainder(data[:], gen30[:], rem[:])
	testing.expect_value(t, rem[0], u8(0xCE))
	testing.expect_value(t, rem[12], u8(0xCA))
	testing.expect_value(t, rem[29], u8(0xB3))
}

@(test)
test_capacity_and_alignment_tables :: proc(t: ^testing.T) {
	Capacity_Case :: struct {
		ver:    int,
		ecl:    Ecc,
		expect: int,
	}
	for tc in ([?]Capacity_Case{{3, .Medium, 44}, {7, .Low, 156}, {16, .Quartile, 325}, {22, .High, 442}, {35, .Medium, 1812}, {40, .Medium, 2334}}) {
		testing.expect_value(t, get_num_data_codewords(tc.ver, tc.ecl), tc.expect)
	}

	Align_Case :: struct {
		ver:    int,
		expect: []u8,
	}
	for tc in ([?]Align_Case{{1, {}}, {2, {6, 18}}, {7, {6, 22, 38}}, {16, {6, 26, 50, 74}}, {32, {6, 34, 60, 86, 112, 138}}, {40, {6, 30, 58, 86, 114, 142, 170}}}) {
		pos: [7]u8
		num := get_alignment_pattern_positions(tc.ver, &pos)
		testing.expect(t, slice.equal(pos[:num], tc.expect))
	}
}

@(test)
test_segments_and_overflow :: proc(t: ^testing.T) {
	// Mode classification
	testing.expect_value(t, is_numeric(""), true)
	testing.expect_value(t, is_numeric("79068"), true)
	testing.expect_value(t, is_numeric("79A68"), false)
	testing.expect_value(t, is_alphanumeric(""), true)
	testing.expect_value(t, is_alphanumeric("+123 ABC$%*+-./:"), true)
	testing.expect_value(t, is_alphanumeric("abc"), false)
	testing.expect_value(t, is_alphanumeric("XYZ!"), false)

	// Bit packing for each segment type
	buf: [5]u8
	num := make_numeric("3141592653", buf[:])
	testing.expect_value(t, num.bit_length, 34)
	testing.expect(t, slice.equal(num.data, []u8{0x4E, 0x89, 0xF4, 0x24, 0xC0}))

	alpha := make_alphanumeric("Q R", buf[:3])
	testing.expect_value(t, alpha.bit_length, 17)
	testing.expect(t, slice.equal(alpha.data, []u8{0x96, 0xCD, 0x80}))

	eci1 := make_eci(127, buf[:1])
	testing.expect_value(t, eci1.bit_length, 8)
	testing.expect(t, slice.equal(eci1.data, []u8{0x7F}))

	eci2 := make_eci(10345, buf[:2])
	testing.expect_value(t, eci2.bit_length, 16)
	testing.expect(t, slice.equal(eci2.data, []u8{0xA8, 0x69}))

	eci3 := make_eci(999999, buf[:3])
	testing.expect_value(t, eci3.bit_length, 24)
	testing.expect(t, slice.equal(eci3.data, []u8{0xCF, 0x42, 0x3F}))

	// Exact i16 bit-length boundary and overflow behavior
	Bound_Case :: struct {
		mode:      Mode,
		max_chars: int,
		max_bytes: int,
	}
	for tc in ([?]Bound_Case{{.Numeric, 9830, 4096}, {.Alphanumeric, 5957, 4096}, {.Byte, 4095, 4095}, {.Kanji, 2520, 4095}}) {
		sz, ok := calc_segment_buffer_size(tc.mode, tc.max_chars)
		testing.expect_value(t, ok, true)
		testing.expect_value(t, sz, tc.max_bytes)

		_, over := calc_segment_buffer_size(tc.mode, tc.max_chars + 1)
		testing.expect_value(t, over, false)
		_, neg := calc_segment_buffer_size(tc.mode, -1)
		testing.expect_value(t, neg, false)
	}

	// Character count field width transitions across version bands (1-9, 10-26, 27-40)
	mixed := [?]Segment {
		{.Eci, 0, nil, 8},
		{.Numeric, 7, nil, 24},
		{.Alphanumeric, 1, nil, 6},
		{.Kanji, 4, nil, 52},
	}
	b9, ok9 := get_total_bits(mixed[:], 9)
	b21, ok21 := get_total_bits(mixed[:], 21)
	b27, ok27 := get_total_bits(mixed[:], 27)
	testing.expect(t, ok9 && b9 == 133 && ok21 && b21 == 139 && ok27 && b27 == 145)

	// Character count overflow at version 1 (8-bit count) vs valid at version 10 (16-bit count)
	big_byte := [1]Segment{{.Byte, 4093, nil, 32744}}
	_, ok_v1 := get_total_bits(big_byte[:], 1)
	b_v10, ok_v10 := get_total_bits(big_byte[:], 10)
	testing.expect(t, !ok_v1 && ok_v10 && b_v10 == 32764)
}

@(test)
test_render_helpers :: proc(t: ^testing.T) {
	qrcode, temp: [BUFFER_LEN_MAX]u8
	testing.expect_value(t, encode_text("Hello, world!", temp[:], qrcode[:], .Low), true)

	// Grayscale with border=2, scale=2 -> (21 + 4) * 2 = 50
	dim := pixel_dimension(qrcode[:], border = 2, scale = 2)
	testing.expect_value(t, dim, 50)
	gray := make([]u8, dim * dim)
	defer delete(gray)
	got_dim, ok := write_gray(qrcode[:], gray, border = 2, scale = 2)
	testing.expect(t, ok && got_dim == 50)
	// Quiet zone corner is background (255), top-left finder module (0,0) at (4,4) is dark (0)
	testing.expect_value(t, gray[0], u8(255))
	testing.expect_value(t, gray[4 * dim + 4], u8(0))
	testing.expect_value(t, gray[5 * dim + 5], u8(0))

	// RGBA buffer too small fails cleanly
	small_rgba: [10][4]u8
	_, small_ok := write_rgba(qrcode[:], small_rgba[:])
	testing.expect_value(t, small_ok, false)

	// RGBA with default border=4, scale=1 -> 29x29
	rgba_dim := pixel_dimension(qrcode[:])
	rgba := make([][4]u8, rgba_dim * rgba_dim)
	defer delete(rgba)
	got_rgba_dim, rgba_ok := write_rgba(qrcode[:], rgba)
	testing.expect(t, rgba_ok && got_rgba_dim == 29)
	testing.expect_value(t, rgba[0], [4]u8{255, 255, 255, 255})
	testing.expect_value(t, rgba[4 * 29 + 4], [4]u8{0, 0, 0, 255})

	// SVG output starts with <svg and ends with </svg> and merges top finder row (7 dark modules -> h7)
	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)
	err := write_svg(strings.to_writer(&sb), qrcode[:], border = 4)
	testing.expect_value(t, err, nil)
	svg := strings.to_string(sb)
	testing.expect(t, strings.has_prefix(svg, `<svg xmlns="http://www.w3.org/2000/svg"`))
	testing.expect(t, strings.contains(svg, `viewBox="0 0 29 29"`))
	testing.expect(t, strings.contains(svg, "M4,4h7v1h-7z"))
	testing.expect(t, strings.has_suffix(svg, "</svg>"))
}
