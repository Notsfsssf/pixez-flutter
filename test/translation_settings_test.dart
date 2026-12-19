import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/page/hello/setting/translation_settings_page.dart';
import 'package:pixez/translation/translation_service.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<void> openSettings(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: TextButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => const TranslationSettingsPage(),
                  ),
                ),
                child: const Text('open-settings'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('open-settings'));
    await tester.pumpAndSettle();
  }

  Future<void> chooseProvider(WidgetTester tester, String label) async {
    await tester.tap(find.byKey(const ValueKey('novel-provider')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label).last);
    await tester.pumpAndSettle();
  }

  testWidgets('switching provider swaps credential fields and saves it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await openSettings(tester);
    expect(find.text('阅读翻译'), findsOneWidget);
    expect(find.text('文本翻译 API Key'), findsOneWidget);

    await chooseProvider(tester, 'DeepL API Free');
    expect(find.text('小牛翻译'), findsNothing);
    expect(find.text('DeepL API Free API Key'), findsOneWidget);

    await tester.enterText(
      find.ancestor(
        of: find.text('DeepL API Free API Key'),
        matching: find.byType(TextField),
      ),
      'deepl-key',
    );
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();

    final saved = await TranslationSettings.load();
    expect(saved.novelProvider, NovelTranslator.deepLFree);
    expect(saved.selectedTextKey, 'deepl-key');
    expect(saved.configured(TranslationKind.novel), isTrue);
  });

  testWidgets('Azure shows the region field and keeps other provider keys', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await openSettings(tester);
    await chooseProvider(tester, 'Azure Translator');
    expect(find.text('Azure 区域（全局资源可留空）'), findsOneWidget);
    expect(find.text('小牛翻译'), findsNothing);

    await tester.enterText(
      find.ancestor(
        of: find.text('Azure Translator API Key'),
        matching: find.byType(TextField),
      ),
      'azure-key',
    );
    await tester.enterText(
      find.ancestor(
        of: find.text('Azure 区域（全局资源可留空）'),
        matching: find.byType(TextField),
      ),
      'japaneast',
    );

    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final azure = await TranslationSettings.load();
    expect(azure.novelProvider, NovelTranslator.azure);
    expect(azure.azureRegion, 'japaneast');
    expect(azure.selectedTextKey, 'azure-key');

    // The DeepL key stays available after switching back to Azure.
    await openSettings(tester);
    await chooseProvider(tester, 'DeepL API Free');
    expect(find.text('DeepL API Free API Key'), findsOneWidget);
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final switched = await TranslationSettings.load();
    expect(switched.novelProvider, NovelTranslator.deepLFree);
    expect(switched.providerKeys[NovelTranslator.azure], 'azure-key');
    expect(switched.azureRegion, 'japaneast');
  });

  testWidgets('saving an empty form clears stored credentials', (tester) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await const TranslationSettings(
      novelProvider: NovelTranslator.deepLFree,
      providerKeys: {NovelTranslator.deepLFree: 'old-key'},
    ).save();
    expect(
      (await TranslationSettings.load()).configured(TranslationKind.novel),
      isTrue,
    );

    await openSettings(tester);
    await chooseProvider(tester, '小牛翻译');
    await tester.tap(find.text('保存'));
    await tester.pumpAndSettle();
    final empty = await TranslationSettings.load();
    expect(empty.novelProvider, NovelTranslator.niuTrans);
    expect(empty.selectedTextKey, isEmpty);
    expect(empty.configured(TranslationKind.novel), isFalse);
  });
}
