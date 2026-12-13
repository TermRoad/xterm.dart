import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/src/ui/custom_text_edit.dart';

void main() {
  late List<String> events;
  final key = GlobalKey<CustomTextEditState>();

  Future<CustomTextEditState> pump(WidgetTester tester,
      {bool deleteDetection = false}) async {
    events = [];
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: CustomTextEdit(
          key: key,
          focusNode: FocusNode(),
          deleteDetection: deleteDetection,
          onInsert: (text) => events.add('insert $text'),
          onDelete: () => events.add('delete'),
          onComposing: (text) => events.add('composing ${text ?? '-'}'),
          onAction: (_) {},
          onKeyEvent: (_, __) => KeyEventResult.ignored,
          child: const SizedBox(),
        ),
      ),
    );
    return key.currentState!;
  }

  TextEditingDeltaInsertion insert(String oldText, String text,
          {TextRange composing = TextRange.empty}) =>
      TextEditingDeltaInsertion(
        oldText: oldText,
        textInserted: text,
        insertionOffset: oldText.length,
        selection:
            TextSelection.collapsed(offset: oldText.length + text.length),
        composing: composing,
      );

  testWidgets('typing inserts each character once', (tester) async {
    final edit = await pump(tester);
    edit.updateEditingValueWithDeltas([insert('', 'a')]);
    edit.updateEditingValueWithDeltas([insert('', 'b')]);
    expect(
        events.where((e) => e.startsWith('insert')), ['insert a', 'insert b']);
  });

  testWidgets(
      'a key typed before the platform saw the reset is not typed twice',
      (tester) async {
    // The platform added "b" to "a" before it applied our reset to "".
    final edit = await pump(tester);
    edit.updateEditingValueWithDeltas([insert('', 'a')]);
    edit.updateEditingValueWithDeltas([insert('a', 'b')]);
    expect(
        events.where((e) => e.startsWith('insert')), ['insert a', 'insert b']);
  });

  testWidgets(
      'a composition shows while composing and is inserted once committed',
      (tester) async {
    final edit = await pump(tester);
    edit.updateEditingValueWithDeltas(
        [insert('', 'n', composing: const TextRange(start: 0, end: 1))]);
    edit.updateEditingValueWithDeltas(
        [insert('n', 'i', composing: const TextRange(start: 0, end: 2))]);
    edit.updateEditingValueWithDeltas([
      const TextEditingDeltaReplacement(
        oldText: 'ni',
        replacementText: '你',
        replacedRange: TextRange(start: 0, end: 2),
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange.empty,
      ),
    ]);
    expect(events, ['composing n', 'composing ni', 'composing -', 'insert 你']);
  });

  testWidgets('a composition committed without a text change inserts its text',
      (tester) async {
    final edit = await pump(tester);
    edit.updateEditingValueWithDeltas(
        [insert('', 'é', composing: const TextRange(start: 0, end: 1))]);
    edit.updateEditingValueWithDeltas([
      const TextEditingDeltaNonTextUpdate(
        oldText: 'é',
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange.empty,
      ),
    ]);
    expect(events, ['composing é', 'composing -', 'insert é']);
  });

  testWidgets(
      'deleting with delete detection sends one backspace per character',
      (tester) async {
    final edit = await pump(tester, deleteDetection: true);
    edit.updateEditingValueWithDeltas([
      const TextEditingDeltaDeletion(
        oldText: '  ',
        deletedRange: TextRange(start: 1, end: 2),
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange.empty,
      ),
    ]);
    expect(events, ['delete']);
  });

  testWidgets('a replacement deletes what it replaces, then types the new text',
      (tester) async {
    final edit = await pump(tester);
    edit.updateEditingValueWithDeltas([
      const TextEditingDeltaReplacement(
        oldText: 'ab',
        replacementText: 'x',
        replacedRange: TextRange(start: 0, end: 2),
        selection: TextSelection.collapsed(offset: 1),
        composing: TextRange.empty,
      ),
    ]);
    expect(events, ['delete', 'delete', 'insert x']);
  });
}
