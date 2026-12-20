import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/client_popular_sort.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/page/novel/search/novel_search_page.dart';
import 'package:pixez/store/account_store.dart';
import 'package:pixez/store/user_setting.dart';

enum SearchDatePreset { none, day1, week1, month1, month6, year1, custom }

class NovelResultList extends ConsumerStatefulWidget {
  final String word;

  const NovelResultList({Key? key, required this.word}) : super(key: key);

  @override
  _NovelResultListState createState() => _NovelResultListState();
}

class _NovelResultListState extends ConsumerState<NovelResultList> {
  late FutureGet _novelLoader;

  @override
  void initState() {
    futureGet = ApiForceSource(
      futureGet: (bool e) => apiClient.getSearchNovel(widget.word),
    );
    // Stable identity across rebuilds (window resizes): NovelLightingList
    // rebinds — restarting the scan — only when this closure is replaced,
    // which happens exactly on _changeQueryParams (an applied filter change).
    _novelLoader = () => futureGet.fetch(false);
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              InkWell(
                onTap: () {
                  Leader.push(
                    context,
                    NovelSearchPage(initialQuery: widget.word),
                  );
                },
                child: Container(
                  width: MediaQuery.of(context).size.width * 2 / 3,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(left: 16.0),
                      child: Text(widget.word, textAlign: TextAlign.center),
                    ),
                  ),
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: Row(
                  children: [
                    _buildDateRangeButton(),
                    _buildStar(),
                    IconButton(
                      icon: Icon(Icons.filter_alt_outlined),
                      onPressed: () {
                        _buildShowBottomSheet(context);
                        // _showMaterialBottom();
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
          Expanded(
            child: NovelLightingList(
              futureGet: _novelLoader,
              clientSort: clientSortSpecFor(
                selectSort,
                ref.read(userSettingProvider).popularScanTargetCount,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<int> starNum = [
    0,
    100,
    250,
    500,
    1000,
    5000,
    7500,
    10000,
    20000,
    30000,
    50000,
    100000,
  ];

  final sort = ["date_desc", "date_asc", "popular_desc", clientViewSortKey];
  static List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "text",
    "keyword",
  ];
  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int selectStarNum = 0;

  String _getDatePresetLabel(BuildContext context, SearchDatePreset preset) {
    return switch (preset) {
      SearchDatePreset.none => I18n.of(context).date_preset_none,
      SearchDatePreset.day1 => I18n.of(context).date_preset_1day,
      SearchDatePreset.week1 => I18n.of(context).date_preset_1week,
      SearchDatePreset.month1 => I18n.of(context).date_preset_1month,
      SearchDatePreset.month6 => I18n.of(context).date_preset_6months,
      SearchDatePreset.year1 => I18n.of(context).date_preset_1year,
      SearchDatePreset.custom => I18n.of(context).date_preset_custom,
    };
  }

  Widget _buildDateRangeButton() {
    return PopupMenuButton<SearchDatePreset>(
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Icon(
          Icons.date_range,
          color: _dateTimeRange != null
              ? Theme.of(context).colorScheme.primary
              : null,
        ),
      ),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.0)),
      ),
      onSelected: (preset) {
        if (preset == SearchDatePreset.custom) {
          _buildShowDateRange(context);
          return;
        }
        final now = DateTime.now();
        setState(() {
          _dateTimeRange = switch (preset) {
            SearchDatePreset.none => null,
            SearchDatePreset.day1 => DateTimeRange(
              start: now.subtract(const Duration(days: 1)),
              end: now,
            ),
            SearchDatePreset.week1 => DateTimeRange(
              start: now.subtract(const Duration(days: 7)),
              end: now,
            ),
            SearchDatePreset.month1 => DateTimeRange(
              start: now.subtract(const Duration(days: 30)),
              end: now,
            ),
            SearchDatePreset.month6 => DateTimeRange(
              start: now.subtract(const Duration(days: 180)),
              end: now,
            ),
            SearchDatePreset.year1 => DateTimeRange(
              start: now.subtract(const Duration(days: 365)),
              end: now,
            ),
            SearchDatePreset.custom => _dateTimeRange,
          };
        });
        _changeQueryParams();
      },
      itemBuilder: (context) {
        return SearchDatePreset.values.map((preset) {
          return PopupMenuItem<SearchDatePreset>(
            value: preset,
            child: Text(_getDatePresetLabel(context, preset)),
          );
        }).toList();
      },
    );
  }

  DateTimeRange? _dateTimeRange;

  Future _buildShowDateRange(BuildContext context) async {
    DateTimeRange? dateTimeRange = await showDateRangePicker(
      context: context,
      initialDateRange: _dateTimeRange,
      firstDate: DateTime.fromMillisecondsSinceEpoch(
        DateTime.now().millisecondsSinceEpoch - (24 * 60 * 60 * 365 * 1000 * 8),
      ),
      lastDate: DateTime.now(),
    );
    if (dateTimeRange != null) {
      _dateTimeRange = dateTimeRange;
      setState(() {
        _changeQueryParams();
      });
    }
  }

  late ApiForceSource futureGet;
  var _starValue = 0;

  _changeQueryParams() {
    if (_starValue == 0)
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchNovel(
          widget.word,
          search_target: searchTarget,
          sort: apiSortParam(selectSort),
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
        ),
      );
    else
      futureGet = ApiForceSource(
        futureGet: (bool e) => apiClient.getSearchNovel(
          '${widget.word} ${_starValue}users入り',
          search_target: searchTarget,
          sort: apiSortParam(selectSort),
          start_date: _dateTimeRange?.start,
          end_date: _dateTimeRange?.end,
        ),
      );
    // Replace the loader identity so the list rebinds (and rescans) exactly
    // when a new query is applied.
    _novelLoader = () => futureGet.fetch(false);
  }

  void _buildShowBottomSheet(BuildContext context) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8.0)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (_, setS) {
            return SafeArea(
              child: Container(
                width: MediaQuery.of(context).size.width,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        TextButton(
                          onPressed: () {},
                          child: Text(
                            I18n.of(context).filter,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: () {
                            setState(() {
                              _changeQueryParams();
                            });
                            Navigator.of(context).pop();
                          },
                          child: Text(
                            I18n.of(context).apply,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.secondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl(
                          groupValue: search_target.indexOf(searchTarget),
                          children: <int, Widget>{
                            0: Text(
                              I18n.of(context).partial_match_for_tag,
                              maxLines: 1,
                            ),
                            1: Text(
                              I18n.of(context).exact_match_for_tag,
                              maxLines: 1,
                            ),
                            2: Text(I18n.of(context).text, maxLines: 1),
                            3: Text(I18n.of(context).key_word, maxLines: 1),
                          },
                          onValueChanged: (int? index) {
                            setS(() {
                              searchTarget = search_target[index!];
                            });
                          },
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: SizedBox(
                        width: double.infinity,
                        child: CupertinoSlidingSegmentedControl(
                          groupValue: selectSort == clientBookmarkSortKey
                              ? 2
                              : sort.indexOf(selectSort),
                          children: <int, Widget>{
                            0: Text(I18n.of(context).date_desc, maxLines: 1),
                            1: Text(I18n.of(context).date_asc, maxLines: 1),
                            2: Text(I18n.of(context).popular_desc, maxLines: 1),
                            3: Text(I18n.of(context).view_desc, maxLines: 1),
                          },
                          onValueChanged: (int? index) {
                            final account = ref.read(accountStoreProvider).now;
                            if (index == 2 &&
                                account != null &&
                                account.isPremium == 0) {
                              // Free account: client-side bookmark ranking
                              // instead of a premium nag.
                              setS(() {
                                selectSort = clientBookmarkSortKey;
                              });
                              return;
                            }
                            setS(() {
                              selectSort = sort[index!];
                            });
                          },
                        ),
                      ),
                    ),
                    Container(height: 16),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStar() {
    return PopupMenuButton(
      initialValue: _starValue,
      child: Icon(Icons.sort),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16.0)),
      ),
      itemBuilder: (context) {
        return starNum.map((int value) {
          if (value > 0) {
            return PopupMenuItem(
              value: value,
              child: Text("${value} users入り"),
              onTap: () {
                setState(() {
                  _starValue = value;
                  _changeQueryParams();
                });
              },
            );
          } else {
            return PopupMenuItem(
              value: value,
              child: Text("Default"),
              onTap: () {
                setState(() {
                  _starValue = value;
                  _changeQueryParams();
                });
              },
            );
          }
        }).toList();
      },
    );
  }
}
