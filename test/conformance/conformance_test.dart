// Compares xterm.dart's screen with libvterm's for each case in cases.json (README.md).
@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';
import 'package:xterm/core.dart';

const _dir = 'test/conformance';

void main() {
  final cases =
      (jsonDecode(File('$_dir/cases.json').readAsStringSync()) as List)
          .cast<Map<String, dynamic>>();
  final expected = jsonDecode(File('$_dir/expected.json').readAsStringSync())
      as Map<String, dynamic>;
  final known = (jsonDecode(
    File('$_dir/known_differences.json').readAsStringSync(),
  ) as Map<String, dynamic>)
      .cast<String, String>();

  test('every known difference names a case', () {
    final names = {
      for (final c in [...cases, ..._recordingCases()]) c['name'],
    };
    expect(known.keys.where((k) => !names.contains(k)), isEmpty);
  });

  for (final c in [...cases, ..._recordingCases()]) {
    final name = c['name'] as String;
    test(name, () {
      final actual = screenOf(
        c['input'] as String,
        cols: c['cols'] as int,
        rows: c['rows'] as int,
      );
      final difference = describeDifference(
        expected[name] as Map<String, dynamic>,
        actual,
      );
      final reason = known[name];
      if (reason == null) {
        expect(difference, isNull, reason: 'input: ${jsonEncode(c['input'])}');
      } else {
        expect(
          difference,
          isNotNull,
          reason: 'now matches libvterm: remove it from known_differences.json',
        );
      }
    });
  }
}

/// One case per checkpoint of each recording in recordings/: the recording's output up to it,
/// decoded as UTF-8 the way an app would (tool/recorder/record_all.py).
List<Map<String, dynamic>> _recordingCases() {
  final index = File('$_dir/recordings/recordings.json');
  if (!index.existsSync()) return [];
  final recordings =
      jsonDecode(index.readAsStringSync()) as Map<String, dynamic>;
  return [
    for (final MapEntry(key: name, value: rec as Map<String, dynamic>)
        in recordings.entries)
      for (final checkpoint in rec['checkpoints'] as List)
        {
          'name': 'rec/$name/${checkpoint[0]}',
          'cols': rec['cols'],
          'rows': rec['rows'],
          'input': utf8.decode(
            File('$_dir/recordings/${rec['file']}')
                .readAsBytesSync()
                .sublist(0, checkpoint[1] as int),
            allowMalformed: true,
          ),
        },
  ];
}

/// xterm.dart's screen after [input], in vtdump's format (tool/vterm-ref/vtdump.c).
Map<String, dynamic> screenOf(
  String input, {
  required int cols,
  required int rows,
}) {
  final terminal = Terminal(maxLines: 1000);
  terminal.resize(cols, rows);
  terminal.write(input);
  final buffer = terminal.buffer;
  return {
    'cursor': [buffer.cursorY, buffer.cursorX],
    'alt': terminal.isUsingAltBuffer,
    'rows': [
      for (var row = 0; row < rows; row++)
        _cells(buffer.lines[buffer.scrollBack + row], cols),
    ],
  };
}

List<Map<String, dynamic>> _cells(BufferLine line, int cols) {
  final cells = <Map<String, dynamic>>[];
  var last = -1;
  for (var col = 0; col < cols && col < line.length; col++) {
    final cell = _cell(line, col);
    cells.add(cell);
    if (!_isBlank(cell)) last = col;
  }
  return cells.sublist(0, last + 1);
}

Map<String, dynamic> _cell(BufferLine line, int col) {
  final codePoint = line.getCodePoint(col);
  final width = line.getWidth(col);
  final covered = col > 0 && line.getWidth(col - 1) == 2;
  final cell = <String, dynamic>{
    't': covered
        ? ''
        : codePoint == 0
            ? ' '
            : String.fromCharCode(codePoint) + (line.getCombining(col) ?? ''),
  };
  if (covered) {
    cell['w'] = 0;
  } else if (width == 2) {
    cell['w'] = 2;
  }
  final fg = _color(line.getForeground(col));
  if (fg != null) cell['fg'] = fg;
  final bg = _color(line.getBackground(col));
  if (bg != null) cell['bg'] = bg;
  final attrs = line.getAttributes(col);
  final names = [
    if (attrs & CellAttr.bold != 0) 'bold',
    if (attrs & CellAttr.italic != 0) 'italic',
    if (attrs & CellAttr.underline != 0) 'underline',
    if (attrs & CellAttr.blink != 0) 'blink',
    if (attrs & CellAttr.inverse != 0) 'inverse',
    if (attrs & CellAttr.invisible != 0) 'invisible',
    if (attrs & CellAttr.strikethrough != 0) 'strikethrough',
    // libvterm has no faint attribute, so faint isn't compared.
  ];
  if (names.isNotEmpty) cell['a'] = names;
  return cell;
}

String? _color(int value) {
  final type = value & CellColor.typeMask;
  final v = value & CellColor.valueMask;
  if (type == CellColor.normal) return null;
  if (type == CellColor.named || type == CellColor.palette) return 'i$v';
  return '#${v.toRadixString(16).padLeft(6, '0')}';
}

bool _isBlank(Map<String, dynamic> cell) =>
    cell.length == 1 && cell['t'] == ' ';

/// A readable description of the first way [actual] differs from [expected], or null.
/// The covered half of a wide character is never drawn on its own, so only its text and width
/// are compared.
Object? _comparable(Object? cell) =>
    cell is Map && cell['w'] == 0 ? {'t': cell['t'], 'w': 0} : cell;

String? describeDifference(
  Map<String, dynamic> expected,
  Map<String, dynamic> actual,
) {
  const json = JsonEncoder();
  if (json.convert(expected['cursor']) != json.convert(actual['cursor'])) {
    return 'cursor: libvterm ${expected['cursor']}, xterm.dart ${actual['cursor']}';
  }
  if (expected['alt'] != actual['alt']) {
    return 'alt screen: libvterm ${expected['alt']}, xterm.dart ${actual['alt']}';
  }
  final expectedRows = expected['rows'] as List;
  final actualRows = actual['rows'] as List;
  for (var row = 0; row < expectedRows.length; row++) {
    final e = expectedRows[row] as List;
    final a = actualRows[row] as List;
    for (var col = 0; col < e.length || col < a.length; col++) {
      final ec = col < e.length ? json.convert(_comparable(e[col])) : '(blank)';
      final ac = col < a.length ? json.convert(_comparable(a[col])) : '(blank)';
      if (ec != ac) {
        return 'row $row col $col: libvterm $ec, xterm.dart $ac';
      }
    }
  }
  return null;
}
