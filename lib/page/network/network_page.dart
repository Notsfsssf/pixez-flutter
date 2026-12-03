import 'package:material_ui/material_ui.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/network/pixez_network_settings.dart';

class NetworkPage extends StatefulWidget {
  final bool? automaticallyImplyLeading;

  const NetworkPage({Key? key, this.automaticallyImplyLeading})
    : super(key: key);

  @override
  _NetworkPageState createState() => _NetworkPageState();
}

class _NetworkPageState extends State<NetworkPage> {
  late bool _automaticallyImplyLeading;
  late TextEditingController _textEditingController;

  @override
  void initState() {
    _textEditingController = TextEditingController(
      text: userSetting.pictureSource,
    );
    _automaticallyImplyLeading = widget.automaticallyImplyLeading ?? false;
    super.initState();
  }

  @override
  void dispose() {
    _textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Observer(
        builder: (_) {
          return ListView(
            children: [
              AppBar(
                backgroundColor: Colors.transparent,
                iconTheme: IconThemeData(
                  color: Theme.of(context).textTheme.bodyLarge!.color,
                ),
                automaticallyImplyLeading: _automaticallyImplyLeading,
                elevation: 0.0,
              ),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Text(
                  I18n.of(context).network,
                  style: Theme.of(context).textTheme.headlineSmall,
                  textAlign: TextAlign.center,
                ),
              ),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.0),
                child: Text(
                  I18n.of(context).network_tip,
                  style: TextStyle(fontSize: 12.0, color: Colors.grey),
                  textAlign: TextAlign.center,
                ),
              ),
              const Padding(padding: EdgeInsets.symmetric(vertical: 5.0)),
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: _buildNetworkModeSetting(context),
              ),
              Visibility(
                visible: userSetting.networkMode.allowsImageSource,
                child: Padding(
                  padding: const EdgeInsets.all(8.0),
                  child: Card(
                    child: Column(
                      children: [
                        ListTile(
                          title: Text(
                            I18n.of(context).image_site,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodyLarge!
                                  .color,
                            ),
                          ),
                          trailing: IconButton(
                            icon: Icon(Icons.refresh_outlined),
                            onPressed: () async {
                              userSetting.setPictureSource(ImageHost);
                              splashStore.setHost(ImageHost);
                              splashStore.helloWord = "= w =";
                              splashStore.maybeFetch();
                            },
                          ),
                        ),
                        ListTile(
                          title: Text(
                            I18n.of(context).default_title,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodyLarge!
                                  .color,
                            ),
                          ),
                          selected: userSetting.pictureSource == ImageHost,
                          selectedTileColor: Theme.of(context)
                              .colorScheme
                              .secondary,
                          onTap: () async {
                            userSetting.setPictureSource(ImageHost);
                            splashStore.setHost(ImageHost);
                            splashStore.helloWord = "= w =";
                            splashStore.maybeFetch();
                          },
                        ),
                        ListTile(
                          title: Text(
                            ImageCatHost,
                            style: TextStyle(
                              color: Theme.of(context)
                                  .textTheme
                                  .bodyLarge!
                                  .color,
                            ),
                          ),
                          selected: userSetting.pictureSource == ImageCatHost,
                          selectedTileColor: Theme.of(context)
                              .colorScheme
                              .secondary,
                          onTap: () async {
                            userSetting.setPictureSource(ImageCatHost);
                            splashStore.setHost(ImageCatHost);
                          },
                        ),
                        ListTile(
                          selected:
                              userSetting.pictureSource != ImageHost &&
                              userSetting.pictureSource != ImageCatHost,
                          selectedTileColor: Theme.of(context)
                              .colorScheme
                              .secondary,
                          title: Theme(
                            data: Theme.of(context).copyWith(
                              primaryColor: Theme.of(context)
                                  .colorScheme
                                  .secondary,
                            ),
                            child: TextField(
                              maxLines: 1,
                              controller: _textEditingController,
                              decoration: InputDecoration(
                                hintText: 'Host',
                                suffixIcon: IconButton(
                                  onPressed: () async {
                                    if (_textEditingController.text.isEmpty)
                                      return;
                                    if (_textEditingController.text
                                        .trim()
                                        .contains(" ")) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                            SnackBar(
                                              content: Text("illegal"),
                                              backgroundColor: Colors.red,
                                            ),
                                          );
                                      return;
                                    }
                                    final host = _textEditingController.text
                                        .trim();
                                    await userSetting.setPictureSource(host);
                                    FocusScope.of(context)
                                        .requestFocus(FocusNode());
                                  },
                                  icon: Icon(Icons.check, color: Colors.black),
                                ),
                                labelText: I18n.of(context).custom_host,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildNetworkModeSetting(BuildContext context) {
    return Card(
      child: Column(
        children: [
          ListTile(
            title: Text(I18n.of(context).network_mode),
            subtitle: Text(I18n.of(context).network_mode_restart_may_required),
          ),
          ListTile(
            title: Text(I18n.of(context).proxy_address),
            subtitle: Text(
              userSetting.proxyUrl ?? I18n.of(context).proxy_address_system,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editProxyUrl,
          ),
          ListTile(
            title: Text(I18n.of(context).ech_lookup_url),
            subtitle: Text(
              userSetting.echLookupUrl ??
                  PixezNetworkSettings.defaultEchLookupUrl,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.edit_outlined),
            onTap: _editEchLookupUrl,
          ),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_oauth,
            groupValue: userSetting.oauthNetworkMode,
            onChanged: userSetting.setOAuthNetworkMode,
          ),
          Divider(height: 1),
          _buildModeGroup(
            context,
            title: I18n.of(context).network_mode_api_service,
            groupValue: userSetting.networkMode,
            onChanged: userSetting.setNetworkMode,
          ),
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

        return AlertDialog(
          title: Text(labels.proxy_address),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.proxy_address_description),
              const SizedBox(height: 8),
              TextFormField(
                key: fieldKey,
                initialValue: userSetting.proxyUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: 'http://127.0.0.1:7890',
                ),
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
            TextButton(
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
      await userSetting.setProxyUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${labels.proxy_address} · ${labels.failed}')),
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

        return AlertDialog(
          title: Text(labels.ech_lookup_url),
          scrollable: true,
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(labels.ech_lookup_url_description),
              const SizedBox(height: 8),
              TextFormField(
                key: fieldKey,
                initialValue: userSetting.echLookupUrl,
                autofocus: true,
                autocorrect: false,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(
                  hintText: PixezNetworkSettings.defaultEchLookupUrl,
                ),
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
            TextButton(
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
      await userSetting.setEchLookupUrl(value);
    } catch (_) {
      if (!mounted) return;
      final labels = I18n.of(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('${labels.ech_lookup_url} · ${labels.failed}')),
      );
    }
  }

  Widget _buildModeGroup(
    BuildContext context, {
    required String title,
    required NetworkMode groupValue,
    required Future Function(NetworkMode value) onChanged,
  }) {
    return Column(
      children: [
        ListTile(title: Text(title)),
        RadioGroup<NetworkMode>(
          groupValue: groupValue,
          onChanged: (value) async {
            if (value == null || value == groupValue) return;
            await onChanged(value);
          },
          child: Column(
            children: NetworkMode.selectableValues.map((mode) {
              return RadioListTile<NetworkMode>(
                value: mode,
                title: Text(_networkModeTitle(context, mode)),
                subtitle: Text(_networkModeMessage(context, mode)),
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
