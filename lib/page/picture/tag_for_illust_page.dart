import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/models/bookmark_detail.dart';
import 'package:pixez/page/picture/tag_for_illust_store.dart';

class TagForIllustPage extends ConsumerStatefulWidget {
  final int id;

  const TagForIllustPage({Key? key, required this.id}) : super(key: key);

  @override
  ConsumerState<TagForIllustPage> createState() => _TagForIllustPageState();
}

class _TagForIllustPageState extends ConsumerState<TagForIllustPage> {
  final TextEditingController textEditingController = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(
      () => ref.read(tagForIllustStoreProvider(widget.id).notifier).fetch(),
    );
  }

  @override
  void dispose() {
    textEditingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(tagForIllustStoreProvider(widget.id));
    final store = ref.read(tagForIllustStoreProvider(widget.id).notifier);
    return Container(
      child: Column(
        children: <Widget>[
          AppBar(
            title: Text(
              (state.restrict == "public"
                      ? I18n.of(context).public
                      : I18n.of(context).private) +
                  I18n.of(context).bookmark,
            ),
            actions: [
              IconButton(
                icon: Icon(Icons.check_box),
                onPressed: () {
                  store.checkAll();
                },
              ),
              Switch(
                onChanged: (bool value) {
                  store.setRestrict(value);
                },
                value: state.restrict == "public",
              ),
              // 确认图标
              IconButton(
                icon: Icon(Icons.check),
                onPressed: () {
                  confirm();
                },
              ),
            ],
          ),
          Padding(
            padding: EdgeInsets.all(8.0),
            child: TextField(
              controller: textEditingController,
              decoration: InputDecoration(
                suffixIcon: IconButton(
                  icon: Icon(Icons.add),
                  onPressed: () {
                    final value = textEditingController.value.text.trim();
                    if (value.isNotEmpty)
                      store.insert(TagsR(isRegistered: true, name: value));
                    textEditingController.clear();
                  },
                ),
              ),
            ),
          ),
          Expanded(
            child: state.errorMessage == null
                ? ListView.builder(
                    padding: EdgeInsets.all(2.0).copyWith(
                      bottom:
                          (MediaQuery.maybeOf(context)?.padding.bottom ?? 0.0) +
                          2.0,
                    ),
                    itemCount: state.checkList.length,
                    itemBuilder: (BuildContext context, int index) {
                      return Row(
                        children: [
                          Expanded(
                            child: InkWell(
                              onTap: () {
                                store.check(index, !state.checkList[index]);
                              },
                              child: Padding(
                                padding: const EdgeInsets.all(8.0),
                                child: Text(state.tags[index].name),
                              ),
                            ),
                          ),
                          Checkbox(
                            onChanged: (bool? value) {
                              store.check(index, value!);
                            },
                            activeColor: Theme.of(context)
                                .colorScheme
                                .secondary,
                            value: state.checkList[index],
                          ),
                        ],
                      );
                    },
                  )
                : Container(
                    child: Container(
                      child: Column(
                        mainAxisSize: MainAxisSize.max,
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: <Widget>[
                          Container(height: 50),
                          Padding(
                            padding: const EdgeInsets.all(8.0),
                            child: Text(
                              ':(',
                              style: Theme.of(context).textTheme.headlineMedium,
                            ),
                          ),
                          TextButton(
                            onPressed: () {
                              store.fetch();
                            },
                            child: Text(I18n.of(context).retry),
                          ),
                          Padding(
                            padding: const EdgeInsets.all(16.0),
                            child: Text('${state.errorMessage}'),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  confirm() async {
    final state = ref.read(tagForIllustStoreProvider(widget.id));
    final tags = state.tags;
    List<String>? tempTags = [];
    for (int i = 0; i < tags.length; i++) {
      if (tags[i].isRegistered) {
        tempTags.add(tags[i].name);
      }
    }
    if (tempTags.length == 0) tempTags = null;
    Navigator.of(context).pop({"restrict": state.restrict, "tags": tempTags});
  }
}
