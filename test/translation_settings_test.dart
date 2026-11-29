import 'package:flutter_test/flutter_test.dart';
import 'package:pixez/translation/translation_settings.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('漫画模型预热默认关闭，可持久保存开启和关闭', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final settings = TranslationSettings(prefs);
    await settings.init();
    expect(settings.comicModelPrewarm, isFalse);

    await settings.setComicModelPrewarm(true);
    expect(settings.comicModelPrewarm, isTrue);
    final reloaded = TranslationSettings(prefs);
    await reloaded.init();
    expect(reloaded.comicModelPrewarm, isTrue);

    await reloaded.setComicModelPrewarm(false);
    expect(reloaded.comicModelPrewarm, isFalse);
    await settings.init();
    expect(settings.comicModelPrewarm, isFalse);
  });
}
