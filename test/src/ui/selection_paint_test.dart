import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:xterm/xterm.dart';

void main() {
  // Themes give a solid selection colour, as most terminal themes do: the selected text must still
  // show, so the selection goes behind the text, not over it.
  testWidgets('selected text is painted over the selection colour',
      (tester) async {
    const selection = Color(0xFFFF0000);
    const foreground = Color(0xFFFFFFFF);
    const background = Color(0xFF000000);
    final theme = TerminalTheme(
      cursor: background,
      selection: selection,
      foreground: foreground,
      background: background,
      black: background,
      white: foreground,
      red: selection,
      green: foreground,
      yellow: foreground,
      blue: foreground,
      magenta: foreground,
      cyan: foreground,
      brightBlack: foreground,
      brightRed: foreground,
      brightGreen: foreground,
      brightYellow: foreground,
      brightBlue: foreground,
      brightMagenta: foreground,
      brightCyan: foreground,
      brightWhite: foreground,
      searchHitBackground: foreground,
      searchHitBackgroundCurrent: foreground,
      searchHitForeground: background,
    );
    final terminal = Terminal();
    final controller = TerminalController();
    final boundary = GlobalKey();
    final view = GlobalKey<TerminalViewState>();
    await tester.pumpWidget(MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: boundary,
          child: SizedBox(
            width: 400,
            height: 200,
            child: TerminalView(
              terminal,
              key: view,
              controller: controller,
              theme: theme,
              hardwareKeyboardOnly: true,
            ),
          ),
        ),
      ),
    ));
    // Out of the cursor's way: the cursor ends after the text.
    terminal.write('XXXXXXXX\r\n');
    controller.setSelection(
      terminal.buffer.createAnchor(0, 0),
      terminal.buffer.createAnchor(8, 0),
    );
    await tester.pump();

    final cell = view.currentState!.renderTerminal.cellSize;
    final image = await tester.runAsync(() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await render.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      return (image.width, bytes!);
    });
    final (width, bytes) = image!;
    Color pixel(double x, double y) {
      final i = (y.round() * width + x.round()) * 4;
      return Color.fromARGB(bytes.getUint8(i + 3), bytes.getUint8(i),
          bytes.getUint8(i + 1), bytes.getUint8(i + 2));
    }

    // The test font draws every character as a solid box filling most of its cell: the middle of
    // the third X is the glyph, the selection colour is between the glyphs' edges and the cell's.
    final middle = pixel(cell.width * 2.5, cell.height * 0.5);
    expect(middle, foreground,
        reason: 'the glyph, not the selection, at the cell\'s middle');
    final rowAfter = pixel(cell.width * 2.5, cell.height * 1.5);
    expect(rowAfter, background);
  });
}
