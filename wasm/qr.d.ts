export const Ecc: Readonly<{
	Low: 0;
	Medium: 1;
	Quartile: 2;
	High: 3;
}>;

export type EccLevel = 0 | 1 | 2 | 3;

export interface EncodeOptions {
	ecc?: EccLevel;
	minVersion?: number;
	maxVersion?: number;
	mask?: -1 | 0 | 1 | 2 | 3 | 4 | 5 | 6 | 7;
	boostEcl?: boolean;
	border?: number;
}

export interface QrResult {
	size: number;
	getModule(x: number, y: number): boolean;
}

export interface QrWasm {
	encodeText(text: string, opts?: EncodeOptions): QrResult | null;
	toSvg(text: string, opts?: EncodeOptions): string | null;
}

export function loadQr(
	wasmSource?:
		string | URL | Response | WebAssembly.Module | ArrayBuffer | ArrayBufferView,
): Promise<QrWasm>;
