import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:chahta_learn/widgets/speaker.dart';
import 'package:chahta_learn/widgets/windows_sound.dart';

/// Runs inside the real Windows app build in CI, to show that clips load and reach PlaySound.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a clip loads and is handed to the sound system', (tester) async {
    await tester.runAsync(() async {
      await Sound.play('halito');
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    // ignore: avoid_print
    print('SOUND REPORT: ${Sound.lastReport}');
    if (Platform.isWindows) {
      // ignore: avoid_print
      print('OUTPUT DEVICES: ${WindowsSound.outputDevices}');
    }
    expect(Sound.lastReport, isNot(contains('could not load')));
    expect(Sound.lastReport, contains('13a0.wav'));
  });
}
