import 'package:material_ui/material_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/models/user_preview.dart';
import 'package:pixez/page/hello/recom/recom_user_page.dart';
import 'package:pixez/page/hello/recom/recom_user_store.dart';

class RecomUserRoad extends ConsumerStatefulWidget {
  const RecomUserRoad({Key? key}) : super(key: key);

  @override
  _RecomUserRoadState createState() => _RecomUserRoadState();
}

class _RecomUserRoadState extends ConsumerState<RecomUserRoad> {
  @override
  void initState() {
    ref.read(recomUserStoreProvider.notifier).fetch();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    final users = ref.watch(recomUserStoreProvider.select((s) => s.users));
    return InkWell(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) {
              return const RecomUserPage();
            },
          ),
        );
      },
      child: Container(
        height: 60,
        margin: EdgeInsets.only(left: 20),
        child: Row(
          children: [
            Expanded(
              child: Container(
                height: 40,
                margin: EdgeInsets.only(left: 8.0),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(16.0),
                    topLeft: Radius.circular(16.0),
                  ),
                  color: Colors.transparent,
                ),
                child: users.isNotEmpty
                    ? ListView.builder(
                        itemCount: users.length,
                        scrollDirection: Axis.horizontal,
                        itemBuilder: (context, index) {
                          return _buildUserList(users[index]);
                        },
                      )
                    : Container(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Padding _buildUserList(UserPreviews data) {
    return Padding(
      padding: const EdgeInsets.all(1.0),
      child: SizedBox(
        height: 40,
        width: 40,
        child: CircleAvatar(
          backgroundImage: PixivProvider.url(
            data.user.profileImageUrls.medium,
            preUrl: data.user.profileImageUrls.medium,
          ),
          radius: 100.0,
        ),
      ),
    );
  }
}
