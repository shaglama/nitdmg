# Echo Hollow — an original DMG ROM for nitdmg.
# RGBDS 0.4.1 (the vendored copy nitdmg fetches for its test ROMs)
# and Python 3. RGBDS_DIR names another RGBDS folder if needed.
RGBDS_DIR ?= ../../tests/vendor/rgbds/bin
RGBASM  := $(if $(wildcard $(RGBDS_DIR)/rgbasm),$(RGBDS_DIR)/rgbasm,rgbasm)
RGBLINK := $(if $(wildcard $(RGBDS_DIR)/rgblink),$(RGBDS_DIR)/rgblink,rgblink)
RGBFIX  := $(if $(wildcard $(RGBDS_DIR)/rgbfix),$(RGBDS_DIR)/rgbfix,rgbfix)

ROM = echo-hollow.gb

.PHONY: all clean check
all: $(ROM)

build/assets.inc: tools/art.py
	python3 tools/art.py

build/main.o: src/main.asm build/assets.inc build/defs.inc
	$(RGBASM) -Wall -o $@ src/main.asm

$(ROM): build/main.o
	$(RGBLINK) -p 0 -m build/echo-hollow.map -n build/echo-hollow.sym -o $@ $<
	$(RGBFIX) -f hg -p 0 -t "ECHO HOLLOW" -m 0x1b -r 2 $@

check: $(ROM)
	cd ../.. && scripts/build.sh roms/echo-hollow/tools/frames.npk
	python3 tools/check.py

clean:
	rm -rf build

# Optional. SAMEBOY names a checkout with "make lib" already run.
.PHONY: compare
compare: check
	test -f "$(SAMEBOY)/build/lib/libsameboy.a"
	cd ../.. && scripts/build.sh roms/echo-hollow/tools/frames.npk
	$(CC) -std=gnu11 -O2 -I"$(SAMEBOY)" tools/sameboy.c \
	    "$(SAMEBOY)/build/lib/libsameboy.a" -lm -ldl -o build/sameboy
	python3 tools/compare.py
