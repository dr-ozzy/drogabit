import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drogabit/main.dart';
import 'package:drogabit/services/drogabit_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const nativeChannel = MethodChannel('br.com.antigravity.drogabit/native');

  testWidgets('DrogaBit renders main shell smoke test', (WidgetTester tester) async {
    late Directory tempDir;
    await tester.runAsync(() async {
      tempDir = await Directory.systemTemp.createTemp('drogabit_test_');
    });

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(nativeChannel, (MethodCall call) async {
      if (call.method == 'getStorageDir') {
        return tempDir.path;
      }
      if (call.method == 'getSecurityAudit') {
        return <String, dynamic>{
          'packageName': 'br.com.antigravity.drogabit',
          'permissions': <String>[],
          'hasInternet': false,
          'hasLocation': false,
          'hasAdId': false,
        };
      }
      return null;
    });

    addTearDown(() async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(nativeChannel, null);
      await tester.runAsync(() async {
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });
    });

    final controller = DrogaBitController();
    await tester.runAsync(() async {
      await controller.initialize();
    });

    await tester.pumpWidget(DrogaBitApp(controller: controller));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('DrogaBit'), findsOneWidget);
    expect(find.text('Hoje'), findsWidgets);
  });
}
