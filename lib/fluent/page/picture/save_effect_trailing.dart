import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/store/user_setting.dart';

class SaveEffectTrailing extends ConsumerWidget {
  const SaveEffectTrailing({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saveEffectEnable = ref.watch(
      userSettingProvider.select((s) => s.saveEffectEnable),
    );
    return ToggleSwitch(
      content: Text(I18n.of(context).save_effect),
      checked: saveEffectEnable,
      onChanged: (bool value) {
        ref.read(userSettingProvider.notifier).setSaveEffectEnable(value);
      },
    );
  }
}
