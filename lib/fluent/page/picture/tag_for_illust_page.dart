import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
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
    return ContentDialog(
      title: Row(
        children: [
          ToggleSwitch(
            onChanged: (bool value) {
              store.setRestrict(value);
            },
            checked: state.restrict == "public",
          ),
          Padding(
            padding: EdgeInsets.only(left: 16.0),
            child: Text(
              (state.restrict == "public"
                  ? I18n.of(context).public
                  : I18n.of(context).private),
            ),
          ),
          Text(I18n.of(context).bookmark),
        ],
      ),
      content: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.0),
        child: Column(
          children: <Widget>[
            TextBox(
              controller: textEditingController,
              suffix: IconButton(
                icon: Icon(FluentIcons.add),
                onPressed: () {
                  final value = textEditingController.value.text.trim();
                  if (value.isNotEmpty)
                    store.insert(TagsR(isRegistered: true, name: value));
                  textEditingController.clear();
                },
              ),
            ),
            state.checkList.length == 0
                ? Padding(
                    padding: EdgeInsets.only(top: 16.0),
                    child: Center(child: ProgressRing()),
                  )
                : Expanded(
                    child: state.errorMessage == null
                        ? ListView.builder(
                            padding: EdgeInsets.all(2.0).copyWith(top: 8.0),
                            itemCount: state.checkList.length,
                            itemBuilder: (BuildContext context, int index) {
                              return Padding(
                                padding: EdgeInsets.only(bottom: 8.0),
                                child: Checkbox(
                                  onChanged: (bool? value) {
                                    store.check(index, value!);
                                  },
                                  content: Text(state.tags[index].name),
                                  checked: state.checkList[index],
                                ),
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
                                      style: FluentTheme.of(context)
                                          .typography
                                          .title,
                                    ),
                                  ),
                                  HyperlinkButton(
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
      ),
      actions: [
        FilledButton(child: Text(I18n.of(context).ok), onPressed: confirm),
        Button(
          child: Text(I18n.of(context).cancel),
          onPressed: Navigator.of(context).pop,
        ),
      ],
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
