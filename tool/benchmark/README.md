# Benchmark

`benchmark.dart` measures how fast the terminal takes in output: `Terminal.write`, which parses
escape sequences and updates the buffer. Rendering isn't included. Each workload is fed in
32 KiB chunks, as SSH delivers it, to an 80×24 terminal with 10,000 lines of scrollback; it
reports the best of 5 runs in MiB/s of UTF-8 input.

Run it compiled: under `flutter test` or `dart run`, it's several times slower.

```sh
mkdir -p build && dart compile exe tool/benchmark/benchmark.dart -o build/benchmark
build/benchmark            # every workload
build/benchmark vim plain  # some
```

| Workload | What |
|---|---|
| `plain` | ASCII log lines, like `cat` of a log (32 MiB) |
| `colour` | A colour change every few characters: 16-colour, 256-colour and RGB (16 MiB) |
| `wide` | Wide characters, combining marks and emoji (8 MiB of UTF-16, 15 MiB of UTF-8) |
| `scroll-region` | Every line feed scrolls a 20-line region, as in tmux and vim (16 MiB) |
| `vim`, `htop`, `tmux` | The recordings in `test/conformance/recordings`, replayed to 16 MiB |

## Results

Apple M3 Pro, Dart 3.14 AOT, MiB/s, best of 5. Upstream is TerminalStudio's `master` (v4.0.0
plus five fixes), before this fork's changes.

| Workload | upstream | fork, before speed work | fork, now |
|---|---|---|---|
| plain | 35 | 32 | 92 |
| colour | 36 | 35 | 62 |
| wide | 54 | 41 | 52 |
| scroll-region | 30 | 28 | 64 |
| vim | 38 | 36 | 68 |
| htop | 37 | 35 | 60 |
| tmux | 36 | 31 | 52 |

For comparison, dartssh2 delivers about 52 MiB/s over a local connection
(TermRoad/client, `docs/ssh-proof.md`), so the terminal now keeps up with it.

What made the difference:

- **Decoding:** each chunk was turned into code points with `String.runes.toList()`, which
  alone managed only about 90 MiB/s. A plain loop over the code units does over 1 GiB/s.
- **Runs of text:** the parser hands printable text to the terminal in runs (`writeChars`)
  instead of one character at a time, and the buffer writes runs of printable ASCII (in the
  ASCII charset, outside insert mode) without a line, charset or width lookup per character.
- **Erasing:** a range is erased in one pass over the cells.

What's left: a line feed that scrolls costs about 240 ns, mostly allocating the new line (or,
in a scrolling region, moving every line in it), and parsing an escape sequence 50–90 ns.
