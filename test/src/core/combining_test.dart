import 'package:test/test.dart';
import 'package:xterm/xterm.dart';

/// Combining marks are kept beside the cells (BufferLine.getCombining); these check they follow
/// their character through text extraction and reflow.
void main() {
  test('getText includes combining marks', () {
    final terminal = Terminal();
    terminal.resize(10, 2);
    terminal.write('café ok');
    expect(
      terminal.buffer.lines[terminal.buffer.scrollBack].getText(),
      startsWith('café ok'),
    );
  });

  test('combining marks follow their character when the width reflows', () {
    final terminal = Terminal(reflowEnabled: true);
    terminal.resize(10, 4);
    terminal.write('abcdefgh́ij');
    terminal.resize(4, 4);
    terminal.resize(10, 4);
    final buffer = terminal.buffer;
    final text = [
      for (var i = 0; i < buffer.lines.length; i++) buffer.lines[i].getText(),
    ].join();
    expect(text, contains('h́'));
    expect(text, isNot(contains('́́')));
  });
}
