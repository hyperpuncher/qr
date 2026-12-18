set shell := ["bash", "-euo", "pipefail", "-c"]

vet_flags := "-vet -vet-cast -vet-style -vet-semicolon -vet-tabs"
release_flags := '-o:speed -source-code-locations:filename -no-rpath -extra-linker-flags:"-s"'

default:
	@just --list

fmt:
	odinfmt -w .
	bun fmt

check:
	odin check . -no-entry-point {{vet_flags}}
	odin check . -no-entry-point -target:js_wasm32 {{vet_flags}}
	odin check . -no-entry-point -target:wasi_wasm32 {{vet_flags}}
	odin check wasm -target:freestanding_wasm32 {{vet_flags}}
	odin check examples/demo {{vet_flags}}
	bun check

test:
	mkdir -p build
	odin test . -out:build/qr-test -define:ODIN_TEST_FAIL_ON_BAD_MEMORY=true {{vet_flags}}

build profile="dev":
	mkdir -p build/{{profile}}
	odin build examples/demo -out:build/{{profile}}/qr-demo {{ if profile == "release" { release_flags } else if profile == "dev" { "-debug" } else { error("invalid profile: " + profile) } }} {{vet_flags}}

build-wasm:
	odin build wasm -target:freestanding_wasm32 -o:speed -disable-assert -out:wasm/qr.wasm {{vet_flags}}

test-wasm: build-wasm
	bun -e 'import { loadQr, Ecc } from "./wasm/qr.js"; const qr = await loadQr(); const res = qr.encodeText("Hello, world!", { ecc: Ecc.Low }); const svg = qr.toSvg("Hello, world!", { ecc: Ecc.Low, border: 4 }); if (!res || res.size !== 21 || !svg || !svg.includes("M4,4h7v1h-7z")) throw new Error("wasm smoke test failed");'

dev: (build "dev")
	./build/dev/qr-demo
