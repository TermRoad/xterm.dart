import 'package:test/test.dart';
import 'package:xterm/xterm.dart';

import '../../conformance/conformance_test.dart' show screenOf;

/// DECALN (`ESC # 8`) as xterm does it (CASE_DECALN in xterm's charproc.c). libvterm keeps the pen
/// and the margins here, so it isn't the reference (test/conformance/README.md).
void main() {
  const e = '\x1b';

  test('fills with E in the default style, whatever the pen', () {
    final screen = screenOf('$e[31;44;1m$e#8', cols: 4, rows: 2);
    expect(screen['rows'], [
      for (var r = 0; r < 2; r++)
        [
          for (var c = 0; c < 4; c++) {'t': 'E'}
        ],
    ]);
    expect(screen['cursor'], [0, 0]);
  });

  test('resets the pen for what follows', () {
    final screen = screenOf('$e[31;1m$e#8x', cols: 4, rows: 2);
    expect((screen['rows'] as List)[0][0], {'t': 'x'});
  });

  test('resets the scrolling margins', () {
    // With the margins still 2-4, a line feed on row 5 (outside them) wouldn't scroll.
    final screen = screenOf('$e[2;4r$e#8$e[5;1H\nX', cols: 4, rows: 5);
    expect((screen['rows'] as List)[3], [
      for (var c = 0; c < 4; c++) {'t': 'E'},
    ]);
    expect((screen['rows'] as List)[4], [
      {'t': 'X'},
    ]);
  });

  test('turns origin mode off', () {
    final terminal = Terminal();
    terminal.resize(4, 5);
    terminal.write('$e[2;4r$e[?6h$e#8');
    expect(terminal.originMode, isFalse);
    terminal.write('$e[1;1HX');
    expect(terminal.buffer.lines[terminal.buffer.scrollBack].getText(),
        startsWith('X'));
  });
}
