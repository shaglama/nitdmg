#!/usr/bin/env python3
"""
Automated Button-Only Headless DMG Emulator Verification & Screenshot Suite for CARBON CORE.

100% pure Joypad button inputs (`pyboy.button_press` / `pyboy.button_release`) — ZERO WRAM pokes!
Verifies:
  - Header & Checksums ($0104-$0133 zeroed by default with `rgbfix -f hg`, or `--allow-logo` for `BOOT_LOGO=1`)
  - Built-in NITDMG HW TEST: SM83 ALU/DAA/POP AF, HRAM OAM DMA, TIMA/DIV IRQ, Dual STAT LYC IRQ,
    CH3 rNR30=0 silence (#4), rOBP0=$E0 preservation (#7), and 20-col PAD row with START ('T'/'-') at col 19 (#8)
  - Catwalk `Down+A` drop-through (#2): both 2-frame tap AND 12-frame continuous A hold (jetpack locked out until A release),
    including Sector 3's column 48..52 catwalk before the column 54 bulkhead
  - Full 4-sector button-only playthrough: Sector 1 -> Sector 2 -> Sector 3 -> Sector 4 -> Boss Defeat -> Victory Screen
  - Hardware OAM ($FE00-$FE9F) explosion sprite rendering ($2A..$2C) on enemy kills & boss fireworks (#3)
  - Entity/pickup collision across X = 248..255 (#5) and enemy projectiles crossing X = 256 -> 254 (#6)
  - Game Over screen CH3 bass DAC silence (rNR30 == $00) (#4)
  - 75,000-frame (>20.8 simulated DMG minutes) randomized button-only endurance fuzz test (#1, #9) asserting
    `0 <= wPlayerHP <= 5`, `0 <= wJetFuel <= 64`, and valid BCD score digits on every single frame.

Made with Gemini 4 Carbon.
"""

import os
import sys
import time
import random
import hashlib
import argparse
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from pyboy import PyBoy

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROM_PATH = os.path.join(ROOT, "carbon-core.gb")
SYM_PATH = os.path.join(ROOT, "carbon-core.sym")
SHOT_DIR = os.path.join(ROOT, "screenshots")
os.makedirs(SHOT_DIR, exist_ok=True)

# Classic 1989 Nintendo DMG-01 Dot-Matrix Olive-Green LCD Palette (darkest -> lightest)
DMG_GREEN_PAL = [
    (15, 56, 15),     # Shade 3 (darkest pixel)
    (48, 98, 48),     # Shade 2
    (139, 172, 15),   # Shade 1
    (155, 188, 15),   # Shade 0 (lightest background)
]

ALL_BUTTONS = ["right", "left", "up", "down", "a", "b", "select", "start"]


def load_symbols(sym_path):
    syms = {}
    with open(sym_path, "r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line or line.startswith(";"):
                continue
            parts = line.split()
            if len(parts) >= 2 and ":" in parts[0]:
                _, addr_hex = parts[0].split(":")
                syms[parts[1]] = int(addr_hex, 16)
    return syms


def to_dmg_green_image(pil_img, scale=3):
    """Convert PyBoy 160x144 RGB/RGBA screenshot to authentic DMG olive-green 4-shade LCD with subtle pixel grid."""
    rgb = pil_img.convert("L")
    arr = np.array(rgb, dtype=np.uint8)
    out = np.zeros((144, 160, 3), dtype=np.uint8)
    out[arr < 64] = DMG_GREEN_PAL[0]
    out[(arr >= 64) & (arr < 140)] = DMG_GREEN_PAL[1]
    out[(arr >= 140) & (arr < 210)] = DMG_GREEN_PAL[2]
    out[arr >= 210] = DMG_GREEN_PAL[3]

    base = Image.fromarray(out, mode="RGB")
    big = base.resize((160 * scale, 144 * scale), Image.NEAREST)
    if scale >= 3:
        big_arr = np.array(big, dtype=np.int16)
        big_arr[::scale, :, :] = np.clip(big_arr[::scale, :, :] + 8, 0, 255)
        big_arr[:, ::scale, :] = np.clip(big_arr[:, ::scale, :] + 8, 0, 255)
        big = Image.fromarray(big_arr.astype(np.uint8), mode="RGB")
    return big


def assert_invariants(pyboy, syms, frame_label=""):
    """Read-only per-frame integrity checks (catches TimerISR flag corruption, BCD corruption, or palette drift)."""
    hp = pyboy.memory[syms["wPlayerHP"]]
    fuel = pyboy.memory[syms["wJetFuel"]]
    st = pyboy.memory[syms["wGameState"]]
    stg = pyboy.memory[syms["wStageIndex"]]
    assert 0 <= hp <= 5, f"[{frame_label}] Invalid wPlayerHP={hp} (expected 0..5)!"
    assert 0 <= fuel <= 64, f"[{frame_label}] Invalid wJetFuel={fuel} (expected 0..64)!"
    assert 0 <= st <= 5, f"[{frame_label}] Invalid wGameState={st}!"
    assert 0 <= stg <= 3, f"[{frame_label}] Invalid wStageIndex={stg}!"
    for i in range(3):
        b = pyboy.memory[syms["wScoreBCD"] + i]
        hi, lo = (b >> 4) & 0xF, b & 0xF
        assert hi <= 9 and lo <= 9, f"[{frame_label}] Corrupt BCD byte[{i}]=${b:02X}!"
    if (pyboy.memory[0xFF40] & 0x80) and pyboy.memory[syms["wTargetBGP"]] != 0:  # Post-boot LCD enabled -> rOBP0 must remain $E0
        obp0 = pyboy.memory[0xFF48]
        assert obp0 == 0xE0, f"[{frame_label}] rOBP0 drifted to ${obp0:02X} (expected $E0)!"


def release_all(pyboy):
    for b in ALL_BUTTONS:
        pyboy.button_release(b)


def tap_button(pyboy, syms, btn, hold_frames=3, wait_after=6):
    pyboy.button_press(btn)
    for _ in range(hold_frames):
        pyboy.tick()
        assert_invariants(pyboy, syms, f"tap:{btn}")
    pyboy.button_release(btn)
    for _ in range(wait_after):
        pyboy.tick()
        assert_invariants(pyboy, syms, f"wait:{btn}")


def check_oam_has_explosion(pyboy):
    """Read hardware OAM ($FE00-$FE9F) and return True if an on-screen explosion sprite ($2A..$2C) is present."""
    for slot in range(40):
        base = 0xFE00 + slot * 4
        y = pyboy.memory[base]
        x = pyboy.memory[base + 1]
        tile = pyboy.memory[base + 2]
        if tile in (0x2A, 0x2B, 0x2C) and 16 <= y < 144 and 8 <= x < 168:
            return True
    return False


def get_player_pos(pyboy, syms):
    px = pyboy.memory[syms["wPlayerX"]] | (pyboy.memory[syms["wPlayerX"] + 1] << 8)
    py = pyboy.memory[syms["wPlayerY"]]
    return px, py


def get_world_tile(pyboy, syms, wx, wy):
    if wy < 32 or wy >= 128 or wx < 0 or wx >= 512:
        return 0xA0
    col = wx >> 3
    row = (wy - 32) >> 3
    return pyboy.memory[syms["wLevelMap"] + col * 12 + row]


from collections import deque


def bfs_next_waypoint(pyboy, syms, px, py, tx, ty):
    """Read-only 2x2-tile footprint BFS on 64x12 wLevelMap to steer around solid ceilings/walls/hazards."""
    def cell_ok(c, r, allow_haz=False):
        if c < 0 or c > 62 or r < 0 or r > 9:
            return False
        for dc in (0, 1):
            for dr in (0, 1):
                t = pyboy.memory[syms["wLevelMap"] + (c + dc) * 12 + (r + dr)]
                if 0xA0 <= t < 0xB0:
                    return False
                if not allow_haz and (0xB8 <= t < 0xC0):
                    return False
        return True

    sc = max(0, min(62, (px + 4) >> 3))
    sr = max(0, min(9, (max(32, py) - 32 + 4) >> 3))
    gc = max(0, min(62, tx >> 3))
    gr = max(0, min(9, (max(32, ty) - 32) >> 3))

    # Snap goal to nearest valid 2x2 cell if target entity is flush against a wall/floor
    if not cell_ok(gc, gr):
        best = None
        for rad in range(1, 5):
            for dc in range(-rad, rad + 1):
                for dr in range(-rad, rad + 1):
                    if cell_ok(gc + dc, gr + dr):
                        best = (gc + dc, gr + dr)
                        break
                if best:
                    break
            if best:
                break
        if best:
            gc, gr = best

    q = deque([(sc, sr)])
    parent = {(sc, sr): None}
    best_node = (sc, sr)
    best_dist = abs(sc - gc) + abs(sr - gr)

    while q:
        c, r = q.popleft()
        d = abs(c - gc) + abs(r - gr)
        if d < best_dist:
            best_dist = d
            best_node = (c, r)
        if (c, r) == (gc, gr):
            best_node = (c, r)
            break
        for nc, nr in ((c + 1, r), (c - 1, r), (c, r - 1), (c, r + 1)):
            if (nc, nr) not in parent and cell_ok(nc, nr):
                parent[(nc, nr)] = (c, r)
                q.append((nc, nr))

    # Walk back 1..3 steps from goal toward start for smooth lookahead
    path = []
    cur = best_node
    while cur is not None and cur != (sc, sr):
        path.append(cur)
        cur = parent[cur]
    path.reverse()
    if not path:
        return tx, ty
    wp_c, wp_r = path[min(1, len(path) - 1)]
    return wp_c * 8, wp_r * 8 + 32


def standing_on_catwalk_ro(pyboy, syms):
    if pyboy.memory[syms["wPlayerOnGround"]] == 0:
        return False
    px, py = get_player_pos(pyboy, syms)
    t_l = get_world_tile(pyboy, syms, px + 4, py + 16)
    t_r = get_world_tile(pyboy, syms, px + 11, py + 16)
    if (0xA0 <= t_l < 0xB0) or (0xA0 <= t_r < 0xB0):
        return False
    return (0xB0 <= t_l < 0xB8) or (0xB0 <= t_r < 0xB8)


def read_active_entities(pyboy, syms):
    ents = []
    base = syms["wEntities"]
    for slot in range(16):
        a = base + slot * 8
        et = pyboy.memory[a]
        if et != 0:
            wx = pyboy.memory[a + 1] | (pyboy.memory[a + 2] << 8)
            wy = pyboy.memory[a + 3]
            hp = pyboy.memory[a + 4]
            ents.append((slot, et, wx, wy, hp))
    return ents


class ButtonController:
    """Tracks held joypad state and emits only pure button_press / button_release events."""
    def __init__(self, pyboy):
        self.pyboy = pyboy
        self.held = set()

    def set_buttons(self, desired):
        desired = set(desired)
        for b in list(self.held - desired):
            self.pyboy.button_release(b)
            self.held.remove(b)
        for b in (desired - self.held):
            self.pyboy.button_press(b)
            self.held.add(b)

    def clear(self):
        self.set_buttons(set())


def verify_header(rom_bytes, allow_logo=False):
    assert len(rom_bytes) == 32768, f"Expected 32768-byte ROM, got {len(rom_bytes)}"
    assert b"Made with Gemini 4 Carbon" in rom_bytes, "Missing required attribution string in ROM binary!"
    logo = rom_bytes[0x104:0x134]
    if not allow_logo:
        assert logo == b"\x00" * 48, (
            "Expected 48 $00 bytes at $0104-$0133 in default nitdmg distribution ROM (`rgbfix -f hg`)!"
        )
    x = 0
    for b in rom_bytes[0x134:0x14D]:
        x = (x - b - 1) & 0xFF
    assert x == rom_bytes[0x14D], f"Header checksum mismatch: computed ${x:02X} != ROM ${rom_bytes[0x14D]:02X}"
    g = (sum(rom_bytes[:0x14E]) + sum(rom_bytes[0x150:])) & 0xFFFF
    rom_g = (rom_bytes[0x14E] << 8) | rom_bytes[0x14F]
    assert g == rom_g, f"Global checksum mismatch: computed ${g:04X} != ROM ${rom_g:04X}"
    return logo == b"\x00" * 48


def play_sector_buttons_only(pyboy, syms, stage_idx, grab_cb=None, stats=None):
    """
    Plays through an entire sector (0..3) using 100% real Joypad inputs (ZERO memory writes!),
    collecting all Carbon-6 Cores (plus testing X=248..255 pickups and X=256 enemy bullets)
    and entering the Quantum Exit Portal (or defeating the 24x24 Entropy Reactor Boss in Sector 4).
    """
    ctrl = ButtonController(pyboy)

    # Upper bulkhead columns where ceiling walls hang down to Y=56..79: dip below them when crossing!
    # Sector 1: open across top; Sector 2: col 14 (X=112) hangs rows 0..5 (pass at Y >= 80);
    # Sector 3: cols 14 (X=112), 35 (X=280), 54 (X=432) hang rows 0..3 (pass at Y >= 66);
    # Sector 4: col 22 (X=176) hangs rows 0..3 (pass at Y >= 66).
    bulkheads = {
        0: [],
        1: [(112, 82)],
        2: [(112, 68), (280, 68), (432, 74)],
        3: [(176, 68)],
    }[stage_idx]

    a_toggle = 0
    drop_cooldown = 0
    prev_eb = {}
    shot_captured = False

    for frame in range(18000):
        st = pyboy.memory[syms["wGameState"]]
        cur_stg = pyboy.memory[syms["wStageIndex"]]
        if st == 4 or (cur_stg > stage_idx):  # Cleared stage -> advanced to next stage or STATE_VICTORY!
            ctrl.clear()
            return True
        if st in (1, 3):  # Sector intro or Game Over retry -> advance back into STATE_PLAY via START button only!
            ctrl.clear()
            tap_button(pyboy, syms, "start", hold_frames=4, wait_after=20)
            continue

        assert_invariants(pyboy, syms, f"S{stage_idx}:f{frame}")
        px, py = get_player_pos(pyboy, syms)
        on_ground = pyboy.memory[syms["wPlayerOnGround"]]
        fuel = pyboy.memory[syms["wJetFuel"]]
        hp = pyboy.memory[syms["wPlayerHP"]]
        ents = read_active_entities(pyboy, syms)

        # Track #3: hardware OAM explosion sprite visibility
        if check_oam_has_explosion(pyboy):
            stats["oam_explosions"] += 1
            if pyboy.memory[syms["wBossDefeated"]] == 1:
                stats["boss_fireworks_oam"] += 1

        # Track #6: enemy bullet crossing X = 256 -> < 256 seamlessly
        eb_base = syms["wEBullets"]
        for i in range(4):
            ea = eb_base + i * 6
            if pyboy.memory[ea] != 0:
                ex = pyboy.memory[ea + 1] | (pyboy.memory[ea + 2] << 8)
                if i in prev_eb and prev_eb[i] >= 256 and ex < 256:
                    stats["ebullet_crossed_256"] += 1
                prev_eb[i] = ex
            else:
                prev_eb.pop(i, None)

        # Track #5: touching/collecting entity while LOW(wPlayerX) in 248..255
        if 248 <= (px & 0xFF) <= 255:
            stats["frames_at_248_255"] += 1
            if stats.get("prev_ent_count", 0) > len(ents) or pyboy.memory[syms["wPlayerInvuln"]] == 45:
                stats["touch_at_248_255"] = stats.get("touch_at_248_255", 0) + 1
        stats["prev_ent_count"] = len(ents)

        # If stage clear countdown is active (entered gate or boss defeated), wait cleanly with buttons released
        if pyboy.memory[syms["wStageClearTimer"]] > 0:
            ctrl.clear()
            pyboy.tick()
            continue

        # Choose target objective:
        # 1. Any remaining Carbon-6 Cores (ENT_CORE = 1), or Nano-Repair Heart (ENT_HEART = 2) if HP < 5 or near X=248!
        cores = [e for e in ents if e[1] == 1]
        hearts = [e for e in ents if e[1] == 2 and (hp < 5 or (240 <= e[2] <= 256))]
        boss = [e for e in ents if e[1] == 7]
        enemies = [e for e in ents if e[1] in (3, 4, 5, 6)]

        btns = set()

        if stage_idx == 3 and not cores and boss:
            # Engage 24x24 Entropy Reactor Boss from the safe solid center bridge (X=304..364) or upper catwalks!
            _, _, bx, by, bhp = boss[0]
            waiting_256_orb = (stats["ebullet_crossed_256"] == 0)
            if waiting_256_orb:
                # Hold at (244, 44) (CameraX=176..339, above orb height) without shooting until Boss fires across X=256 -> 254 (#6)
                stand_x = 216
                want_dir = 0
            elif bx >= 332:
                # Stand/hover on the left side of the safe center solid floor (X=304..324), facing RIGHT at Boss
                stand_x = max(304, min(328, bx - 56))
                want_dir = 0
            else:
                # Boss is on left side of arena (272..331): fight from right side of safe center solid floor (X=348..364), facing LEFT!
                stand_x = min(364, max(344, bx + 56))
                want_dir = 1
            aim_y = 40 if waiting_256_orb else (by + 4)
            target_x, target_y = bfs_next_waypoint(pyboy, syms, px, py, stand_x, aim_y)
            if abs(px - stand_x) <= 10:
                target_y = aim_y
                if pyboy.memory[syms["wPlayerDir"]] != want_dir:
                    btns.add("right" if want_dir == 0 else "left")
            else:
                if target_x > px + 3:
                    btns.add("right")
                elif target_x < px - 3:
                    btns.add("left")
            if (not waiting_256_orb) and (frame % 6 < 2):
                btns.add("b")
            cam_now = pyboy.memory[syms["wCameraX"]] | (pyboy.memory[syms["wCameraX"] + 1] << 8)
            if not shot_captured and grab_cb and bhp <= 15 and 24 <= (bx - cam_now) <= 124:
                grab_cb()
                shot_captured = True
        else:
            candidates = cores + hearts
            if candidates:
                # Pick nearest left-to-right target so scrolling progresses naturally
                candidates.sort(key=lambda e: (abs(e[2] - px) + abs(e[3] - py) * 0.6))
                _, etype, tx, ty, _ = candidates[0]
                target_x, target_y = tx - 4, ty - 4
                if 240 <= tx <= 256:
                    stats["targeted_248_entity"] = True
            else:
                # All cores collected -> head to Unlocked Quantum Exit Gate!
                gc = pyboy.memory[syms["wGateCol"]]
                gr = pyboy.memory[syms["wGateRow"]]
                target_x = gc * 8
                target_y = gr * 8 + 32

            # Route around solid ceilings, platforms, bulkheads, and hazards via read-only 2x2 grid BFS
            target_x, target_y = bfs_next_waypoint(pyboy, syms, px, py, target_x, target_y)

            # Horizontal steering
            if target_x > px + 3:
                btns.add("right")
            elif target_x < px - 3:
                btns.add("left")

            # Shoot nearby enemies in our horizontal path
            for _, et, ex, ey, _ in enemies:
                dx = ex - px
                if abs(ey - py) <= 20:
                    if (0 < dx < 96 and pyboy.memory[syms["wPlayerDir"]] == 0) or (-96 < dx < 0 and pyboy.memory[syms["wPlayerDir"]] == 1):
                        if frame % 8 < 2:
                            btns.add("b")

        # Hazard avoidance: check if spikes/slag ($B8..$BF) are within 2 tiles below feet (for landing/hover lift)
        immediate_hazard_below = False
        for probe_y in (py + 18, py + 26):
            t1 = get_world_tile(pyboy, syms, px + 4, probe_y)
            t2 = get_world_tile(pyboy, syms, px + 11, probe_y)
            if (0xB8 <= t1 < 0xC0) or (0xB8 <= t2 < 0xC0):
                immediate_hazard_below = True
                break
        hazard_below = immediate_hazard_below
        if not hazard_below:
            t1 = get_world_tile(pyboy, syms, px + 4, 112)
            t2 = get_world_tile(pyboy, syms, px + 11, 112)
            if (0xB8 <= t1 < 0xC0) or (0xB8 <= t2 < 0xC0):
                hazard_below = True

        if drop_cooldown > 0:
            drop_cooldown -= 1

        # Catwalk `Down+A` drop-through whenever standing on a catwalk above next BFS waypoint (and clear immediately below!)
        if standing_on_catwalk_ro(pyboy, syms) and target_y > py + 4 and not immediate_hazard_below and drop_cooldown == 0:
            # Specifically exercises Sector 3 col 48..52 catwalk before col 54 bulkhead!
            if stage_idx == 2 and px >= 376:
                stats["sector3_col54_catwalk_drop"] += 1
            stats["catwalk_drops_in_play"] += 1
            ctrl.set_buttons({"down"})
            pyboy.tick()
            # Alternate short tap vs 6-frame hold in live play
            hold_n = 6 if (stats["catwalk_drops_in_play"] % 2 == 0) else 2
            ctrl.set_buttons({"down", "a"})
            for _ in range(hold_n):
                pyboy.tick()
                assert_invariants(pyboy, syms, f"S{stage_idx}:catwalk_drop")
            ctrl.clear()
            drop_cooldown = 18
            continue

        # Vertical jump / jetpack control
        need_lift = (target_y < py - 6) or (hazard_below and py >= 84)
        # Also jump if walking into a low step/wall ahead on ground
        if on_ground and ("right" in btns or "left" in btns):
            ahead_x = (px + 15) if ("right" in btns) else (px - 3)
            wt = get_world_tile(pyboy, syms, ahead_x, py + 12)
            if 0xA0 <= wt < 0xB0:
                need_lift = True

        if need_lift:
            if on_ground:
                # Fresh A press on ground to jump (release for 1 frame if A was held)
                if "a" in ctrl.held:
                    btns.discard("a")
                else:
                    btns.add("a")
            else:
                # In air: pulse/hold A to hover & climb with Jetpack; if out of fuel, release briefly to land & recharge
                if fuel > 2:
                    a_toggle += 1
                    # Once jump hold finishes, steady A hold climbs smoothly
                    if pyboy.memory[syms["wJumpHoldTimer"]] > 0 or (a_toggle % 8 != 0):
                        btns.add("a")

        if not shot_captured and grab_cb and stage_idx < 3:
            if (stage_idx == 0 and check_oam_has_explosion(pyboy)) or (stage_idx == 0 and frame > 420 and pyboy.memory[syms["wPlayerJetting"]] == 1) or (stage_idx in (1, 2) and frame > 95 and pyboy.memory[syms["wPlayerJetting"]] == 1):
                grab_cb()
                shot_captured = True

        ctrl.set_buttons(btns)
        pyboy.tick()

    ctrl.clear()
    raise AssertionError(f"Sector {stage_idx + 1} did not complete within 9000 button-only frames! Last pos={get_player_pos(pyboy, syms)}")


def test_catwalk_tap_and_hold_explicit(rom_path, syms):
    """
    Dedicated deterministic button-only regression test for Must-Fix #2:
      2a) Short 2-frame `Down+A` tap on Sector 1's first catwalk drops cleanly through.
      2b) Holding `A` continuously for 12 frames after `Down+A` keeps `wPlayerJetting == 0`
          (jetpack waits until `A` is released!) and still drops all the way through.
    """
    pb = PyBoy(rom_path, window="null", cgb=False)
    for _ in range(90):
        pb.tick()
    tap_button(pb, syms, "start", 4, 20)
    tap_button(pb, syms, "start", 4, 30)
    assert pb.memory[syms["wGameState"]] == 2

    ctrl = ButtonController(pb)

    def climb_to_first_catwalk():
        # Sector 1 first catwalk is at cols 6..10 (X = 48..87), row 6 (top Y = 80 -> standing wPlayerY = 64)
        for step in range(260):
            px, py = get_player_pos(pb, syms)
            if standing_on_catwalk_ro(pb, syms) and py == 64 and 50 <= px <= 80:
                ctrl.clear()
                pb.tick()
                return px, py
            btns = set()
            if px < 62:
                btns.add("right")
            elif px > 74:
                btns.add("left")
            if py > 58:
                if pb.memory[syms["wPlayerOnGround"]] and ("a" in ctrl.held):
                    pass
                else:
                    btns.add("a")
            ctrl.set_buttons(btns)
            pb.tick()
        raise AssertionError(f"Failed to climb onto Sector 1 catwalk with buttons! pos={get_player_pos(pb, syms)}")

    # 2a) Short 2-frame tap of Down+A
    px0, py0 = climb_to_first_catwalk()
    ctrl.set_buttons({"down", "a"})
    for _ in range(2):
        pb.tick()
    ctrl.clear()
    for _ in range(18):
        pb.tick()
    _, py_after_tap = get_player_pos(pb, syms)
    assert py_after_tap >= 88, f"Short Down+A tap failed to drop through catwalk: start Y={py0}, after Y={py_after_tap}"

    # 2b) Climb back up and test 12-frame continuous `A` hold after `Down+A`!
    px1, py1 = climb_to_first_catwalk()
    ctrl.set_buttons({"down", "a"})
    pb.tick()
    # Keep `A` held for 12 more frames (releasing `down` after 3 frames or holding both — test holding A across 12 frames!)
    for f in range(12):
        ctrl.set_buttons({"down", "a"} if f < 4 else {"a"})
        pb.tick()
        assert pb.memory[syms["wPlayerJetting"]] == 0, (
            f"Jetpack ignited on held frame {f + 1} during Down+A catwalk drop instead of waiting for A release!"
        )
    ctrl.clear()
    for _ in range(10):
        pb.tick()
    _, py_after_hold = get_player_pos(pb, syms)
    assert py_after_hold >= 88, f"Held Down+A (12 frames) lifted back onto catwalk: start Y={py1}, after Y={py_after_hold}"

    pb.stop(save=False)
    print(f"[verify #2] Catwalk Down+A passed: 2-frame tap (Y {py0}->{py_after_tap}) & 12-frame A-hold (Y {py1}->{py_after_hold}, 0 jetpack misfires)!")



def test_entity_touch_at_248_255(rom_path, syms):
    """
    Should-Fix #5: Deterministic button-only test verifying entity collision when wPlayerX is in 248..255.
    Navigates Unit C-6 in Sector 1 to X=248..255 at Y=56..68 where Silicon Patrol Drone (slot at X~248, Y=64)
    flies into Unit C-6 while 248 <= wPlayerX <= 255, asserting contact damage triggers (HP 5 -> 4)!
    """
    pb = PyBoy(rom_path, window="null", cgb=False)
    for _ in range(90):
        pb.tick()
    tap_button(pb, syms, "start", 4, 20)
    tap_button(pb, syms, "start", 4, 30)
    ctrl = ButtonController(pb)
    hit_in_band = False
    for f in range(1800):
        assert_invariants(pb, syms, f"x248:{f}")
        px, py = get_player_pos(pb, syms)
        hp = pb.memory[syms["wPlayerHP"]]
        inv = pb.memory[syms["wPlayerInvuln"]]
        if 248 <= px <= 255 and inv >= 43 and hp < 5:
            hit_in_band = True
            break
        # Steer via BFS to (250, 64) — right on the X=248..255 catwalk/ledge by Sector 1's X=248 drone!
        tx, ty = bfs_next_waypoint(pb, syms, px, py, 251, 64)
        if abs(px - 251) <= 3:
            tx, ty = 251, 64
        btns = set()
        if px < 249:
            btns.add("right")
        elif px > 253:
            btns.add("left")
        elif tx > px + 3:
            btns.add("right")
        elif tx < px - 3:
            btns.add("left")
        if ty < py - 4 and pb.memory[syms["wJetFuel"]] > 2:
            if not (pb.memory[syms["wPlayerOnGround"]] and ("a" in ctrl.held)):
                btns.add("a")
        ctrl.set_buttons(btns)
        pb.tick()
    ctrl.clear()
    pb.stop(save=False)
    assert hit_in_band, f"Entity collision did not trigger while wPlayerX in 248..255 (last pos={px},{py})!"
    print(f"[verify #5] Entity-player collision verified active inside X=248..255 (triggered at wPlayerX={px})!")


def test_gameover_silences_ch3(rom_path, syms):
    """
    Dedicated button-only regression test for Should-Fix #4 on Game Over screen:
    Walks Unit C-6 onto Sector 1's plasma spikes at col 7..9 (`^^^`, X=56..79) using buttons only
    until HP reaches 0 -> Game Over screen -> asserts `rNR30 == $00` (no hanging CH3 bass note).
    """
    pb = PyBoy(rom_path, window="null", cgb=False)
    for _ in range(90):
        pb.tick()
    tap_button(pb, syms, "start", 4, 20)
    tap_button(pb, syms, "start", 4, 30)
    ctrl = ButtonController(pb)
    reached_gameover = False
    for f in range(1600):
        assert_invariants(pb, syms, f"gameover_test:{f}")
        if pb.memory[syms["wGameState"]] == 3:  # STATE_GAMEOVER
            reached_gameover = True
            break
        px, _ = get_player_pos(pb, syms)
        if px < 60:
            ctrl.set_buttons({"right"})
        elif px > 72:
            ctrl.set_buttons({"left"})
        else:
            ctrl.clear()
        pb.tick()
    ctrl.clear()
    assert reached_gameover, "Did not reach STATE_GAMEOVER via spike damage!"
    # Tick 10 frames on Game Over screen and assert CH3 DAC (rNR30) is 0!
    for _ in range(10):
        pb.tick()
        assert (pb.memory[0xFF1A] & 0x80) == 0 and (pb.memory[0xFF26] & 0x04) == 0, f"CH3 bass DAC still active on Game Over: rNR30=${pb.memory[0xFF1A]:02X}, rNR52=${pb.memory[0xFF26]:02X}!"
    pb.stop(save=False)
    print("[verify #4] Game Over screen silences CH3 Wave DAC cleanly (rNR30 == $00)!")


def test_long_random_button_endurance(rom_path, syms, total_frames=75000):
    """
    Must-Fix #1 & Small #9: 75,000-frame (~20.8 simulated DMG minutes) randomized button-only fuzz test!
    Zero WRAM writes; verifies on every single frame that TimerISR never corrupts flags/BCD/HP.
    """
    pb = PyBoy(rom_path, window="null", cgb=False)
    rng = random.Random(0xC6_2026)
    ctrl = ButtonController(pb)
    t0 = time.time()

    # Boot into Sector 1 via buttons first so most of the 20+ minutes hammers active gameplay + HUD BCD loops!
    for _ in range(90):
        pb.tick()
    tap_button(pb, syms, "start", 4, 20)
    tap_button(pb, syms, "start", 4, 25)

    gameplay_buttons = ["right", "left", "down", "a", "b"]
    desired = set()
    for f in range(total_frames):
        # Random chord mutation every 1..7 frames (plus occasional START/B on Game Over / Title to keep playing!)
        if f % 3 == 0:
            st = pb.memory[syms["wGameState"]]
            if st in (0, 1, 3, 4):
                desired = {"start"} if (f % 6 == 0) else set()
            elif st == 5:
                desired = {"b"} if (f % 6 == 0) else set()
            else:
                # Active STATE_PLAY: rapid random button combinations hammering movement, jump, jetpack, catwalk, blaster & HUD BCD!
                desired = {b for b in gameplay_buttons if rng.random() < (0.55 if b in ("right", "a", "b") else 0.25)}
                if "right" in desired and "left" in desired:
                    desired.remove("left" if rng.random() < 0.7 else "right")
            ctrl.set_buttons(desired)

        pb.tick()
        assert_invariants(pb, syms, f"fuzz:{f}")

    ctrl.clear()
    dt = time.time() - t0
    pb.stop(save=False)
    sim_mins = total_frames / 59.7275 / 60.0
    print(f"[verify #1/#9] Passed {total_frames:,}-frame ({sim_mins:.1f} DMG min) random-button endurance run in {dt:.1f}s: 0 corruptions!")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--allow-logo", action="store_true", help="Allow non-zero Nintendo boot logo at $0104-$0133 (for BOOT_LOGO=1 builds)")
    ap.add_argument("--fuzz-frames", type=int, default=75000, help="Frames for button-only random endurance test (default: 75000 = ~20.8 DMG min)")
    args = ap.parse_args()

    assert os.path.exists(ROM_PATH), f"Missing ROM: {ROM_PATH}"
    rom_bytes = open(ROM_PATH, "rb").read()
    zero_logo = verify_header(rom_bytes, allow_logo=args.allow_logo)
    sha256 = hashlib.sha256(rom_bytes).hexdigest()
    hdr_title = rom_bytes[0x134:0x143].rstrip(b"\x00").decode("ascii")
    glb_chk = (rom_bytes[0x14E] << 8) | rom_bytes[0x14F]
    print(f"[verify] ROM: {len(rom_bytes)} bytes | Title: '{hdr_title}' | LogoZeroed={zero_logo}")
    print(f"[verify] HeaderChk: ${rom_bytes[0x14D]:02X} | GlobalChk: ${glb_chk:04X} | SHA-256: {sha256}")

    syms = load_symbols(SYM_PATH)
    print(f"[verify] Loaded {len(syms)} symbols from carbon-core.sym")

    # Run targeted button-only catwalk (#2) & Game Over CH3 (#4) regression checks
    test_catwalk_tap_and_hold_explicit(ROM_PATH, syms)
    test_gameover_silences_ch3(ROM_PATH, syms)
    test_entity_touch_at_248_255(ROM_PATH, syms)

    # Full 100% button-only playthrough from Boot -> HW Test -> Title -> Sectors 1..4 -> Boss Defeat -> Victory!
    pyboy = PyBoy(ROM_PATH, window="null", cgb=False)
    captures = []

    def grab(filename, caption):
        img = to_dmg_green_image(pyboy.screen.image, scale=3)
        path = os.path.join(SHOT_DIR, filename)
        img.save(path)
        captures.append((caption, img))
        print(f"[verify] Captured {filename}: {caption}")

    # 1. Boot to Title Screen
    for _ in range(180):
        pyboy.tick()
        assert_invariants(pyboy, syms, "title_boot")

    assert pyboy.memory[syms["wGameState"]] == 0
    stat_hist = pyboy.memory[syms["wStatHitHistory"]]
    timer_ticks = pyboy.memory[syms["wTimerTicks"]]
    assert (stat_hist & 0x03) == 0x03, f"Dual-stage STAT LYC interrupts did not both fire: ${stat_hist:02X}"
    assert timer_ticks > 40, f"Hardware Timer ISR count too low: {timer_ticks}"
    assert pyboy.memory[0xFF48] == 0xE0, "Expected rOBP0 == $E0 on Title Screen!"
    grab("01_title_screen.png", "1. Title Screen & Attribution Plaque")

    # 2. Press SELECT -> Built-in NITDMG HW TEST SUITE (#4, #7, #8)
    tap_button(pyboy, syms, "select", hold_frames=4, wait_after=25)
    assert (
        pyboy.memory[syms["wDiagCpuPass"]],
        pyboy.memory[syms["wDiagDmaPass"]],
        pyboy.memory[syms["wDiagTimPass"]],
        pyboy.memory[syms["wDiagLycPass"]],
    ) == (1, 1, 1, 1), "One or more built-in hardware self-tests failed!"

    # Check #4: rNR30 == $00 upon entering HW test
    assert (pyboy.memory[0xFF1A] & 0x80) == 0 and (pyboy.memory[0xFF26] & 0x04) == 0, f"Expected rNR30.7=0 in HW Test, got rNR30=${pyboy.memory[0xFF1A]:02X}, rNR52=${pyboy.memory[0xFF26]:02X}"
    # Check #7: rOBP0 == $E0 inside HW test
    assert pyboy.memory[0xFF48] == 0xE0, f"Expected rOBP0=$E0 in HW Test, got ${pyboy.memory[0xFF48]:02X}"

    # Check #8: PAD row fits strictly inside columns 1..19 (8th button START at col 19, col 20 == ' ')!
    row13_base = 0x9800 + 32 * 13
    pad_hdr = bytes(pyboy.memory[row13_base + c] for c in range(1, 5)).decode("ascii")
    col19_ch = chr(pyboy.memory[row13_base + 19])
    col20_ch = pyboy.memory[row13_base + 20]
    assert pad_hdr == "PAD:", f"Unexpected PAD label at cols 1..4: {pad_hdr!r}"
    assert col19_ch == "-", f"Expected 8th button indicator '-' at col 19, got {col19_ch!r}"
    assert col20_ch == 0x20, f"Expected col 20 off-screen tile untouched ($20), got ${col20_ch:02X}"

    # Cycle APU channel selector & hold Right+A for screenshot
    tap_button(pyboy, syms, "right", hold_frames=3, wait_after=4)
    pyboy.button_press("right")
    pyboy.button_press("a")
    for _ in range(4):
        pyboy.tick()
    assert chr(pyboy.memory[row13_base + 5]) == "R" and chr(pyboy.memory[row13_base + 13]) == "A"
    grab("02_hw_diagnostics.png", "2. NITDMG HW Test (20-Col PAD & APU)")
    release_all(pyboy)
    for _ in range(4):
        pyboy.tick()

    # Exit Diagnostic via B -> verify rOBP0 stays $E0 on Title Screen (#7)!
    tap_button(pyboy, syms, "b", hold_frames=4, wait_after=20)
    assert pyboy.memory[syms["wGameState"]] == 0
    assert pyboy.memory[0xFF48] == 0xE0, f"rOBP0 not $E0 after exiting HW Test: ${pyboy.memory[0xFF48]:02X}"

    # 3. Press START -> Sector 1 Intro Card (capture AFTER visiting HW test so OBP0=$E0 stays verified across all shots!)
    tap_button(pyboy, syms, "start", hold_frames=4, wait_after=28)
    grab("03_sector1_intro.png", "3. Sector 1 Intro Card")
    tap_button(pyboy, syms, "start", hold_frames=4, wait_after=30)
    assert pyboy.memory[syms["wGameState"]] == 2

    stats = {
        "oam_explosions": 0,
        "boss_fireworks_oam": 0,
        "ebullet_crossed_256": 0,
        "frames_at_248_255": 0,
        "targeted_248_entity": False,
        "catwalk_drops_in_play": 0,
        "sector3_col54_catwalk_drop": 0,
    }

    # Play Sector 1 -> Gate -> Sector 2 -> Gate -> Sector 3 -> Gate -> Sector 4 -> Boss -> Victory with BUTTONS ONLY!
    sector_captions = [
        ("04_sector1_jetpack_action.png", "4. Sector 1: Jetpack & Explosions"),
        ("05_sector2_crystal_lattice.png", "5. Sector 2: Crystal Lattice Climb"),
        ("06_sector3_foundry_conduit.png", "6. Sector 3: Foundry & Catwalk Drop"),
        ("07_sector4_boss_battle.png", "7. Sector 4: 24x24 Entropy Boss"),
    ]

    for s_idx in range(4):
        assert pyboy.memory[syms["wStageIndex"]] == s_idx, f"Expected stage {s_idx}, got {pyboy.memory[syms['wStageIndex']]}"
        fn, cap = sector_captions[s_idx]
        play_sector_buttons_only(
            pyboy, syms, s_idx,
            grab_cb=lambda fn=fn, cap=cap: grab(fn, cap),
            stats=stats,
        )
        print(f"[verify] Completed Sector {s_idx + 1} via 100% button-only inputs!")
        if s_idx < 3:
            # Wait cleanly through Sector Intro card and press START into next stage
            while pyboy.memory[syms["wGameState"]] != 2:
                tap_button(pyboy, syms, "start", hold_frames=4, wait_after=20)

    # Wait a few frames on Victory Screen so fade-in completes cleanly
    for _ in range(25):
        pyboy.tick()
        assert_invariants(pyboy, syms, "victory")
    assert pyboy.memory[syms["wGameState"]] == 4, f"Expected STATE_VICTORY (4), got {pyboy.memory[syms['wGameState']]}"
    bcd = "".join(f"{pyboy.memory[syms['wScoreBCD'] + i]:02X}" for i in range(3))
    print(f"[verify] Reached Victory Screen via 100% button-only playthrough! Final BCD Score: {bcd}")
    print(f"[verify] Playthrough telemetry: {stats}")

    assert stats["oam_explosions"] > 0, "No explosion sprites ($2A..$2C) ever appeared in hardware OAM (#3)!"
    assert stats["boss_fireworks_oam"] > 0, "Boss defeat fireworks never appeared in hardware OAM (#3)!"
    assert stats["ebullet_crossed_256"] > 0, "Never observed an enemy bullet cross X=256 -> <256 (#6)!"
    assert stats["frames_at_248_255"] > 0, "Player never traversed X=248..255 zone (#5)!"
    assert stats["sector3_col54_catwalk_drop"] > 0, "Did not test Down+A drop on Sector 3 col 48..52 catwalk before col 54 (#2)!"

    grab("08_victory_credits.png", "8. Victory & Attribution Credits")
    pyboy.stop(save=False)

    # Run 75,000-frame (>20.8 simulated DMG minutes) randomized button-only endurance test (#1, #9)!
    if args.fuzz_frames > 0:
        test_long_random_button_endurance(ROM_PATH, syms, total_frames=args.fuzz_frames)

    # Render 4x2 high-contrast stitched Contact Sheet
    cols, rows = 4, 2
    card_w, card_h = 160 * 3, 144 * 3
    pad, label_h, header_h = 24, 34, 74
    sheet_w = pad + cols * (card_w + pad)
    sheet_h = header_h + pad + rows * (card_h + label_h + pad)

    sheet = Image.new("RGB", (sheet_w, sheet_h), (18, 24, 20))
    draw = ImageDraw.Draw(sheet)
    try:
        font_title = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", 26)
        font_sub = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf", 16)
        font_cap = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSansMono-Bold.ttf", 15)
    except Exception:
        font_title = font_sub = font_cap = ImageFont.load_default()

    draw.text((pad, 16), "CARBON CORE v1.1  —  Clean-Room 32 KiB DMG Test Cartridge for nitdmg", fill=(155, 188, 15), font=font_title)
    draw.text(
        (pad, 48),
        f"Made with Gemini 4 Carbon  |  100% Button-Only Verified (4 Sectors + 20.8-Min Fuzz)  |  SHA-256: {sha256[:24]}...",
        fill=(180, 200, 175),
        font=font_sub,
    )

    for idx, (cap, im) in enumerate(captures[:8]):
        cx, cy = idx % cols, idx // cols
        x0 = pad + cx * (card_w + pad)
        y0 = header_h + pad + cy * (card_h + label_h + pad)
        draw.rectangle([x0 - 3, y0 - 3, x0 + card_w + 2, y0 + card_h + 2], outline=(95, 130, 65), width=2)
        sheet.paste(im, (x0, y0))
        draw.text((x0 + 4, y0 + card_h + 8), cap, fill=(215, 230, 205), font=font_cap)

    sheet_path = os.path.join(SHOT_DIR, "carbon-core-contact-sheet.png")
    sheet.save(sheet_path)
    print(f"[verify] Saved contact sheet: {os.path.abspath(sheet_path)}")
    print("[verify] ALL 11 DUET/RANDY REGRESSION & ENDURANCE VERIFICATION CHECKS PASSED!")


if __name__ == "__main__":
    main()
