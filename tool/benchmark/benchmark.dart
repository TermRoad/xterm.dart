// Measures how fast the terminal takes in output: Terminal.write, which parses escape sequences
// and updates the buffer. Rendering isn't included. Run compiled, not under `flutter test`
// (debug JIT is several times slower):
//
//   mkdir -p build && dart compile exe tool/benchmark/benchmark.dart -o build/benchmark
//   build/benchmark            # every workload
//   build/benchmark vim plain  # some
//
// Each workload is generated deterministically (or replays a recording from test/conformance),
// fed in 32 KiB chunks as SSH delivers it, to an 80x24 terminal with 10,000 lines of
// scrollback. It reports the best of several runs in MiB/s of UTF-8 input.
import 'dart:convert';
import 'dart:io';

import 'package:xterm/core.dart';

const _mib = 1024 * 1024;
const _chunk = 32 * 1024;
const _runs = 5;

void main(List<String> args) {
  final workloads = <String, String Function()>{
    'plain': _plain,
    'colour': _colour,
    'wide': _wide,
    'scroll-region': _scrollRegion,
    'vim': () => _replay('vim'),
    'htop': () => _replay('htop'),
    'tmux': () => _replay('tmux'),
  };
  final names = args.isEmpty ? workloads.keys.toList() : args;
  for (final name in names) {
    final make = workloads[name];
    if (make == null) {
      stderr.writeln('unknown workload $name (${workloads.keys.join(', ')})');
      exitCode = 1;
      return;
    }
    final input = make();
    final chunks = [
      for (var i = 0; i < input.length; i += _chunk)
        input.substring(
            i, i + _chunk < input.length ? i + _chunk : input.length),
    ];
    final bytes = utf8.encode(input).length;
    var best = double.infinity;
    for (var run = 0; run < _runs; run++) {
      final terminal = Terminal(maxLines: 10000)..resize(80, 24);
      final stopwatch = Stopwatch()..start();
      for (final chunk in chunks) {
        terminal.write(chunk);
      }
      stopwatch.stop();
      final seconds = stopwatch.elapsedMicroseconds / 1e6;
      if (seconds < best) best = seconds;
    }
    final mibs = bytes / _mib / best;
    print(
        '${name.padRight(14)} ${(bytes / _mib).toStringAsFixed(1).padLeft(5)} MiB'
        '  ${mibs.toStringAsFixed(1).padLeft(6)} MiB/s');
  }
}

/// Plain ASCII lines, like `cat` of a log: 32 MiB.
String _plain() {
  final b = StringBuffer();
  for (var i = 0; b.length < 32 * _mib; i++) {
    b.write(
        '2026-12-11T12:00:${(i % 60).toString().padLeft(2, '0')} INFO request $i '
        'served /api/v1/items?page=${i % 97} in ${i % 233} ms\r\n');
  }
  return b.toString();
}

/// Output with a colour change every few characters, like `ls --color` or compiler output:
/// 16 MiB.
String _colour() {
  final b = StringBuffer();
  for (var i = 0; b.length < 16 * _mib; i++) {
    b.write('\x1b[1;3${i % 8}m${i.toRadixString(16)}\x1b[0m '
        '\x1b[38;5;${i % 256}mfile_$i.dart\x1b[0m '
        '\x1b[38;2;${i % 256};${(i * 7) % 256};${(i * 13) % 256}m${'#' * (i % 9)}\x1b[m\r\n');
  }
  return b.toString();
}

/// Wide characters, combining marks and emoji: 8 MiB.
String _wide() {
  final b = StringBuffer();
  for (var i = 0; b.length < 8 * _mib; i++) {
    b.write('$i 你好世界 こんにちは é café \u{1F600}\u{1F680} 한국어 テスト\r\n');
  }
  return b.toString();
}

/// Scrolling inside a region, as tmux and vim do: a 20-line region, lines written at its
/// bottom so every line feed scrolls it. 16 MiB.
String _scrollRegion() {
  final b = StringBuffer('\x1b[2;21r\x1b[21;1H');
  for (var i = 0; b.length < 16 * _mib; i++) {
    b.write('\nscrolling line $i in a region ${'.' * (i % 40)}');
  }
  return b.toString();
}

/// A recording from test/conformance/recordings, replayed until there's 16 MiB.
String _replay(String name) {
  final data = utf8.decode(
    File('test/conformance/recordings/$name.bin').readAsBytesSync(),
    allowMalformed: true,
  );
  final b = StringBuffer();
  while (b.length < 16 * _mib) {
    b.write(data);
  }
  return b.toString();
}
