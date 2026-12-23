import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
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
  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(userSettingProvider);
    final labels = I18n.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: widget.automaticallyImplyLeading ?? false,
        title: Text(labels.network),
        actions: [
          if (applying)
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 20),
              child: SizedBox.square(
                dimension: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  semanticsLabel: labels.save,
                ),
              ),
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: 680,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
              children: [
                Padding(
                  padding: const EdgeInsetsDirectional.fromSTEB(4, 0, 4, 16),
                  child: Text(
                    labels.network_tip,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: 4,
                    bottom: 10,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      labels.network_mode,
                      style: theme.textTheme.titleSmall?.copyWith(
                        color: colors.primary,
                      ),
                    ),
                  ),
                ),
                _SettingsCard(
                  child: Column(
                    children: [
                      for (final service in NetworkService.values) ...[
                        if (service != NetworkService.values.first)
                          const Divider(height: 1, indent: 72, endIndent: 16),
                        _SettingRow(
                          icon: service == NetworkService.api
                              ? Icons.collections_outlined
                              : Icons.key_outlined,
                          title: service.title(labels),
                          value: service.mode(settings).title(labels),
                          onTap: applying ? null : () => selectMode(service),
                          accent: true,
                        ),
                      ],
                    ],
                  ),
                ),
                if (settings.networkMode.allowsImageSource) ...[
                  const SizedBox(height: 12),
                  _SettingsCard(
                    child: _SettingRow(
                      icon: Icons.image_outlined,
                      title: labels.image_site,
                      value: networkAddressSummary(settings.pictureSource),
                      onTap: applying ? null : editImageSource,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                _SettingsCard(
                  child: ExpansionTile(
                    key: const PageStorageKey('network-advanced'),
                    initiallyExpanded: true,
                    tilePadding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 2,
                    ),
                    leading: const Icon(Icons.tune_rounded),
                    title: Text(labels.network_advanced),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [
                      const Divider(height: 1),
                      for (final address in NetworkAddress.forSettings(
                        settings,
                      ))
                        _SettingRow(
                          icon: address == NetworkAddress.proxy
                              ? Icons.route_outlined
                              : Icons.dns_outlined,
                          title: address.title(labels),
                          value: address.summary(labels, settings),
                          onTap: applying ? null : () => editAddress(address),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Future<NetworkMode?> pickMode(NetworkService service, NetworkMode current) {
    return showModalBottomSheet<NetworkMode>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) {
        final labels = I18n.of(context);
        final theme = Theme.of(context);
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: Semantics(
                    header: true,
                    child: Text(
                      service.title(labels),
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                ),
                RadioGroup<NetworkMode>(
                  groupValue: current,
                  onChanged: (mode) => Navigator.pop(context, mode ?? current),
                  child: Column(
                    children: [
                      for (final mode in NetworkMode.selectableValues)
                        RadioListTile<NetworkMode>(
                          value: mode,
                          toggleable: true,
                          selected: mode == current,
                          selectedTileColor:
                              theme.colorScheme.secondaryContainer,
                          activeColor: theme.colorScheme.onSecondaryContainer,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 4,
                          ),
                          controlAffinity: ListTileControlAffinity.trailing,
                          title: Text(mode.title(labels)),
                          subtitle: Text(mode.description(labels)),
                        ),
                    ],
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
          if (field.validate())
            Navigator.pop(context, field.value?.trim() ?? '');
        }

        return AlertDialog(
          scrollable: true,
          title: Text(address.title(labels)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(address.description(labels)),
              const SizedBox(height: 16),
              TextFormField(
                key: fieldKey,
                initialValue: current,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                decoration: InputDecoration(
                  hintText: address.hint,
                  border: const OutlineInputBorder(),
                  errorMaxLines: 4,
                ),
                validator: (value) => address.validate(labels, value),
                onFieldSubmitted: (_) => save(),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(labels.cancel),
            ),
            FilledButton(onPressed: save, child: Text(labels.save)),
          ],
        );
      },
    );
  }

  @override
  Future<String?> pickImageSource(String current) => showDialog<String>(
    context: context,
    builder: (_) => _ImageSourceDialog(current: current),
  );

  @override
  void showSaveError(String title) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('$title · ${I18n.of(context).failed}')),
    );
  }
}

class _SettingsCard extends StatelessWidget {
  const _SettingsCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerLow,
    clipBehavior: Clip.antiAlias,
    semanticContainer: false,
    child: child,
  );
}

class _SettingRow extends StatelessWidget {
  const _SettingRow({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    this.accent = false,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback? onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ListTile(
      enabled: onTap != null,
      onTap: onTap,
      contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: accent
            ? BoxDecoration(
                color: colors.secondaryContainer,
                borderRadius: BorderRadius.circular(12),
              )
            : null,
        child: Icon(
          icon,
          size: 22,
          color: accent ? colors.onSecondaryContainer : colors.onSurfaceVariant,
        ),
      ),
      title: Text(title),
      subtitle: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: const Icon(Icons.chevron_right, size: 20),
    );
  }
}

class _ImageSourceDialog extends StatefulWidget {
  const _ImageSourceDialog({required this.current});

  final String current;

  @override
  State<_ImageSourceDialog> createState() => _ImageSourceDialogState();
}

class _ImageSourceDialogState extends State<_ImageSourceDialog> {
  late ImageSourceChoice _choice;
  late String _customSource;
  final _fieldKey = GlobalKey<FormFieldState<String>>();

  @override
  void initState() {
    super.initState();
    _choice = ImageSourceChoice.fromSource(widget.current);
    _customSource = _choice == ImageSourceChoice.custom ? widget.current : '';
  }

  void _save() {
    if (_choice == ImageSourceChoice.custom &&
        !_fieldKey.currentState!.validate())
      return;
    Navigator.pop(context, _choice.host ?? _customSource.trim());
  }

  @override
  Widget build(BuildContext context) {
    final labels = I18n.of(context);
    return AlertDialog(
      scrollable: true,
      title: Text(labels.image_site),
      content: RadioGroup<ImageSourceChoice>(
        groupValue: _choice,
        onChanged: (value) {
          if (value != null) setState(() => _choice = value);
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final option in ImageSourceChoice.values)
              RadioListTile<ImageSourceChoice>(
                value: option,
                contentPadding: EdgeInsets.zero,
                title: Text(option.title(labels)),
                subtitle: option.host == null ? null : Text(option.host!),
              ),
            if (_choice == ImageSourceChoice.custom)
              TextFormField(
                key: _fieldKey,
                initialValue: _customSource,
                autofocus: true,
                autocorrect: false,
                enableSuggestions: false,
                keyboardType: TextInputType.url,
                textInputAction: TextInputAction.done,
                autovalidateMode: AutovalidateMode.onUserInteractionIfError,
                decoration: const InputDecoration(
                  hintText: 'https://example.org/images',
                  border: OutlineInputBorder(),
                  errorMaxLines: 4,
                ),
                onChanged: (text) => _customSource = text,
                validator: (text) =>
                    PixivImageSource.isValidSource((text ?? '').trim())
                    ? null
                    : labels.image_source_invalid,
                onFieldSubmitted: (_) => _save(),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(labels.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(labels.save)),
      ],
    );
  }
}
