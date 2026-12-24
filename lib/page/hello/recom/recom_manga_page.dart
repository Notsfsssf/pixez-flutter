import 'package:easy_refresh/easy_refresh.dart';
import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';

class RecomMangaPage extends ConsumerStatefulWidget {
  const RecomMangaPage({Key? key}) : super(key: key);

  @override
  ConsumerState<RecomMangaPage> createState() => _RecomMangaPageState();
}

class _RecomMangaPageState extends ConsumerState<RecomMangaPage> {
  late final String _tag = '${identityHashCode(this)}';
  EasyRefreshController controller = EasyRefreshController(
    controlFinishLoad: true,
    controlFinishRefresh: true,
  );

  LightingStore get _store => ref.read(lightingStoreProvider(_tag).notifier);

  LightingState get _state => ref.watch(lightingStoreProvider(_tag));

  @override
  void initState() {
    final notifier = ref.read(lightingStoreProvider(_tag).notifier);
    notifier.easyRefreshController = controller;
    notifier.bind(ApiSource(futureGet: () => apiClient.getMangaRecommend()));
    super.initState();
  }

  @override
  void dispose() {
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Manga")),
      extendBody: true,
      extendBodyBehindAppBar: true,
      body: EasyRefresh(
        controller: controller,
        onLoad: () {
          _store.fetchNext();
        },
        onRefresh: () {
          _store.fetch();
        },
        child: Container(
          child: _state.iStores.isEmpty
              ? Container()
              : ListView.builder(
                  itemBuilder: (context, index) {
                    final illust = _state.iStores[index];
                    return Card(
                      child: InkWell(
                        onTap: () {
                          Leader.push(
                            context,
                            IllustLightingPage(id: illust.id),
                          );
                        },
                        child: PixivImage(illust.imageUrls.medium),
                      ),
                    );
                  },
                  itemCount: _state.iStores.length,
                ),
        ),
      ),
    );
  }
}
