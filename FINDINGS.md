# What nitdmg found out about Nitpick

nitdmg is also a test of the language it's written in. This is the list of faults and rough spots met on the way, each with a small program in [findings/](findings/) that shows it alone. The compiler is the pinned one: commit `2ab8d2c4`, with LLVM 20.1.8.

No wrong code and no silent failure has turned up. The programs of 1 to 4 and 8 are refused or fail to build, and 5 to 7 and 9 are proofs that could be had and aren't.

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

## 7. The prover doesn't know the length of a buffer that was just made

[new_buffer_proof.npk](findings/new_buffer_proof.npk). After `buffer:b = buffer_new(n);` a loop over `0i64...n` that writes `b[i]` isn't proved: in the problem for Z3 the buffer's length can be anything. The same loop over `0i64...b.len` is. Again it's the safe side, and only the proof is lost.

*Here:* the file for a save is filled up to its own `len`, with the clock's part worked out in an array beforehand.

## 8. `r.is_error && r.err == X` is refused

[error_in_and.npk](findings/error_in_and.npk), `NITPICK-TAINT-001`. A `Result`'s error may be read where the program has made sure that there is one, and an `if` inside an `if` counts for that. An `&&` doesn't, though it reads its right side only when the left is true. "Is it this error?" is asked at almost every system call, and takes two `if`s each time. The message says what's wrong, but not that nesting is the way out.

## 9. The prover forgets that an arm of a `pick` left

[leaving_arm_proof.npk](findings/leaving_arm_proof.npk). Three arms: two give `n` a value, and `(*)` goes back to the caller with `pass`. After the `pick`, `t[n]` isn't proved. In the problem for Z3, `n` is the first arm's value if the selector was the first arm's, and else the second's. That the selector was one of the two isn't said, and the second's value is only given for its own selector, so `n` can be anything. Asserting "one of the arms that go on was taken" after the `pick` would do it. The run-time check stays in, so it's the safe side.

*Here:* in `keyboard_learn` the last arm makes a note and an `if` after the `pick` leaves.

## What a program has to go to the kernel for

This isn't a fault, only a list, for whoever plans the library. A program with a window and a save needed `sys` for a local socket, for waiting on two descriptors until a time (outside an `async` function), for `fsync`, for a plain `rename`, for `flock`, for the time of day, and for hearing of Ctrl-C and SIGTERM. Of these only `rename` has a word in `lib/`. `write_file` puts a file in place but can't promise that it's on the disk, which a save needs. The sound needed no more than these. The gamepad added a tenth call, `ioctl`, to ask which axes and buttons a controller has. All ten calls are in [run/linux.npk](run/linux.npk), and Nitpick checks nothing in them but that their result is looked at.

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
- `sys` takes the address of an array or a string as it is, and gives a `Result`. Nine system calls took no `wild` and no cast of a pointer.
- `OwnedFd` closes itself. A connection that fails halfway, or a save that can't be written, leaves no descriptor open, and nothing in the code says so.
- An error is a name, and `why` it happened is a `pick`. The kernel's own numbers come through as `NotFound`, `Exists` and `WouldBlock`.
- A loop must say why it ends, or that it doesn't. Of the player's loops the ones that wait are marked `unbounded`, and reading down that list was a good check of what could hang.
- The four sound channels are structs of small numbers, and `limit` on the length, the period and the place in the wave was enough for Z3 to show that no check in them can fire.
- `buffer`, `read` and `write` were all that another program's protocol took, with every number that comes from it read through a checked index. A server that answers with noise was tried, and nothing in the player minds.
- Whole numbers throughout. The sound is worked out without a float, and the same run writes the same file at `-O0` and `-O2`.
