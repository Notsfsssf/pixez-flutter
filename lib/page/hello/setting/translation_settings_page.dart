import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../../translation/translation_service.dart';

class TranslationSettingsPage extends StatefulWidget {
  const TranslationSettingsPage({super.key});

  @override
  State<TranslationSettingsPage> createState() =>
      _TranslationSettingsPageState();
}

class _TranslationSettingsPageState extends State<TranslationSettingsPage> {
  Future<TranslationSettings> _settings = TranslationSettings.load();

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('阅读翻译')),
    body: FutureBuilder(
      future: _settings,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Center(
            child: TextButton(
              onPressed: () =>
                  setState(() => _settings = TranslationSettings.load()),
              child: const Text('无法读取翻译设置，点此重试'),
            ),
          );
        }
        if (snapshot.data case final settings?)
          return _TranslationForm(settings);
        return const Center(child: CircularProgressIndicator());
      },
    ),
  );
}

class _TranslationForm extends StatefulWidget {
  const _TranslationForm(this.settings);

  final TranslationSettings settings;

  @override
  State<_TranslationForm> createState() => _TranslationFormState();
}

class _TranslationFormState extends State<_TranslationForm> {
  late final _textKey = TextEditingController(text: widget.settings.textKey);
  late final _textAppId = TextEditingController(
    text: widget.settings.textAppId,
  );
  late final _imageAppId = TextEditingController(
    text: widget.settings.imageAppId,
  );
  late final _imageKey = TextEditingController(text: widget.settings.imageKey);
  late NovelTranslator _provider = widget.settings.novelProvider;
  late final _providerKeys = {
    for (final p in NovelTranslator.values.where(
      (p) => p != NovelTranslator.niuTrans,
    ))
      p: TextEditingController(text: widget.settings.providerKeys[p]),
  };
  late final _region = TextEditingController(text: widget.settings.azureRegion);
  late NiuTextApi _textApi = widget.settings.textApi;
  late bool _autoNovel = widget.settings.autoNovel;
  late bool _autoManga = widget.settings.autoManga;
  bool _saving = false;
  CancelToken? _test;
  String? _status;

  bool get _busy => _saving || _test != null;

  TranslationSettings get _current => TranslationSettings(
    novelProvider: _provider,
    providerKeys: {
      for (final entry in _providerKeys.entries)
        entry.key: entry.value.text.trim(),
    },
    azureRegion: _region.text.trim(),
    textKey: _textKey.text.trim(),
    textApi: _textApi,
    textAppId: _textApi == NiuTextApi.flash ? _textAppId.text.trim() : '',
    imageAppId: _imageAppId.text.trim(),
    imageKey: _imageKey.text.trim(),
    autoNovel: _autoNovel,
    autoManga: _autoManga,
  );

  @override
  void dispose() {
    _test?.cancel();
    _region.dispose();
    for (final controller in _providerKeys.values) {
      controller.dispose();
    }
    _textKey.dispose();
    _textAppId.dispose();
    _imageAppId.dispose();
    _imageKey.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final settings = _current;
    if ((_autoNovel ||
            settings.selectedTextKey.isNotEmpty ||
            (_provider == NovelTranslator.niuTrans &&
                _textApi == NiuTextApi.flash &&
                settings.textAppId.isNotEmpty)) &&
        !settings.configured(TranslationKind.novel)) {
      setState(() => _status = '请补全所选文本接口的凭据');
      return;
    }
    if ((_autoManga ||
            settings.imageAppId.isNotEmpty ||
            settings.imageKey.isNotEmpty) &&
        !settings.configured(TranslationKind.manga)) {
      setState(() => _status = '请补全图片翻译 App ID 和 API Key');
      return;
    }
    setState(() => _saving = true);
    try {
      await settings.save();
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _status = '无法保存翻译设置，请重试';
        });
      }
    }
  }

  Future<void> _testText() async {
    final settings = _current;
    if (!settings.configured(TranslationKind.novel)) {
      setState(() => _status = '请补全所选文本接口的凭据');
      return;
    }
    final token = CancelToken();
    setState(() {
      _test = token;
      _status = '正在翻译测试句「こんにちは。」';
    });
    String status;
    try {
      final result = await TranslationService.instance.testText(
        settings,
        token,
      );
      status = '连接成功 · $result';
    } on TranslationFailure catch (failure) {
      status = failure.message;
    } catch (_) {
      status = '无法完成文本翻译测试，请检查网络';
    }
    if (mounted) {
      setState(() {
        _test = null;
        _status = status;
      });
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(16),
    children: [
      const Text('翻译时，日文正文会发送给所选服务商，当前漫画页会发送给小牛图片翻译。目标语言为简体中文，费用按服务商的账户规则计算。'),
      const SizedBox(height: 16),
      DropdownButtonFormField<NovelTranslator>(
        key: const ValueKey('novel-provider'),
        initialValue: _provider,
        decoration: const InputDecoration(labelText: '小说翻译服务'),
        items: [
          for (final p in NovelTranslator.values)
            DropdownMenuItem(value: p, child: Text(p.label)),
        ],
        onChanged: _busy
            ? null
            : (p) => setState(() {
                _provider = p!;
                _status = null;
              }),
      ),
      if (_provider == NovelTranslator.niuTrans) ...[
        DropdownButtonFormField<NiuTextApi>(
          initialValue: _textApi,
          decoration: const InputDecoration(labelText: '小说文本接口'),
          items: const [
            DropdownMenuItem(value: NiuTextApi.pro, child: Text('AI 大模型 Pro')),
            DropdownMenuItem(
              value: NiuTextApi.flash,
              child: Text('Flash（需文本 App ID）'),
            ),
            DropdownMenuItem(value: NiuTextApi.legacy, child: Text('旧版文本 API')),
          ],
          onChanged: _busy
              ? null
              : (api) => setState(() {
                  _textApi = api!;
                  _status = null;
                }),
        ),
        if (_textApi == NiuTextApi.flash) _field(_textAppId, '文本翻译 App ID'),
        _field(_textKey, '文本翻译 API Key', secret: true),
      ] else
        _field(
          _providerKeys[_provider]!,
          '${_provider.label} API Key',
          secret: true,
        ),
      if (_provider == NovelTranslator.azure)
        _field(_region, 'Azure 区域（全局资源可留空）'),
      TextButton(
        onPressed: _busy ? null : _testText,
        child: const Text('测试文本接口'),
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('打开小说时自动翻译'),
        value: _autoNovel,
        onChanged: _busy ? null : (value) => setState(() => _autoNovel = value),
      ),
      const Divider(),
      _field(_imageAppId, '小牛图片翻译 App ID'),
      _field(_imageKey, '图片翻译 API Key', secret: true),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('打开漫画时自动翻译'),
        value: _autoManga,
        onChanged: _busy ? null : (value) => setState(() => _autoManga = value),
      ),
      if (_status case final status?)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(status),
        ),
      FilledButton(onPressed: _busy ? null : _save, child: const Text('保存')),
    ],
  );

  Widget _field(
    TextEditingController controller,
    String label, {
    bool secret = false,
  }) => TextField(
    controller: controller,
    enabled: !_busy,
    obscureText: secret,
    autocorrect: false,
    enableSuggestions: false,
    decoration: InputDecoration(labelText: label),
  );
}
