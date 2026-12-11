import 'package:test/test.dart';

import '../../conformance/conformance_test.dart' show screenOf;

/// Insert mode with a wide character, as xterm does it: room is made for both of its cells.
/// libvterm makes room for one only, so it isn't the reference here (test/conformance/README.md).
void main() {
  const e = '\x1b';

  test('a wide character in insert mode shifts the line by two cells', () {
    final screen = screenOf('abcd$e[1;2H$e[4h中', cols: 8, rows: 1);
    expect((screen['rows'] as List)[0], [
      {'t': 'a'},
      {'t': '中', 'w': 2},
      {'t': '', 'w': 0},
      {'t': 'b'},
      {'t': 'c'},
      {'t': 'd'},
    ]);
    expect(screen['cursor'], [0, 3]);
  });
}
