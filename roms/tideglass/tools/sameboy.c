/* Comparison only. Read one key mask per VBlank, write one byte per LCD pixel.
 * Begin with the first title frame. The two machines start the LCD differently. */
#include <stdint.h>
#include <stdio.h>
#include "Core/gb.h"

static uint32_t screen[160 * 144];
static unsigned frames, blanks;
static int done;

static uint32_t gray(GB_gameboy_t *gb, uint8_t r, uint8_t g, uint8_t b)
{
    return 3 - r / 85;
}

static void frame(GB_gameboy_t *gb, GB_vblank_type_t type)
{
    if (type != GB_VBLANK_TYPE_NORMAL_FRAME) return;
    if (++blanks > 30 && frames == 0) {
        done = 2;
        return;
    }
    /* The first VBlank precedes RAM initialisation. Only the title uses
     * the signed tile set and the high background map together at boot. */
    if (blanks == 1) return;
    if (frames == 0 && (GB_read_memory(gb, 0xc522) != 0x8b ||
                        GB_read_memory(gb, 0xc51f) != 1)) return;
    int keys = getchar();
    if (keys == EOF) {
        done = 1;
        return;
    }
    uint8_t pixels[160 * 144];
    for (unsigned i = 0; i < sizeof pixels; i++) pixels[i] = screen[i];
    if (fwrite(pixels, 1, sizeof pixels, stdout) != sizeof pixels) done = 2;
    GB_set_key_mask(gb, keys);
    frames++;
}

int main(void)
{
    /* Our own startup stub. Turn on the LCD, then unmap the stub at $fe. */
    static const uint8_t start[256] = {
        0x3e, 0x91, 0xe0, 0x40, 0x3e, 1, 0xc3, 0xfe, 0,
        [0xfe] = 0xe0, 0x50
    };
    GB_gameboy_t *gb = GB_init(GB_alloc(), GB_MODEL_DMG_B);
    if (GB_load_rom(gb, "tideglass.gb")) return 1;
    GB_load_boot_rom_from_buffer(gb, start, sizeof start);
    GB_set_async_input_callback(gb, NULL);
    GB_set_turbo_mode(gb, true, true);
    GB_set_rgb_encode_callback(gb, gray);
    GB_set_palette(gb, &GB_PALETTE_GREY);
    GB_set_pixels_output(gb, screen);
    GB_set_vblank_callback(gb, frame);
    while (!done) GB_run(gb);
    GB_free(gb);
    GB_dealloc(gb);
    return done != 1;
}
