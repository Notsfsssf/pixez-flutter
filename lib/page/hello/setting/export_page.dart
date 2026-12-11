import 'dart:convert';
import 'dart:typed_data';

import 'package:bot_toast/bot_toast.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/file_service_plugin.dart';
import 'package:pixez/models/tags.dart';
import 'package:pixez/store/tag_history_store.dart';

class ExportPage extends ConsumerStatefulWidget {
  const ExportPage({super.key});

  @override
  ConsumerState<ExportPage> createState() => _ExportPageState();
}

class _ExportPageState extends ConsumerState<ExportPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(),
      body: ListView(
        children: [
          ListTile(
            title: Text("Export tag history"),
            onTap: () async {
              final tags = ref.read(tagHistoryStoreProvider).tags;
              List<TagsPersist> tagsPersist = tags.toList();
              String json = jsonEncode(tagsPersist);
              final data = Uint8List.fromList(json.codeUnits);
              await FileServicePlugin.saveBytesAs(
                data: data,
                fileName: 'export_tag_history.json',
                mimeType: 'application/json',
              );
            },
          ),
          ListTile(
            title: Text("Import tag history"),
            onTap: () async {
              Uint8List uint8list = Uint8List(10);
              String json = String.fromCharCodes(uint8list);
              List<TagsPersist> tagsPersist = jsonDecode(json);
              for (var element in tagsPersist) {
                await ref
                    .read(tagHistoryStoreProvider.notifier)
                    .insert(element);
              }
              BotToast.showText(text: "Ok");
            },
          ),
        ],
      ),
    );
  }
}
