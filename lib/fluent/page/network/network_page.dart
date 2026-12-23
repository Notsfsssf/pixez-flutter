import 'package:fluent_ui/fluent_ui.dart';
import 'package:flutter/services.dart' show TextInputAction;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/page/network/network_preferences.dart';
import 'package:pixez/store/user_setting.dart';

class NetworkPage extends ConsumerStatefulWidget {
  final bool? automaticallyImplyLeading;

  const NetworkPage({super.key, this.automaticallyImplyLeading});

  @override
  ConsumerState<NetworkPage> createState() => _NetworkPageState();
}

class _NetworkPageState extends ConsumerState<NetworkPage>
    with NetworkSettingsActions<NetworkPage> {
  static const _contentWidth = 680.0;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingProvider);
    final labels = I18n.of(context);
    final typography = FluentTheme.of(context).typography;
    return ScaffoldPage(
      header: Center(
        child: SizedBox(
          width: _contentWidth,
          child: PageHeader(
            title: Row(
              children: [
                Flexible(child: Text(labels.network)),
                if (applying) ...[
                  const SizedBox(width: 12),
                  SizedBox.square(
                    dimension: 16,
                    child: ProgressRing(
                      strokeWidth: 2,
                      semanticLabel: labels.save,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      content: Center(
        child: SizedBox(
          width: _contentWidth,
          child: ListView(
            padding: const EdgeInsets.only(bottom: 12),
            children: [
              Text(labels.network_tip, style: typography.body),
              const SizedBox(height: 16),
              Semantics(
                header: true,
                child: Text(labels.network_mode, style: typography.bodyStrong),
              ),
              const SizedBox(height: 8),
              Card(
                padding: EdgeInsets.zero,
                child: Column(
                  children: [
                    for (final service in NetworkService.values) ...[
                      if (service != NetworkService.api) const Divider(),
                      _preference(
                        icon: service == NetworkService.api
                            ? FluentIcons.globe
                            : FluentIcons.lock,
                        title: service.title(labels),
                        value: service.mode(settings).title(labels),
                        onPressed: () => selectMode(service),
                      ),
                    ],
                  ],
                ),
              ),
              if (settings.networkMode.allowsImageSource) ...[
                const SizedBox(height: 16),
                Card(
                  padding: EdgeInsets.zero,
                  child: _preference(
                    icon: FluentIcons.picture,
                    title: labels.image_site,
                    value: networkAddressSummary(settings.pictureSource),
                    onPressed: editImageSource,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Expander(
                key: const PageStorageKey('network-advanced'),
                initiallyExpanded: true,
                leading: const Icon(FluentIcons.settings, size: 18),
                header: Text(labels.network_advanced),
                contentPadding: EdgeInsets.zero,
                content: Column(
                  children: [
                    for (final address in NetworkAddress.forSettings(
                      settings,
                    )) ...[
                      if (address != NetworkAddress.proxy) const Divider(),
                      _preference(
                        icon: address == NetworkAddress.proxy
                            ? FluentIcons.plug_connected
                            : FluentIcons.server,
                        title: address.title(labels),
                        value: address.summary(labels, settings),
                        onPressed: () => editAddress(address),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _preference({
    required IconData icon,
    required String title,
    required String value,
    required VoidCallback onPressed,
  }) {
    final trailingIcon = Directionality.of(context) == TextDirection.rtl
        ? FluentIcons.chevron_left
        : FluentIcons.chevron_right;
    return ListTile(
      margin: EdgeInsets.zero,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(4, 12, 16, 12),
      leading: Icon(icon, size: 18),
      title: Text(title),
      subtitle: Text(value, maxLines: 2, overflow: TextOverflow.ellipsis),
      trailing: Icon(trailingIcon, size: 12),
      onPressed: applying ? null : onPressed,
    );
  }

  @override
  Future<NetworkMode?> pickMode(NetworkService service, NetworkMode current) {
    return showDialog<NetworkMode>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);
        return _PreferenceDialog(
          title: service.title(labels),
          child: RadioGroup<NetworkMode>(
            groupValue: current,
            onChanged: (mode) => Navigator.of(context).pop(mode ?? current),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final mode in NetworkMode.selectableValues)
                  RadioButton<NetworkMode>(
                    value: mode,
                    autofocus: mode == current,
                    toggleable: true,
                    content: _OptionText(
                      title: mode.title(labels),
                      description: mode.description(labels),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Future<String?> pickAddress(NetworkAddress address, String? current) {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    return showDialog<String>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);
        void save() {
          final field = fieldKey.currentState!;
          if (field.validate()) Navigator.of(context).pop(field.value!.trim());
        }

        return _PreferenceDialog(
          title: address.title(labels),
          onSave: save,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(address.description(labels)),
              const SizedBox(height: 12),
              TextFormBox(
                key: fieldKey,
                initialValue: current,
                placeholder: address.hint,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                onFieldSubmitted: (_) => save(),
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                validator: (value) => address.validate(labels, value),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Future<String?> pickImageSource(String current) {
    var selected = ImageSourceChoice.fromSource(current);
    var custom = selected == ImageSourceChoice.custom ? current : '';
    final fieldKey = GlobalKey<FormFieldState<String>>();
    return showDialog<String>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final labels = I18n.of(context);
          void save() {
            if (selected == ImageSourceChoice.custom &&
                !fieldKey.currentState!.validate()) {
              return;
            }
            Navigator.of(context).pop(selected.host ?? custom.trim());
          }

          return _PreferenceDialog(
            title: labels.image_site,
            onSave: save,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                RadioGroup<ImageSourceChoice>(
                  groupValue: selected,
                  onChanged: (choice) {
                    if (choice != null) setDialogState(() => selected = choice);
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final choice in ImageSourceChoice.values)
                        RadioButton<ImageSourceChoice>(
                          value: choice,
                          content: _OptionText(
                            title: choice.title(labels),
                            description: choice.host,
                          ),
                        ),
                    ],
                  ),
                ),
                if (selected == ImageSourceChoice.custom)
                  TextFormBox(
                    key: fieldKey,
                    initialValue: custom,
                    placeholder: 'https://example.org/images',
                    autofocus: true,
                    autocorrect: false,
                    enableSuggestions: false,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.done,
                    onChanged: (value) => custom = value,
                    onFieldSubmitted: (_) => save(),
                    autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                    validator: (value) =>
                        PixivImageSource.isValidSource((value ?? '').trim())
                        ? null
                        : labels.image_source_invalid,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  void showSaveError(String title) {
    final labels = I18n.of(context);
    displayInfoBar(
      context,
      builder: (context, close) => InfoBar(
        title: Text('$title · ${labels.failed}'),
        severity: InfoBarSeverity.error,
      ),
    );
  }
}

class _PreferenceDialog extends StatelessWidget {
  const _PreferenceDialog({
    required this.title,
    required this.child,
    this.onSave,
  });

  final String title;
  final Widget child;
  final VoidCallback? onSave;

  @override
  Widget build(BuildContext context) {
    final labels = I18n.of(context);
    return Padding(
      padding: MediaQuery.viewInsetsOf(context) + const EdgeInsets.all(12),
      child: ContentDialog(
        constraints: const BoxConstraints(maxWidth: 460),
        title: Text(title),
        content: SingleChildScrollView(child: child),
        actions: [
          Button(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(labels.cancel),
          ),
          if (onSave != null)
            FilledButton(onPressed: onSave, child: Text(labels.save)),
        ],
      ),
    );
  }
}

class _OptionText extends StatelessWidget {
  const _OptionText({required this.title, this.description});

  final String title;
  final String? description;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsetsDirectional.fromSTEB(4, 9, 0, 9),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title),
          if (description != null) ...[
            const SizedBox(height: 3),
            Text(
              description!,
              style: FluentTheme.of(context).typography.caption,
            ),
          ],
        ],
      ),
    );
  }
}
