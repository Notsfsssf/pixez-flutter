import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/fluent/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/network/api_client.dart';

class NovelWorkPage extends StatefulWidget {
  final int id;

  const NovelWorkPage({Key? key, required this.id}) : super(key: key);

  @override
  State<NovelWorkPage> createState() => _NovelWorkPageState();
}

class _NovelWorkPageState extends State<NovelWorkPage> {
  @override
  Widget build(BuildContext context) {
    return NovelLightingList(
      futureGet: () => apiClient.getUserNovels(widget.id),
    );
  }
}
