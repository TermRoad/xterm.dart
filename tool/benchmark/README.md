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

## Baseline

Apple M3 Pro, Dart 3.14 AOT, 2026-12-11, `termroad` at the start of this benchmark, and
upstream's `master` (v4.0.0 plus five fixes) for comparison. MiB/s, best of 5:

| Workload | termroad | upstream |
|---|---|---|
| plain | 32 | 35 |
| colour | 35 | 36 |
| wide | 41 | 54 |
| scroll-region | 28 | 30 |
| vim | 36 | 38 |
| htop | 35 | 37 |
| tmux | 31 | 36 |

The fork's correctness fixes cost 5–8% in general. `wide` costs more because combining marks are
now kept rather than dropped. Measured separately on `plain`, the parser alone (with a handler that
does nothing) manages 58 MiB/s and the buffer alone 67 MiB/s, so both need work: the parser takes
each character through a queue one code unit at a time, and the buffer looks up the current line
and the character's charset and width for every character.
