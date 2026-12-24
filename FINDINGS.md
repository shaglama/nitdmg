# What nitdmg found out about Nitpick

nitdmg is also a test of the language it's written in. This is the list of faults and rough spots met on the way, each with a small program in [findings/](findings/) that shows it alone. The compiler is the pinned one: commit `f3143f65`, with LLVM 20.1.8.

No wrong code and no silent failure has turned up. The programs of 1 to 4 are refused or fail to build, and 5 and 6 are proofs that could be had and aren't.

## 1. A 64 KiB array inside a struct doesn't build

[big_array_field.npk](findings/big_array_field.npk). The natural way to write a machine's memory is a field, `uint8[65536]:ram`. `npkc` accepts it, and then `llc -O0` crashes (a segmentation fault inside LLVM) and `opt -O2` had not finished after four and a half minutes, when we stopped it. At 1,024, 2,048, 4,096 and 8,192 bytes `opt -O2` took 0.09, 0.26, 1.4 and 6.1 seconds, about four times longer for each of the last doublings. The struct literal comes out as one whole-array value (`insertvalue … [65536 x i8] zeroinitializer`), which LLVM takes apart byte by byte.

It's the family of the compiler's own open row DEF-495, which has the `llc` crash. The time in `opt -O2` is the new part.

*Here:* the test buses hold their RAM in a `buffer`, which is on the heap and builds at once. The price is that Z3 can prove an index into the array in range (a `uint16` can't pass 65,535) but not one into the `buffer`, whose length the type doesn't say. That check stays in the program.

## 2. A `pick` over a byte needs `(*)` even when its arms cover all 256 values

[pick_all_bytes.npk](findings/pick_all_bytes.npk), `NITPICK-PICK-003`. For an `int64` the rule makes sense. For a `uint8` the arms can list everything, and a CPU's opcode table does. With `(*)` required, the compiler can't say that an opcode was left out, as it does for a variant of an enum.

*Here:* `(*)` in the opcode table is the eleven opcodes the SM83 doesn't have, which lock the CPU up. One left out by mistake would lock up too, and fail its test.

## 3. A command-line argument can't go in a template

[argument_text.npk](findings/argument_text.npk), `NITPICK-TYPE-036`. `argv` is a `cstring[]`, and a `cstring` has no `ToString`, so `` `&{argv[1]}/file` `` is refused, and the message suggests implementing it, which a program can't do for a built-in type and a prelude trait. What works is `string_from_bytes(argv[1i64].ptr, argv[1i64].len)`, which the compiler's own sources use and the message could name.

## 4. Diagnostics name a file by its path from the root program

Compiling `tests/cpu/sst.npk` from this repository's root reports errors at `sst.npk:18:1`, not `tests/cpu/sst.npk:18:1`, so an editor or a terminal can't jump to the line. Any program that's refused shows it, when it's compiled from another folder.

## 5. After a `pick` over an enum, the prover has forgotten what the arms set

[pick_enum_proof.npk](findings/pick_enum_proof.npk). A `pick` over a `uint8` that sets a number in each arm, followed by a call that requires the number to be small, is proved. The same `pick` over an enum isn't: in the problem written for Z3 the number after the `pick` can be anything, and nothing ties it to the arms. It errs on the safe side, since the check stays in the program and only the proof is lost.

*Here:* the bank numbers of a cartridge are worked out in a `pick` over the kind of controller. Giving those locals a `limit` brings the proof back, because the rule is checked where an arm sets one and known wherever it's read after.

## 6. Comparing an enum in an `&&` hides the rest of the condition from the prover

[enum_and_proof.npk](findings/enum_and_proof.npk). Inside `if (left && n >= 4i64)` Z3 knows that `n` is 4 or more. Inside `if (side == Side.Left && n >= 4i64)`, where the first half compares an enum, it doesn't, and `n - 2i64` can't be shown to be positive, or even not to overflow. Asking the two questions in two `if`s, one inside the other, brings it back. Like 5, it errs on the safe side: the check stays in the program and only the proof is lost.

*Here:* `ppu_strain` puts the comparison in a `bool` first, and the condition reads as well as before.

## What fitted well

- The wrapping operators beside the checked ones. `+%` is what the registers do and `+` is what the carry sums need, and the source shows which is which.
- A generic CPU over a `Bus` trait. The test bus, the counting bus of the benchmark and the later real one each get a CPU with their bus compiled in.
- The obligations. `scripts/prove.sh` has Z3 show that no run-time check in the CPU can fire, from the plain source with two `requires` and one `ensures`.
- The `Bus` trait again. The CPU written against the flat test bus ran on the whole machine, and passed Blargg's `cpu_instrs`, the first time the two were put together.
- `limit` on a field. A cartridge keeps three offsets into its ROM and RAM. The rule on them is checked when a bank is switched and known on each read, so the addition in every ROM read is proved not to overflow.
- `pick` over an enum with no `(*)`. Leaving a cartridge controller out of any of the places that must know it is a compile error.
- Optionals for "the byte that went out, if one did", and for a command line that makes no sense.
- A `limit` on the PPU's dot, line and lists of ten. Z3 then shows that every step from one dot to the next stays in the frame, and that no index into OAM or a line's ten objects can be wrong.
- `is (a) : b : c` and `pick` as values, for a pixel that comes from one of four places. The drawing reads close to the way the Pan Docs tell it.
- `write_file` and wrapping arithmetic were all a PNG writer needed.
