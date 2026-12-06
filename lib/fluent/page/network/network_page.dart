import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:pixez/store/user_setting.dart';

class NetworkPage extends ConsumerStatefulWidget {
  final bool? automaticallyImplyLeading;

  const NetworkPage({Key? key, this.automaticallyImplyLeading})
    : super(key: key);

  @override
  _NetworkPageState createState() => _NetworkPageState();
}

class _NetworkPageState extends ConsumerState<NetworkPage> {
  late TextEditingController _textEditingController;

  @override
  void initState() {
    _textEditingController = TextEditingController(
      text: ref.read(userSettingProvider).pictureSource,
    );
    super.initState();
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userSetting = ref.watch(userSettingProvider);
    return ScaffoldPage(
      header: PageHeader(title: Text(I18n.of(context).network)),
      content: ListView(
        children: [
          ListTile(title: Text(I18n.of(context).network_tip)),
          ListTile(
            title: Text(I18n.of(context).proxy_address),
            subtitle: Text(
              userSetting.proxyUrl ?? I18n.of(context).proxy_address_system,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(FluentIcons.edit),
            onPressed: _editProxyUrl,
          ),
          ListTile(
            title: Text(I18n.of(context).ech_lookup_url),
            subtitle: Text(
              userSetting.echLookupUrl ??
                  PixezNetworkSettings.defaultEchLookupUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(FluentIcons.edit),
            onPressed: _editEchLookupUrl,
          ),
          _buildNetworkModeSetting(context, userSetting),
        ],
      ),
    );
  }

  Future<void> _editProxyUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(context).pop(field.value?.trim() ?? '');
          }
        }

        return ContentDialog(
          title: Text(labels.proxy_address),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.proxy_address_description),
              const SizedBox(height: 8),
              TextFormBox(
                key: fieldKey,
                initialValue: ref.read(userSettingProvider).proxyUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                placeholder: 'http://127.0.0.1:7890',
                onFieldSubmitted: (_) => save(),
                validator: (value) {
                  final url = (value ?? '').trim();
                  if (url.isNotEmpty &&
                      !PixezNetworkSettings.isValidProxyUrl(url)) {
                    return labels.proxy_address_invalid;
                  }
                  return null;
                },
              ),
            ],
          ),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(labels.cancel),
            ),
            FilledButton(onPressed: save, child: Text(labels.save)),
          ],
        );
      },
    );
    if (value == null) return;
    try {
      await ref.read(userSettingProvider.notifier).setProxyUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: Text('${labels.proxy_address} · ${labels.failed}'),
          severity: InfoBarSeverity.error,
        ),
      );
    }
  }

  Future<void> _editEchLookupUrl() async {
    final fieldKey = GlobalKey<FormFieldState<String>>();
    final value = await showDialog<String>(
      context: context,
      builder: (context) {
        final labels = I18n.of(context);

        void save() {
          final field = fieldKey.currentState;
          if (field != null && field.validate()) {
            Navigator.of(context).pop(field.value?.trim() ?? '');
          }
        }

        return ContentDialog(
          title: Text(labels.ech_lookup_url),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.ech_lookup_url_description),
              const SizedBox(height: 8),
              TextFormBox(
                key: fieldKey,
                initialValue: ref.read(userSettingProvider).echLookupUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                placeholder: PixezNetworkSettings.defaultEchLookupUrl,
                onFieldSubmitted: (_) => save(),
                validator: (value) {
                  final url = (value ?? '').trim();
                  if (url.isNotEmpty &&
                      !PixezNetworkSettings.isValidEchLookupUrl(url)) {
                    return labels.ech_lookup_url_invalid;
                  }
                  return null;
                },
              ),
            ],
          ),
          actions: [
            Button(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(labels.cancel),
            ),
            FilledButton(onPressed: save, child: Text(labels.save)),
          ],
        );
      },
    );
    if (value == null) return;
    try {
      await ref.read(userSettingProvider.notifier).setEchLookupUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      displayInfoBar(
        context,
        builder: (context, close) => InfoBar(
          title: Text('${labels.ech_lookup_url} · ${labels.failed}'),
          severity: InfoBarSeverity.error,
        ),
      );
    }
  }

  Widget _buildNetworkModeSetting(
    BuildContext context,
    UserSettingState userSetting,
  ) {
    final widget = Expander(
      initiallyExpanded: true,
      header: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(I18n.of(context).network_mode),
          Text(
            I18n.of(context).network_mode_restart_may_required,
            style: FluentTheme.of(context).typography.caption,
          ),
          const SizedBox(height: 8),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_oauth,
            groupValue: userSetting.oauthNetworkMode,
            onChanged: (value) => ref
                .read(userSettingProvider.notifier)
                .setOAuthNetworkMode(value),
          ),
          const SizedBox(height: 12),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_api_service,
            groupValue: userSetting.networkMode,
            onChanged: (value) =>
                ref.read(userSettingProvider.notifier).setNetworkMode(value),
          ),
        ],
      ),
      content: userSetting.networkMode.allowsImageSource
          ? Column(
              children: [
                ListTile(
                  title: Text(
                    I18n.of(context).image_site,
                    style: TextStyle(
                      color: FluentTheme.of(context).accentColor,
                    ),
                  ),
                  trailing: IconButton(
                    icon: Icon(FluentIcons.refresh),
                    onPressed: () async {
                      ref
                          .read(userSettingProvider.notifier)
                          .setPictureSource(ImageHost);
                      _resetSplashAndMaybeFetch(ImageHost);
                    },
                  ),
                ),
                ListTile.selectable(
                  title: Text(I18n.of(context).default_title),
                  selected: userSetting.pictureSource == ImageHost,
                  onSelectionChange: (value) async {
                    ref
                        .read(userSettingProvider.notifier)
                        .setPictureSource(ImageHost);
                    _resetSplashAndMaybeFetch(ImageHost);
                  },
                ),
                ListTile.selectable(
                  title: Text(ImageCatHost),
                  selected: userSetting.pictureSource == ImageCatHost,
                  onSelectionChange: (value) async {
                    await ref
                        .read(userSettingProvider.notifier)
                        .setPictureSource(ImageCatHost);
                    _resetSplashAndMaybeFetch(ImageCatHost);
                  },
                ),
                ListTile.selectable(
                  leading: Text(I18n.of(context).custom_host),
                  selected:
                      userSetting.pictureSource != ImageHost &&
                      userSetting.pictureSource != ImageCatHost,
                  title: TextBox(
                    maxLines: 1,
                    placeholder: 'Host',
                    controller: _textEditingController,
                  ),
                  trailing: IconButton(
                    onPressed: () async {
                      if (_textEditingController.text.isEmpty) return;
                      if (_textEditingController.text.trim().contains(" ")) {
                        displayInfoBar(
                          context,
                          builder: (context, VoidCallback) =>
                              InfoBar(title: Text('illegal')),
                        );
                        return;
                      }
                      final host = _textEditingController.text.trim();
                      await ref
                          .read(userSettingProvider.notifier)
                          .setPictureSource(host);
                      FocusScope.of(context).requestFocus(FocusNode());
                    },
                    icon: Icon(FluentIcons.check_mark),
                  ),
                ),
              ],
            )
          : const SizedBox.shrink(),
    );
    return widget;
  }

  void _resetSplashAndMaybeFetch(String host) {
    final splashStore = ref.read(splashStoreProvider.notifier);
    splashStore.setHost(host);
    splashStore.maybeFetch();
  }

  Widget _buildModeGroup(
    BuildContext context, {
    required String title,
    required NetworkMode groupValue,
    required Future Function(NetworkMode value) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title),
        const SizedBox(height: 6),
        RadioGroup<NetworkMode>(
          groupValue: groupValue,
          onChanged: (value) async {
            if (value == null || value == groupValue) return;
            await onChanged(value);
          },
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: NetworkMode.selectableValues.map((mode) {
              return RadioButton<NetworkMode>(
                value: mode,
                content: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(_networkModeTitle(context, mode)),
                    Text(
                      _networkModeMessage(context, mode),
                      style: FluentTheme.of(context).typography.caption,
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
      ],
    );
  }

  String _networkModeTitle(BuildContext context, NetworkMode mode) {
    switch (mode) {
      case NetworkMode.compat:
        return I18n.of(context).network_mode_compat;
      case NetworkMode.ech:
        return I18n.of(context).network_mode_ech;
      case NetworkMode.http3:
        return I18n.of(context).network_mode_http3;
      case NetworkMode.standard:
        return I18n.of(context).network_mode_standard;
    }
  }

  String _networkModeMessage(BuildContext context, NetworkMode mode) {
    switch (mode) {
      case NetworkMode.compat:
        return I18n.of(context).network_mode_compat_message;
      case NetworkMode.ech:
        return I18n.of(context).network_mode_ech_message;
      case NetworkMode.http3:
        return I18n.of(context).network_mode_http3_message;
      case NetworkMode.standard:
        return I18n.of(context).network_mode_standard_message;
    }
  }
}
