import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/store/user_setting.dart';

class SaveEffectTrailing extends ConsumerWidget {
  const SaveEffectTrailing({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final saveEffectEnable = ref.watch(
      userSettingProvider.select((s) => s.saveEffectEnable),
    );
    return FilterChip(
      label: Text(I18n.of(context).save_effect),
      selected: saveEffectEnable,
      onSelected: (bool value) {
        ref.read(userSettingProvider.notifier).setSaveEffectEnable(value);
      },
    );
  }
}
