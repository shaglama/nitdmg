/* For compare.py only. Runs Evensong on SameBoy: reads the buttons held from each
 * VBlank on, a byte a frame, and writes that frame, a byte a pixel. It begins with
 * the first frame of the title that's three frames old, since the two emulators
 * take a different time to start. */
#include <stdint.h>
#include <stdio.h>
#include "Core/gb.h"

enum { MODE = 0xc100, AGE = 0xc101, TITLE = 1 };   /* as in src/main.asm */

static uint32_t screen[160 * 144];
static unsigned blanks;
static int begun, done;

static uint32_t shade(GB_gameboy_t *gb, uint8_t r, uint8_t g, uint8_t b)
{
    return 3 - r / 85;
}

static void frame(GB_gameboy_t *gb, GB_vblank_type_t type)
{
    if (type != GB_VBLANK_TYPE_NORMAL_FRAME) return;
    if (!begun) {
        if (++blanks > 200) done = 2;
        if (GB_read_memory(gb, MODE) != TITLE || GB_read_memory(gb, AGE) != 3 ||
            GB_read_memory(gb, AGE + 1) != 0) return;
        begun = 1;
    }
    int keys = getchar();
    if (keys == EOF) {
        done = 1;
        return;
    }
    uint8_t pixels[160 * 144];
    for (unsigned i = 0; i < sizeof pixels; i++) pixels[i] = screen[i];
    if (fwrite(pixels, 1, sizeof pixels, stdout) != sizeof pixels) done = 2;
    GB_set_key_mask(gb, keys);
}

int main(void)
{
    /* In place of a boot ROM: the LCD on, then this out of the way, from $fe. */
    static const uint8_t start[256] = {
        0x3e, 0x91, 0xe0, 0x40, 0x3e, 1, 0xc3, 0xfe, 0,
        [0xfe] = 0xe0, 0x50
    };
    GB_gameboy_t *gb = GB_init(GB_alloc(), GB_MODEL_DMG_B);
    if (GB_load_rom(gb, "evensong.gb")) return 1;
    GB_load_boot_rom_from_buffer(gb, start, sizeof start);
    GB_set_async_input_callback(gb, NULL);
    GB_set_turbo_mode(gb, true, true);
    /* The game reads the buttons right after the VBlank, while a bouncing one may
     * still be undecided. That would only make a press count a frame later. */
    GB_set_emulate_joypad_bouncing(gb, false);
    GB_set_rgb_encode_callback(gb, shade);
    GB_set_palette(gb, &GB_PALETTE_GREY);
    GB_set_pixels_output(gb, screen);
    GB_set_vblank_callback(gb, frame);
    while (!done) GB_run(gb);
    GB_free(gb);
    GB_dealloc(gb);
    return done != 1;
}
