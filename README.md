# `mex` — MEX1 / MATS Unified 3D Asset & GPU Material Exchange Container

Freestanding, zero-libc, zero-heap dual-arch (`x86_64` + `AArch64` + `EXE1`) implementation of **`MEX v1`** (`.mex` UTF-8 text and `.mexb` deterministic binary container, magic `"MEX1"` / `0x3158454D`) and its unified GPU material contract (**`MATS`** / `MexMaterialParams`).

## Overview

`MEX1` is a universal, GPU-ready 3D exchange format covering:
- **Modular & Monolithic Containers (`MEX_KIND_*`)**: `ASSET`, `MESH`, `RIG`, `CLIP`, and standalone `MAT` libraries linked via content-addressed `BLAKE3-256` references (`MEX_SEC_MREF`).
- **One Canonical Coordinate Space**: Y-up, right-handed, `1.0 unit = 1.0 meter`, CCW front-face winding, `(0, 0)` top-left UVs, `+Y` tangent-space normals with explicit `bitangent_sign` in `qtangent32`. Zero `up_axis`, `handedness`, or `winding` flags.
- **0-ULP Crack-Free Integer-Lattice Geometry**: Global integer coordinates `g = base_i32 + local_u16` (`|g| <= 2^24`) multiplied by an exact normal power-of-two `scale_f32 = bitcast((127 + grid_exp) << 23)` (`grid_exp` in `[-63, +40]`), guaranteeing bit-identical `f32` reconstruction across `MexVertexChunk` boundaries.
- **Split GPU SoA Streams**: `VPOS` (`8 B/vert`), `VATTR` (`8 B/vert`, `qtangent32` + `uv0_f16x2`), `VSKIN` (`MexSkin2Bone` / `MexSkin4Compact` / `MexSkin4Wide`), `VMORPH`, `MVERTS`, `MTRIS`, `MDESC`, `MCONES` — all `u32`-aligned with zero sub-word fields in GPU-read structs.
- **Deterministic Skinning & `O(V)` Seam-Twin Proof**: Hamilton largest-remainder weight quantization (`sum == 255` or `65535`), `(weight DESC, joint_idx ASC)` canonicalization preventing DQS antipodal flips, and a caller-arena `O(V)` open-addressed seam-twin equality validator.
- **Deformation-Aware Culling**: Static meshes carry `MCONES` + `MEX_MLT_F_STATIC_CONE_VALID`; `SKINNED`/`MORPHED` assets strictly forbid `MCONES` and static cones and use pose-sound bone-reach spheres + GPU `MexDynamicBound`.
- **Unified GPU Materials (`MATS`)**: `128 B` `MexMaterialParams` (zero `u8`/`u16` fields, packed bindless `(samp_idx: u8 << 24) | tex_idx: u24` handles referencing `TEX1` `.tex` textures from `sharkkhq/tex`), `MexTextureRef`, `MexTintBinding`, and explicit `MexLossDisclosure` records.
- **Reversible Pre-Filtering (`mex_filter`)**: Byte-plane transpose + lane delta coding designed to pair with `SPK1` (`sharkkhq/spk`) LZ4/ZSTD chunks.
- **Two-Tier `.mex` Text Twin**: Strict UTF-8 (no BOM, no bare CR), acyclic `@name` references, `< 4,096` inline vertices for Tier-1 procedural/low-poly assets, and `blake3:` bulk references for Tier-2 streams.

## Repository Layout

| Path | Description |
| :--- | :--- |
| `sapphire.toml` | Sapphire package manifest (`mex = "mex"`) |
| `src/mex.hydro` → `mex/mex.asm` | Core `MEX1` structs, lattice codec, `qtangent32`, Hamilton quantizer, `.mexb` builder & snapshot-before-validate `mex_validate_mexb` |
| `src/mex_mat.hydro` → `mex/mex_mat.asm` | `MATS` structs (`MexMaterialParams` 128 B, `MexMatSectionHeader` 64 B, `MexMaterialSlotDesc`, `MexTextureRef`, `MexTintBinding`, `MexLossDisclosure`), validator & builder |
| `src/mex_filter.hydro` → `mex/mex_filter.asm` | Reversible byte-plane transpose + delta pre-filter (`mex_filter_encode` / `mex_filter_decode`) |
| `src/mex_text.hydro` → `mex/mex_text.asm` | Tier-1 `.mex` UTF-8 text parser, `.mexb` compiler, and deterministic writer |
| `tests/test_core.hydro` | Comprehensive round-trip and adversarial verification suite |
| `tests/host_test.asm` | Dual-arch + macOS (`sysv_x64`, `aapcs64`, `darwin_a64`) test runner |
| `tests/exe_smoke.asm` | Freestanding `EXE1` smoke binary importing all `mex/*.asm` modules |
| `docs/spec.md` | Normative `MEX1` / `MATS` wire and text format specification |

## Building & Testing

Requires the Sapphire/Hydro toolchain (`sapphire`, `hydro`) and `qemu-aarch64` for cross-architecture testing on Linux `x86_64`:

```sh
make all      # Run contract checks (sysv_x64, aapcs64, darwin_a64), native x64 + QEMU arm64 tests, and EXE1 smoke builds
make hydro    # Recompile src/*.hydro -> mex/*.asm (--reproducible)
make check    # Run sapphire check --contracts across sysv_x64, aapcs64, darwin_a64
make test     # Build and run ./build/mex_test_x64 and qemu-aarch64 ./build/mex_test_arm64
make exe      # Build dual-arch freestanding EXE1 smoke binaries
make clean    # Remove build/
```

## License

MIT — see [LICENSE](LICENSE).
