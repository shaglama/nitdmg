# What nitdmg found out about Nitpick

nitdmg is also a test of the language it's written in. This is the list of faults and rough spots met on the way, each with a small program in [findings/](findings/) that shows it alone. The compiler is the pinned one: commit `f3143f65`, with LLVM 20.1.8.

No wrong code and no silent failure has turned up: every program below is refused or fails to build.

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

## What fitted well

- The wrapping operators beside the checked ones. `+%` is what the registers do and `+` is what the carry sums need, and the source shows which is which.
- A generic CPU over a `Bus` trait. The test bus, the counting bus of the benchmark and the later real one each get a CPU with their bus compiled in.
- The obligations. `scripts/prove.sh` has Z3 show that no run-time check in the CPU can fire, from the plain source with two `requires` and one `ensures`.
