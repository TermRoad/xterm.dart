import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// Goldens are rendered on Linux, where CI runs, and compared exactly there. Text antialiasing
/// differs on other systems, by as much as a real one-pixel shift changes these small images, so
/// no tolerance can tell the two apart: elsewhere a mismatch prints a note and passes, and CI is
/// the check. To update a golden, take the `*_testImage.png` from CI's `golden-failures` artifact.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final comparator = goldenFileComparator;
  if (comparator is LocalFileComparator && !Platform.isLinux) {
    goldenFileComparator = _NotOnLinuxComparator(
      Uri.parse('${comparator.basedir}flutter_test_config.dart'),
    );
  }
  await testMain();
}

class _NotOnLinuxComparator extends LocalFileComparator {
  _NotOnLinuxComparator(super.testFile);

  @override
  Future<bool> compare(Uint8List imageBytes, Uri golden) async {
    final result = await GoldenFileComparator.compareLists(
      imageBytes,
      await getGoldenBytes(golden),
    );
    if (!result.passed) {
      debugPrint(
        'Golden $golden differs by ${(result.diffPercent * 100).toStringAsFixed(2)}% on '
        '${Platform.operatingSystem}; goldens are checked on Linux (CI).',
      );
    }
    result.dispose();
    return true;
  }
}
