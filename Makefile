ROM             := release/superfx-vector-lab.sfc
BUILD_DIR       := build
GEN_DIR         := generated
SRC             := src/main.asm src/gsu.asm src/gsu_asm.inc src/hardware.inc src/assets.asm
ASSET_INPUTS    := scripts/generate_assets.py
ASSET_MANIFEST  := $(GEN_DIR)/manifest.json

TOOLS_DIR       := .tools/cc65
CA65            ?= $(shell command -v ca65 2>/dev/null)
LD65            ?= $(shell command -v ld65 2>/dev/null)

ifeq ($(strip $(CA65)),)
CA65            := $(TOOLS_DIR)/bin/ca65
endif
ifeq ($(strip $(LD65)),)
LD65            := $(TOOLS_DIR)/bin/ld65
endif

.PHONY: all clean assets toolchain verify

all: $(ROM)

assets: $(ASSET_MANIFEST)

toolchain: $(TOOLS_DIR)/bin/ca65 $(TOOLS_DIR)/bin/ld65

$(TOOLS_DIR)/bin/ca65 $(TOOLS_DIR)/bin/ld65:
	./scripts/bootstrap_cc65.sh

$(ASSET_MANIFEST): $(ASSET_INPUTS)
	python3 scripts/generate_assets.py --output $(GEN_DIR)

$(BUILD_DIR)/main.o: $(SRC) cfg/superfx-lorom.cfg $(ASSET_MANIFEST) | $(BUILD_DIR)
	@if [ ! -x "$(CA65)" ]; then \
		echo "ca65 not found. Run 'make toolchain' first." >&2; exit 1; \
	fi
	$(CA65) --cpu 65816 -g -I src -I $(GEN_DIR) -o $@ src/main.asm

$(BUILD_DIR):
	mkdir -p $@

release:
	mkdir -p $@

$(ROM): $(BUILD_DIR)/main.o cfg/superfx-lorom.cfg scripts/finalize_rom.py scripts/verify_rom.py scripts/write_sha256.py | release
	@if [ ! -x "$(LD65)" ]; then \
		echo "ld65 not found. Run 'make toolchain' first." >&2; exit 1; \
	fi
	$(LD65) -C cfg/superfx-lorom.cfg -o $@ -m $(BUILD_DIR)/map.txt \
		-Ln $(BUILD_DIR)/symbols.txt $(BUILD_DIR)/main.o
	python3 scripts/finalize_rom.py $@
	python3 scripts/verify_rom.py $@
	python3 scripts/write_sha256.py $@ release/SHA256SUMS

verify: $(ROM)
	python3 scripts/verify_rom.py $(ROM)

clean:
	rm -rf $(BUILD_DIR) $(GEN_DIR) $(ROM)
