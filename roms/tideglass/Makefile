# RGBDS 1.0.4 and Python 3. No graphics or sound libraries needed.
ROM = tideglass.gb
ASSETS = tools/build.py tools/art.py tools/levels.py src/levels.txt

.PHONY: all clean check
all: $(ROM)

build/assets.inc: $(ASSETS)
	python3 tools/build.py

build/main.o: src/main.asm src/light.asm src/draw.asm build/assets.inc
	rgbasm -Wall -Werror -o $@ src/main.asm

$(ROM): build/main.o
	rgblink -p 0 -m build/tideglass.map -n build/tideglass.sym -o $@ $<
	rgbfix -f hg -p 0 -t TIDEGLASS -m 0x1b -r 2 $@

check: $(ROM)
	python3 tools/check.py

clean:
	rm -rf build

# Optional. SAMEBOY names a checkout with "make lib" already run.
.PHONY: compare
compare: check
	test -f "$(SAMEBOY)/build/lib/libsameboy.a"
	cd ../.. && scripts/build.sh roms/tideglass/tools/frames.npk
	$(CC) -std=gnu11 -O2 -I"$(SAMEBOY)" tools/sameboy.c \
	    "$(SAMEBOY)/build/lib/libsameboy.a" -lm -ldl -o build/sameboy
	python3 tools/compare.py
