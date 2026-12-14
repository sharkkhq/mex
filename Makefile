# sharkkhq/mex — MEX1 / MATS Unified 3D Asset & GPU Material Exchange Container

SAPPHIRE  ?= $(HOME)/Projects/sapphire/sapphire
HYDRO     ?= $(HOME)/Projects/sapphire/hydro
QEMU_A64  ?= qemu-aarch64
BUILD_DIR ?= build

MEX_ASM_DEPS := mex/mex.asm mex/mex_mat.asm mex/mex_filter.asm mex/mex_text.asm

.PHONY: all hydro check test exe clean

all: check test exe

$(BUILD_DIR):
	@mkdir -p $(BUILD_DIR)

# Compile Hydro sources -> portable dual-arch Sapphire assembly (reproducible)
hydro: $(MEX_ASM_DEPS) $(BUILD_DIR)/test_core.asm

mex/mex_mat.asm: src/mex_mat.hydro
	@mkdir -p mex
	$(HYDRO) compile -t portable --reproducible $< -o $@

mex/mex.asm: src/mex.hydro mex/mex_mat.asm
	@mkdir -p mex
	$(HYDRO) compile -t portable --reproducible $< -o $@

mex/mex_filter.asm: src/mex_filter.hydro mex/mex.asm
	@mkdir -p mex
	$(HYDRO) compile -t portable --reproducible $< -o $@

mex/mex_text.asm: src/mex_text.hydro mex/mex.asm mex/mex_mat.asm
	@mkdir -p mex
	$(HYDRO) compile -t portable --reproducible $< -o $@

$(BUILD_DIR)/test_core.asm: tests/test_core.hydro $(MEX_ASM_DEPS) | $(BUILD_DIR)
	$(HYDRO) compile -t portable --reproducible $< -o $@

# Static multi-ABI contract verification (sysv_x64, aapcs64, darwin_a64)
check: $(MEX_ASM_DEPS) $(BUILD_DIR)/test_core.asm
	$(SAPPHIRE) check --target sysv_x64,aapcs64,darwin_a64 --contracts tests/host_test.asm
	$(SAPPHIRE) check --emit exe --prune --target sysv_x64,aapcs64,darwin_a64 --contracts tests/exe_smoke.asm

# Native x86_64 + QEMU AArch64 test binaries
$(BUILD_DIR)/mex_test_x64: tests/host_test.asm $(MEX_ASM_DEPS) $(BUILD_DIR)/test_core.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --target sysv_x64 -o $@ tests/host_test.asm
	@chmod +x $@

$(BUILD_DIR)/mex_test_arm64: tests/host_test.asm $(MEX_ASM_DEPS) $(BUILD_DIR)/test_core.asm | $(BUILD_DIR)
	$(SAPPHIRE) build --target aapcs64 -o $@ tests/host_test.asm
	@chmod +x $@

test: $(BUILD_DIR)/mex_test_x64 $(BUILD_DIR)/mex_test_arm64
	./$(BUILD_DIR)/mex_test_x64
	$(QEMU_A64) ./$(BUILD_DIR)/mex_test_arm64

# Dual-arch freestanding EXE1 smoke builds
exe: $(MEX_ASM_DEPS) | $(BUILD_DIR)
	$(SAPPHIRE) build --emit exe --target sysv_x64 --prune -o $(BUILD_DIR)/mex_smoke_x64.exe tests/exe_smoke.asm
	$(SAPPHIRE) build --emit exe --target aapcs64  --prune -o $(BUILD_DIR)/mex_smoke_arm64.exe tests/exe_smoke.asm

clean:
	rm -rf $(BUILD_DIR)
