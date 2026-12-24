# Makefile for CARBON CORE — Clean-room DMG Game Boy ROM for nitdmg
# Made with Gemini 4 Carbon

RGBDS_DIR ?= $(HOME)/.local/rgbds
RGBASM  := $(if $(wildcard $(RGBDS_DIR)/rgbasm),$(RGBDS_DIR)/rgbasm,rgbasm)
RGBLINK := $(if $(wildcard $(RGBDS_DIR)/rgblink),$(RGBDS_DIR)/rgblink,rgblink)
RGBFIX  := $(if $(wildcard $(RGBDS_DIR)/rgbfix),$(RGBDS_DIR)/rgbfix,rgbfix)
PYTHON  := python3

# Toggle Nintendo header boot logo ($0104-$0133):
#   BOOT_LOGO=0 (default): `rgbfix -f hg` fixes ONLY the header ($014D) and
#       global ($014E-$014F) checksums, keeping $0104-$0133 as 48 zero bytes
#       for open-source bundling with nitdmg (runs on nitdmg, SameBoy, PyBoy).
#   BOOT_LOGO=1 (`make BOOT_LOGO=1` or `make hardware`): `rgbfix -v` (`-f lhg`)
#       populates $0104-$0133 so the ROM also boots on physical Game Boy hardware.
BOOT_LOGO ?= 0
ifeq ($(BOOT_LOGO),1)
RGBFIX_FLAGS := -v -p 0xFF -t "CARBON CORE"
else
RGBFIX_FLAGS := -f hg -p 0xFF -t "CARBON CORE"
endif

ROM        := carbon-core.gb
OBJ        := build/main.o
SYM        := carbon-core.sym
MAP        := carbon-core.map
LOGO_STAMP := build/.boot_logo_$(BOOT_LOGO)

.PHONY: all dist hardware clean assets

all: $(ROM)

dist:
	$(MAKE) all BOOT_LOGO=0

hardware:
	$(MAKE) all BOOT_LOGO=1

assets: src/assets.inc

src/assets.inc: tools/gen_assets.py
	$(PYTHON) tools/gen_assets.py

$(OBJ): src/main.asm src/hardware.inc src/audio.asm src/diag.asm src/assets.inc
	@mkdir -p build
	$(RGBASM) -Wall -Wextra -o $(OBJ) src/main.asm

$(LOGO_STAMP):
	@mkdir -p build
	@rm -f build/.boot_logo_*
	@touch $(LOGO_STAMP)

$(ROM): $(OBJ) $(LOGO_STAMP)
	$(RGBLINK) -d -t -n $(SYM) -m $(MAP) -p 0xFF -o $(ROM) $(OBJ)
	$(RGBFIX) $(RGBFIX_FLAGS) $(ROM)

clean:
	rm -rf build $(ROM) $(SYM) $(MAP)
