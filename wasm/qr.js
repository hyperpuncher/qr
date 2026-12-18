// Minimal zero-dependency ES module wrapper for qr.wasm (freestanding_wasm32).
export const Ecc = Object.freeze({ Low: 0, Medium: 1, Quartile: 2, High: 3 });

const encoder = new TextEncoder();
const decoder = new TextDecoder();

async function instantiate(source) {
	if (source instanceof WebAssembly.Module) {
		return WebAssembly.instantiate(source, {});
	}
	if (source instanceof ArrayBuffer || ArrayBuffer.isView(source)) {
		return (await WebAssembly.instantiate(source, {})).instance;
	}
	const target = source ?? new URL("./qr.wasm", import.meta.url);
	if (target instanceof URL && target.protocol === "file:") {
		const { readFile } = await import("node:fs/promises");
		return (await WebAssembly.instantiate(await readFile(target), {})).instance;
	}
	const response = target instanceof Response ? target : await fetch(target);
	if (
		typeof WebAssembly.instantiateStreaming === "function" &&
		response.headers.get("content-type")?.includes("application/wasm")
	) {
		return (await WebAssembly.instantiateStreaming(response, {})).instance;
	}
	return (await WebAssembly.instantiate(await response.arrayBuffer(), {})).instance;
}

export async function loadQr(wasmSource) {
	const instance = await instantiate(wasmSource);
	const ex = instance.exports;
	const inPtr = ex.qr_input_ptr();
	const inCap = ex.qr_input_cap();
	const svgPtr = ex.qr_svg_ptr();

	function encode(text, opts = {}) {
		const {
			ecc = Ecc.Medium,
			minVersion = 1,
			maxVersion = 40,
			mask = -1,
			boostEcl = true,
		} = opts;
		const dest = new Uint8Array(ex.memory.buffer, inPtr, inCap);
		const { read, written } = encoder.encodeInto(text, dest);
		if (read < text.length) return 0;
		return ex.qr_encode_text(
			written,
			ecc,
			minVersion,
			maxVersion,
			mask,
			boostEcl ? 1 : 0,
		);
	}

	return {
		encodeText(text, opts) {
			const size = encode(text, opts);
			if (size === 0) return null;
			return {
				size,
				getModule: (x, y) => ex.qr_get_module(x, y) !== 0,
			};
		},
		toSvg(text, opts = {}) {
			const size = encode(text, opts);
			if (size === 0) return null;
			const len = ex.qr_write_svg(opts.border ?? 4);
			if (len === 0) return null;
			return decoder.decode(new Uint8Array(ex.memory.buffer, svgPtr, len));
		},
	};
}
