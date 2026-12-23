/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/store/top_store.dart';
import 'package:pixez/store/user_setting.dart';

class ColorPickPage extends StatefulWidget {
  final Color initialColor;

  ColorPickPage({required this.initialColor});

  @override
  _ColorPickPageState createState() => _ColorPickPageState();
}

class _ColorPickPageState extends State<ColorPickPage> {
  late Color pickerColor;

  static const skinList = [
    Color(0xFF00BCD4), // cyan[500]
    Color(0xFFE91E63), // pink[500]
    Color(0xFF4CAF50), // green[500]
    Color(0xFF795548), // brown[500]
    Color(0xFF9C27B0), // purple[500]
    Color(0xFF2196F3), // blue[500]
    Color(0xFFFB7299),
  ];

  @override
  void initState() {
    pickerColor = widget.initialColor;
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return ContentDialog(
      title: Text(I18n.of(context).pick_a_color),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ColorPicker(
              isAlphaEnabled: false,
              isMoreButtonVisible: false,
              isAlphaSliderVisible: false,
              isAlphaTextInputVisible: false,
              isHexInputVisible: true,
              color: pickerColor,
              onChanged: (color) {
                setState(() {
                  pickerColor = color;
                });
              },
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final color in skinList)
                  GestureDetector(
                    onTap: () {
                      setState(() {
                        pickerColor = color;
                      });
                    },
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(10),
                        color: color,
                        border: pickerColor == color
                            ? Border.all(
                                color: FluentTheme.of(context).accentColor,
                                width: 2,
                              )
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        Button(
          child: Text(I18n.of(context).cancel),
          onPressed: () => Navigator.of(context).pop(),
        ),
        FilledButton(
          child: Text(I18n.of(context).ok),
          onPressed: () => Navigator.of(context).pop(pickerColor),
        ),
      ],
    );
  }
}

class ThemePage extends ConsumerStatefulWidget {
  @override
  _ThemePageState createState() => _ThemePageState();
}

class _ThemePageState extends ConsumerState<ThemePage> {
  @override
  void initState() {
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    return ContentDialog(
      title: Text(I18n.of(context).skin),
      constraints: BoxConstraints(
        maxHeight: userSetting.useDynamicColor ? 350 : 400,
        maxWidth: 400,
      ),
      content: Column(
        children: [
          ListTile(
            title: Text(I18n.of(context).theme),
            trailing: ComboBox<int>(
              items: [
                ComboBoxItem(child: Text(I18n.of(context).system), value: 0),
                ComboBoxItem(child: Text(I18n.of(context).light), value: 1),
                ComboBoxItem(child: Text(I18n.of(context).dark), value: 2),
              ],
              value: userSetting.themeMode.index,
              onChanged: (i) {
                if (i == null) return;
                ref.read(userSettingProvider.notifier).setThemeMode(i);
              },
            ),
          ),
          ListTile(
            title: Text(
              "AMOLED",
              style: TextStyle(
                color: FluentTheme.of(context).accentColor,
                fontSize: 16,
              ),
            ),
            trailing: ToggleSwitch(
              checked: userSetting.isAMOLED,
              onChanged: (v) =>
                  ref.read(userSettingProvider.notifier).setIsAMOLED(v),
            ),
          ),
          ListTile(
            title: Text(
              "Pixiv UWP Style",
              style: TextStyle(
                color: FluentTheme.of(context).accentColor,
                fontSize: 16,
              ),
            ),
            trailing: ToggleSwitch(
              checked: userSetting.isTopMode,
              onChanged: (v) =>
                  ref.read(userSettingProvider.notifier).setIsTopMode(v),
            ),
          ),
          ListTile(
            title: Text(I18n.of(context).dynamic_color),
            trailing: ToggleSwitch(
              checked: userSetting.useDynamicColor,
              onChanged: (v) =>
                  ref.read(userSettingProvider.notifier).setUseDynamicColor(v),
            ),
          ),
          if (!userSetting.useDynamicColor)
            ListTile(
              title: Text(I18n.of(context).seed_color),
              trailing: SizedBox(
                width: 30,
                height: 30,
                child: Container(
                  decoration: BoxDecoration(
                    color: userSetting.seedColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              onPressed: _pickColor,
            ),
        ],
      ),
      actions: [
        FilledButton(
          child: Text(I18n.of(context).ok),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }

  _pickColor() async {
    final userSetting = ref.read(userSettingProvider);
    Color? result = await showDialog(
      context: context,
      builder: (context) => ColorPickPage(initialColor: userSetting.seedColor),
    );
    if (result != null) {
      await ref.read(userSettingProvider.notifier).setThemeData(result);
      ref.read(topStoreProvider).setTop("main");
    }
  }
}
