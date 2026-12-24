import 'package:dio/dio.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pixez/er/hoster.dart';
import 'package:pixez/er/pixiv_image_source.dart';
import 'package:pixez/fluent/component/pixiv_image.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/network/network_mode.dart';
import 'package:pixez/page/splash/splash_store.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

class NetworkSettingPage extends ConsumerStatefulWidget {
  @override
  _NetworkSettingPageState createState() => _NetworkSettingPageState();
}

class _NetworkSettingPageState extends ConsumerState<NetworkSettingPage> {
  int apiStatus = 0;
  int imgStatus = 0;
  String message = "";
  late String host;
  late TextEditingController editingController;

  @override
  void initState() {
    super.initState();
    host = "210.140.139.137";
    editingController = new TextEditingController();
    editingController.addListener(() {
      host = editingController.text.toString();
    });
    initNetCheck();
  }

  initNetCheck() async {
    _apiCheck();
    _imgCheck();
  }

  _apiCheck() async {
    try {
      await apiClient.walkthroughIllusts();
      setState(() {
        apiStatus = 1;
      });
    } catch (e) {
      setState(() {
        apiStatus = 2;
      });
    }
  }

  _imgCheck() async {
    try {
      String url =
          "https://i.pximg.net/c/360x360_70/img-master/img/2016/04/29/03/33/27/56585648_p0_square1200.jpg";
      var dio = Dio(BaseOptions(headers: Hoster.header(url: url)));
      String trueUrl = PixivImageSource.resolve(
        url,
        networkMode: NetworkMode.compat,
        pictureSource: host,
      );
      dio.httpClientAdapter = await ApiClient.createCompatibleClient();
      await dio.download(
        trueUrl,
        (await getTemporaryDirectory()).path + "/s.png",
        onReceiveProgress: (min, max) {
          throw ok();
        },
        deleteOnError: true,
      );
    } catch (e) {
      if (e is ok) {
        setState(() {
          apiStatus = 1;
        });
      } else
        setState(() {
          message = e.toString();
          apiStatus = 2;
        });
    }
  }

  @override
  Widget build(BuildContext context) {
    final splashStore = ref.watch(splashStoreProvider);
    return ContentDialog(
      title: Text("网络诊断"),
      content: ListView(
        children: [
          ListTile(
            title: Text("app-api.pixiv.net"),
            subtitle: Text("Host:" + ApiClient.BASE_API_URL_HOST),
            trailing: _buildCheckIcon(apiStatus),
          ),
          ListTile(
            title: Text(ImageHost),
            subtitle: Text("Host:" + splashStore.host),
            trailing: _buildCheckIcon(imgStatus),
          ),
          TextBox(controller: editingController),
          HyperlinkButton(
            onPressed: () {
              host = editingController.text;
              _imgCheck();
            },
            child: Text("apply"),
          ),
          Text(message),
        ],
      ),
      actions: [
        FilledButton(
          child: Text(I18n.of(context).ok),
          onPressed: Navigator.of(context).pop,
        ),
      ],
    );
  }

  Widget _buildCheckIcon(int status) {
    if (status == 0) {
      return ProgressRing();
    } else if (status == 1) {
      return Icon(FluentIcons.check_mark);
    } else {
      return Icon(FluentIcons.error);
    }
  }
}

class ok {}
