import 'package:test/test.dart';
import 'package:xterm/xterm.dart';

/// The fast path for runs of printable text must leave the same screen as writing one
/// character at a time.
void main() {
  String screen(Terminal t) => [
        for (var i = 0; i < t.buffer.lines.length; i++)
          t.buffer.lines[i].getText(),
      ].join('|');

  const e = '\x1b';
  final inputs = {
    'wrapping': 'x' * 75 + 'hello world, wrapping across the margin\r\n',
    'autowrap off': '$e[?7l${'y' * 90}z$e[?7h!',
    'DEC line drawing': '$e(0lqqk$e(B ok',
    'insert mode': 'abcdef$e[1;3H$e[4hXYZ$e[4l',
    'mixed widths': 'ab中cd́ef${'g' * 80}',
    'colour runs': '$e[31mred$e[0m plain $e[1mbold',
  };

  for (final MapEntry(key: name, value: input) in inputs.entries) {
    test(name, () {
      final whole = Terminal()..resize(80, 4);
      whole.write(input);

      final oneByOne = Terminal()..resize(80, 4);
      for (final rune in input.runes) {
        oneByOne.write(String.fromCharCode(rune));
      }

      expect(screen(whole), screen(oneByOne));
      expect(whole.buffer.cursorX, oneByOne.buffer.cursorX);
      expect(whole.buffer.cursorY, oneByOne.buffer.cursorY);
    });
  }
}
