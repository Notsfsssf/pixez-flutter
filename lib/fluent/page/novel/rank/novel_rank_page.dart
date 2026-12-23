import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/fluent/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/user_setting.dart';

class NovelRankPage extends ConsumerStatefulWidget {
  @override
  _NovelRankPageState createState() => _NovelRankPageState();
}

class _NovelRankPageState extends ConsumerState<NovelRankPage>
    with AutomaticKeepAliveClientMixin {
  final modeList = [
    "day",
    "day_male",
    "day_female",
    "week",
    "week_ai",
    "week_ai_r18",
    "day_r18",
    "week_r18",
    "week_r18g",
  ];
  late FutureGet futureGet;
  int _selectedIndex = 0;

  @override
  void initState() {
    futureGet = () {
      return apiClient.getNovelRanking(modeList.first, null);
    };
    super.initState();
  }

  String? toRequestDate(DateTime dateTime) {
    return "${dateTime.year}-${dateTime.month}-${dateTime.day}";
  }

  String? dateTime;
  DateTime nowDateTime = DateTime.now();

  @override
  Widget build(BuildContext context) {
    super.build(context);
    List<String> w = I18n.of(context).novel_mode_list.split(" ");
    return NavigationView(
      pane: NavigationPane(
        displayMode: PaneDisplayMode.top,
        selected: _selectedIndex,
        onChanged: (index) {
          setState(() => _selectedIndex = index);
        },
        items: [
          for (var i = 0; i < modeList.length; i++)
            PaneItem(
              icon: const Icon(FluentIcons.trophy),
              title: Text(i < w.length ? w[i] : modeList[i]),
              body: NovelLightingList(
                futureGet: () => apiClient.getNovelRanking(modeList[i], dateTime),
              ),
            ),
        ],
        footerItems: [
          PaneItemWidgetAdapter(
            child: CalendarDatePicker(
              initialStart: nowDateTime,
              onSelectionChanged: (value) {
                if (value.selectedDates.isEmpty) return;
                final date = value.selectedDates[0];
                if (mounted) {
                  setState(() {
                    nowDateTime = date;
                    dateTime = toRequestDate(date);
                  });
                }
              },
              locale: ref.watch(userSettingProvider.select((s) => s.locale)),
              minDate: DateTime(2007, 8),
              maxDate: DateTime.now(),
            ),
          ),
        ],
      ),
    );
  }

  @override
  bool get wantKeepAlive => true;
}
