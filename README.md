# qr

single-file, zero-heap, zero-dependency qr code model 2 generator in odin, ported from [project nayuki's qr code generator](https://github.com/nayuki/QR-Code-generator) and optimized with word-parallel `[3]u64` bitset masking and scoring

## features

- **single file**: drop [qr.odin](qr.odin) into any odin project
- **zero heap allocations**: caller-provided buffers only
- **iso/iec 18004 compliant**: all 40 versions, all 4 ecc levels, numeric / alphanumeric / byte / kanji / eci segments, automatic ecc boosting, version ranges, and automatic or manual masking
- **bit-for-bit identical** to project nayuki's c reference across all demo symbols and golden tests
- **zero-dep output helpers**: `write_gray`, `write_rgba`, and run-length-merged `write_svg`

## usage

### vendor

copy `qr.odin` into your project (for example `vendor/qr/qr.odin`) and import it:

```odin
import "vendor/qr"
```

### basic encoding

```odin
code, temp: [qr.BUFFER_LEN_MAX]u8
if qr.encode_text("Hello, world!", temp[:], code[:], .Medium) {
	size := qr.get_size(code[:])
	for y in 0 ..< size {
		for x in 0 ..< size {
			dark := qr.get_module(code[:], x, y)
			// ...
		}
	}
}
```

### sdl3 texture (`write_rgba`)

```odin
code, temp: [qr.BUFFER_LEN_MAX]u8
if qr.encode_text(url, temp[:], code[:], .Medium) {
	dim := qr.pixel_dimension(code[:], border = 4, scale = 1)
	pixels := make([][4]u8, dim * dim, context.temp_allocator)
	qr.write_rgba(code[:], pixels, border = 4, scale = 1)
	surface := sdl.CreateSurfaceFrom(i32(dim), i32(dim), .RGBA32, raw_data(pixels), i32(dim * 4))
	defer sdl.DestroySurface(surface)
	tex := sdl.CreateTextureFromSurface(renderer, surface)
	sdl.SetTextureScaleMode(tex, .NEAREST)
}
```

### png via odin `core:image/png` (`write_gray`)

```odin
import "core:image"
import "core:image/png"

code, temp: [qr.BUFFER_LEN_MAX]u8
if qr.encode_text("https://www.nayuki.io/", temp[:], code[:], .Medium) {
	dim := qr.pixel_dimension(code[:], border = 4, scale = 10)
	img := image.Image{
		width    = dim,
		height   = dim,
		channels = 1,
		depth    = 8,
		pixels   = make([dynamic]u8, dim * dim),
	}
	defer delete(img.pixels)
	qr.write_gray(code[:], img.pixels[:], border = 4, scale = 10)
	_ = png.save_to_file("qr.png", &img, level = .Fastest, filter = .None)
}
```

### svg (`write_svg`)

```odin
sb := strings.builder_make()
defer strings.builder_destroy(&sb)
_ = qr.write_svg(strings.to_writer(&sb), code[:], border = 4)
```

### manual segments

```odin
seg_buf0, seg_buf1: [64]u8
segs := [?]qr.Segment{
	qr.make_alphanumeric("THE SQUARE ROOT OF 2 IS 1.", seg_buf0[:]),
	qr.make_numeric("41421356237309504880", seg_buf1[:]),
}
ok := qr.encode_segments(segs[:], .Low, temp[:], code[:])
```

### wasm (browser / bun / node / deno)

build a zero-import 22 kb (~9.2 kb gzipped) standalone `qr.wasm`:

```sh
just build-wasm
```

```js
import { Ecc, loadQr } from "./wasm/qr.js";

const qr = await loadQr("./build/wasm/qr.wasm");
const svg = qr.toSvg("https://www.nayuki.io/", { ecc: Ecc.Medium, border: 4 });
```

## benchmarks

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/benchmarks-dark.svg">
  <img alt="qr benchmarks" src="docs/benchmarks-light.svg">
</picture>

> measured on amd ryzen 5 5600x, 11 samples median, auto mask + ecc boost (`odin -o:speed -disable-assert` vs release builds of each library)

## development

```sh
just fmt    # format with odinfmt
just check  # type-check with strict -vet flags
just test   # run unit and golden tests with leak tracking
just dev        # build and run examples/demo
just build-wasm # build freestanding build/wasm/qr.wasm
```

## license

mit license, ported from [project nayuki's qr code generator](https://github.com/nayuki/QR-Code-generator) (mit license)
