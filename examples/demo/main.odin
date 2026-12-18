package main

import qr "../.."
import "core:fmt"
import "core:strings"

main :: proc() {
	do_basic_demo()
	do_variety_demo()
	do_segment_demo()
	do_mask_demo()
}

do_basic_demo :: proc() {
	text := "Hello, world!"
	err_cor_lvl := qr.Ecc.Low

	qrcode: [qr.BUFFER_LEN_MAX]u8
	temp_buffer: [qr.BUFFER_LEN_MAX]u8
	if qr.encode_text(text, temp_buffer[:], qrcode[:], err_cor_lvl) {
		print_qr(qrcode[:])
	}
}

do_variety_demo :: proc() {
	qrcode: [qr.BUFFER_LEN_MAX]u8
	temp_buffer: [qr.BUFFER_LEN_MAX]u8

	if qr.encode_text(
		"314159265358979323846264338327950288419716939937510",
		temp_buffer[:],
		qrcode[:],
		.Medium,
	) {
		print_qr(qrcode[:])
	}

	if qr.encode_text(
		"DOLLAR-AMOUNT:$39.87 PERCENTAGE:100.00% OPERATIONS:+-*/",
		temp_buffer[:],
		qrcode[:],
		.High,
	) {
		print_qr(qrcode[:])
	}

	if qr.encode_text(
		"こんにちwa、世界！ αβγδ",
		temp_buffer[:],
		qrcode[:],
		.Quartile,
	) {
		print_qr(qrcode[:])
	}

	alice :=
		"Alice was beginning to get very tired of sitting by her sister on the bank, " +
		"and of having nothing to do: once or twice she had peeped into the book her sister was reading, " +
		"but it had no pictures or conversations in it, 'and what is the use of a book,' thought Alice " +
		"'without pictures or conversations?' So she was considering in her own mind (as well as she could, " +
		"for the hot day made her feel very sleepy and stupid), whether the pleasure of making a " +
		"daisy-chain would be worth the trouble of getting up and picking the daisies, when suddenly " +
		"a White Rabbit with pink eyes ran close by her."
	if qr.encode_text(alice, temp_buffer[:], qrcode[:], .High) {
		print_qr(qrcode[:])
	}
}

do_segment_demo :: proc() {
	qrcode: [qr.BUFFER_LEN_MAX]u8
	temp_buffer: [qr.BUFFER_LEN_MAX]u8

	{ 	// Illustration "silver"
		silver0 :: "THE SQUARE ROOT OF 2 IS 1."
		silver1 :: "41421356237309504880168872420969807856967187537694807317667973799"
		if qr.encode_text(silver0 + silver1, temp_buffer[:], qrcode[:], .Low) {
			print_qr(qrcode[:])
		}

		seg_buf0: [64]u8
		seg_buf1: [64]u8
		segs := [?]qr.Segment {
			qr.make_alphanumeric(silver0, seg_buf0[:]),
			qr.make_numeric(silver1, seg_buf1[:]),
		}
		if qr.encode_segments(segs[:], .Low, temp_buffer[:], qrcode[:]) {
			print_qr(qrcode[:])
		}
	}

	{ 	// Illustration "golden"
		golden0 :: "Golden ratio φ = 1."
		golden1 :: "6180339887498948482045868343656381177203091798057628621354486227052604628189024497072072041893911374"
		golden2 :: "......"
		if qr.encode_text(golden0 + golden1 + golden2, temp_buffer[:], qrcode[:], .Low) {
			print_qr(qrcode[:])
		}

		seg_buf0: [64]u8
		seg_buf1: [64]u8
		seg_buf2: [16]u8
		segs := [?]qr.Segment {
			qr.make_bytes(transmute([]u8)string(golden0), seg_buf0[:]),
			qr.make_numeric(golden1, seg_buf1[:]),
			qr.make_alphanumeric(golden2, seg_buf2[:]),
		}
		if qr.encode_segments(segs[:], .Low, temp_buffer[:], qrcode[:]) {
			print_qr(qrcode[:])
		}
	}

	{ 	// Illustration "Madoka"
		madoka :: "「魔法少女まどか☆マギカ」って、　ИАИ　ｄｅｓｕ　κα？"
		if qr.encode_text(madoka, temp_buffer[:], qrcode[:], .Low) {
			print_qr(qrcode[:])
		}

		kanji_chars := [?]int {
			0x0035,
			0x1002,
			0x0FC0,
			0x0AED,
			0x0AD7,
			0x015C,
			0x0147,
			0x0129,
			0x0059,
			0x01BD,
			0x018D,
			0x018A,
			0x0036,
			0x0141,
			0x0144,
			0x0001,
			0x0000,
			0x0249,
			0x0240,
			0x0249,
			0x0000,
			0x0104,
			0x0105,
			0x0113,
			0x0115,
			0x0000,
			0x0208,
			0x01FF,
			0x0008,
		}
		seg_buf: [64]u8
		seg := qr.Segment {
			mode       = .Kanji,
			num_chars  = len(kanji_chars),
			data       = seg_buf[:],
			bit_length = 0,
		}
		for ch in kanji_chars {
			for j := uint(12);; j -= 1 {
				seg_buf[seg.bit_length >> 3] |= u8((ch >> j) & 1) << uint(7 - (seg.bit_length & 7))
				seg.bit_length += 1
				if j == 0 {
					break
				}
			}
		}
		segs := [1]qr.Segment{seg}
		if qr.encode_segments(segs[:], .Low, temp_buffer[:], qrcode[:]) {
			print_qr(qrcode[:])
		}
	}
}

do_mask_demo :: proc() {
	qrcode: [qr.BUFFER_LEN_MAX]u8
	temp_buffer: [qr.BUFFER_LEN_MAX]u8

	if qr.encode_text("https://www.nayuki.io/", temp_buffer[:], qrcode[:], .High, mask = .Auto) {
		print_qr(qrcode[:])
	}
	if qr.encode_text("https://www.nayuki.io/", temp_buffer[:], qrcode[:], .High, mask = .Mask_3) {
		print_qr(qrcode[:])
	}

	wiki :: "維基百科（Wikipedia，聆聽i/ˌwɪkᵻˈpiːdi.ə/）是一個自由內容、公開編輯且多語言的網路百科全書協作計畫"
	for msk in ([?]qr.Mask{.Mask_0, .Mask_1, .Mask_5, .Mask_7}) {
		if qr.encode_text(wiki, temp_buffer[:], qrcode[:], .Medium, mask = msk) {
			print_qr(qrcode[:])
		}
	}
}

print_qr :: proc(qrcode: []u8) {
	size := qr.get_size(qrcode)
	border :: 4
	sb := strings.builder_make()
	defer strings.builder_destroy(&sb)
	for y in -border ..< size + border {
		for x in -border ..< size + border {
			strings.write_string(&sb, "##" if qr.get_module(qrcode, x, y) else "  ")
		}
		strings.write_byte(&sb, '\n')
	}
	strings.write_byte(&sb, '\n')
	fmt.print(strings.to_string(sb))
}
