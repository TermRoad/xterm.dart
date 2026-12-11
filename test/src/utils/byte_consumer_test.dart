import 'package:test/test.dart';
import 'package:xterm/src/utils/byte_consumer.dart';

List<int> consumeAll(ByteConsumer consumer) {
  final result = <int>[];
  while (consumer.isNotEmpty) {
    result.add(consumer.consume());
  }
  return result;
}

void main() {
  group('ByteConsumer.add decodes code points as String.runes does', () {
    for (final (name, text) in [
      ('ASCII', 'hello, world\r\n'),
      ('BMP', 'café 你好 ▒'),
      ('surrogate pairs', '\u{1F600} a\u{1F680}b \u{20000}'),
      ('a lone high surrogate', 'a\uD83Db'),
      ('a lone low surrogate', 'a\uDE00b'),
      ('a high surrogate at the end', 'ab\uD83D'),
      ('empty', ''),
    ]) {
      test(name, () {
        final consumer = ByteConsumer()..add(text);
        expect(consumeAll(consumer), text.runes.toList());
      });
    }
  });

  test('printableRunLength stops at control characters and ESC', () {
    final consumer = ByteConsumer()..add('abc\x1b[1mde\rf');
    expect(consumer.printableRunLength(0x1f, 0x1b), 3);
    consumer.skip(3);
    expect(consumer.consume(), 0x1b);
    expect(consumer.printableRunLength(0x1f, 0x1b), 5); // "[1mde"
  });

  test('a run never crosses into the next block', () {
    final consumer = ByteConsumer()
      ..add('ab')
      ..add('cd');
    expect(consumer.printableRunLength(0x1f, 0x1b), 2);
    consumer.skip(2);
    expect(consumer.printableRunLength(0x1f, 0x1b), 0);
    expect(consumer.consume(), 'c'.codeUnitAt(0));
    expect(consumer.totalConsumed, 3);
  });
}
