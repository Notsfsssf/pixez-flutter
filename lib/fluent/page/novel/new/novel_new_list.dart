import 'package:fluent_ui/fluent_ui.dart';
import 'package:pixez/fluent/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';

class NovelNewList extends StatefulWidget {
  const NovelNewList({super.key});

  @override
  State<NovelNewList> createState() => _NovelNewListState();
}

class _NovelNewListState extends State<NovelNewList> {
  late FutureGet futureGet;
  String _restrict = 'public';
  final FlyoutController _flyoutController = FlyoutController();

  @override
  void initState() {
    futureGet = () => apiClient.getNovelFollow(_restrict);
    super.initState();
  }

  @override
  void dispose() {
    _flyoutController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Align(
          alignment: Alignment.centerRight,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 4.0),
            child: FlyoutTarget(
              controller: _flyoutController,
              child: IconButton(
                icon: const Icon(FluentIcons.list),
                onPressed: () {
                  _flyoutController.showFlyout(
                    builder: (context) => MenuFlyout(
                      items: [
                        MenuFlyoutItem(
                          text: Text(I18n.of(context).public),
                          onPressed: () {
                            setState(() {
                              _restrict = 'public';
                              futureGet = () =>
                                  apiClient.getNovelFollow('public');
                            });
                          },
                        ),
                        MenuFlyoutItem(
                          text: Text(I18n.of(context).private),
                          onPressed: () {
                            setState(() {
                              _restrict = 'private';
                              futureGet = () =>
                                  apiClient.getNovelFollow('private');
                            });
                          },
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Expanded(child: NovelLightingList(futureGet: futureGet)),
      ],
    );
  }
}
