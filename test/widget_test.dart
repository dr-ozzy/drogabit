import 'dart:io';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:drogabit/main.dart';
import 'package:drogabit/services/atualizacao.dart';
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
      if (call.method == 'getAppVersion') {
        return '1.3.0';
      }
      if (call.method == 'getUpdatePrefs') {
        return <String, dynamic>{
          'lastCheckMs': DateTime.now().millisecondsSinceEpoch,
          'dismissedVersion': '',
        };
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

  test('versaoMaior compara versoes semanticas corretamente', () {
    expect(versaoMaior('1.3.1', '1.3.0'), isTrue);
    expect(versaoMaior('1.10.0', '1.9.2'), isTrue);
    expect(versaoMaior('1.3.0', '1.3.0'), isFalse);
    expect(versaoMaior('1.2.9', '1.3.0'), isFalse);
  });

  test('lerVersaoPublicada aceita apenas links do repositorio oficial', () {
    final valida = lerVersaoPublicada({
      'tag_name': 'v1.4.0',
      'html_url': 'https://github.com/dr-ozzy/drogabit/releases/tag/v1.4.0',
      'draft': false,
      'prerelease': false,
      'assets': [
        {
          'name': 'DrogaBit-v1.4.0-arm64.apk',
          'browser_download_url':
              'https://github.com/dr-ozzy/drogabit/releases/download/v1.4.0/DrogaBit-v1.4.0-arm64.apk',
        },
      ],
    });
    expect(valida, isNotNull);
    expect(valida!.versao, '1.4.0');
    expect(valida.apk, endsWith('.apk'));

    final externa = lerVersaoPublicada({
      'tag_name': 'v9.9.9',
      'html_url': 'https://example.com/fake',
      'draft': false,
      'prerelease': false,
    });
    expect(externa, isNull);
  });
}
