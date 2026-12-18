package qr_wasm

import qr ".."
import "core:io"

@(private = "file")
input_buf: [8192]u8

@(private = "file")
temp_buf: [qr.BUFFER_LEN_MAX]u8

@(private = "file")
code_buf: [qr.BUFFER_LEN_MAX]u8

@(private = "file")
svg_buf: [256 * 1024]u8

main :: proc() {}

@(export)
qr_input_ptr :: proc "c" () -> rawptr {
	return &input_buf[0]
}

@(export)
qr_input_cap :: proc "c" () -> i32 {
	return len(input_buf)
}

@(export)
qr_svg_ptr :: proc "c" () -> rawptr {
	return &svg_buf[0]
}

// Encodes UTF-8 text from input_buf[:text_len].
// Returns QR side length (21..177) on success, or 0 on failure.
@(export)
qr_encode_text :: proc "c" (
	text_len: i32,
	ecc: i32,
	min_version: i32,
	max_version: i32,
	mask: i32,
	boost_ecl: i32,
) -> i32 {
	context = {}
	if text_len < 0 || int(text_len) > len(input_buf) {
		return 0
	}
	if ecc < 0 || ecc > 3 || mask < -1 || mask > 7 {
		return 0
	}
	if min_version < qr.VERSION_MIN || max_version > qr.VERSION_MAX || min_version > max_version {
		return 0
	}
	text := string(input_buf[:text_len])
	ok := qr.encode_text(
		text,
		temp_buf[:],
		code_buf[:],
		qr.Ecc(ecc),
		int(min_version),
		int(max_version),
		qr.Mask(mask),
		boost_ecl != 0,
	)
	if !ok {
		return 0
	}
	return i32(qr.get_size(code_buf[:]))
}

@(export)
qr_get_module :: proc "c" (x, y: i32) -> i32 {
	return 1 if qr.get_module(code_buf[:], int(x), int(y)) else 0
}

// Writes an SVG of the last encoded QR code into svg_buf.
// Returns byte length written, or 0 on error.
@(export)
qr_write_svg :: proc "c" (border: i32) -> i32 {
	context = {}
	if border < 0 || code_buf[0] == 0 {
		return 0
	}
	Slice_Writer :: struct {
		buf: []u8,
		pos: int,
	}
	sw := Slice_Writer {
		buf = svg_buf[:],
	}
	stream := io.Stream {
		data = &sw,
		procedure = proc(
			stream_data: rawptr,
			mode: io.Stream_Mode,
			p: []u8,
			offset: i64,
			whence: io.Seek_From,
		) -> (
			n: i64,
			err: io.Error,
		) {
			s := (^Slice_Writer)(stream_data)
			if mode != .Write {
				return 0, .Empty
			}
			if s.pos + len(p) > len(s.buf) {
				return 0, .Short_Write
			}
			copy(s.buf[s.pos:], p)
			s.pos += len(p)
			return i64(len(p)), nil
		},
	}
	if qr.write_svg(stream, code_buf[:], int(border)) != nil {
		return 0
	}
	return i32(sw.pos)
}
