import 'package:bot_toast/bot_toast.dart';
import 'package:fluent_ui/fluent_ui.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/fluent/page/novel/component/novel_lighting_list.dart';
import 'package:pixez/fluent/page/novel/search/novel_search_page.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/lighting/lighting_store.dart';
import 'package:pixez/network/api_client.dart';
import 'package:pixez/store/account_store.dart';

enum SearchDatePreset { none, day1, week1, month1, month6, year1, custom }

class NovelResultList extends ConsumerStatefulWidget {
  final String word;

  const NovelResultList({Key? key, required this.word}) : super(key: key);

  @override
  ConsumerState<NovelResultList> createState() => _NovelResultListState();
}

class _NovelResultListState extends ConsumerState<NovelResultList> {
  static const List<int> starNum = [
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

  static const List<String> sort = ["date_desc", "date_asc", "popular_desc"];
  static const List<String> search_target = [
    "partial_match_for_tags",
    "exact_match_for_tags",
    "text",
    "keyword",
  ];

  String searchTarget = search_target[0];
  String selectSort = "date_desc";
  int _starValue = 0;
  DateTime? _startDate;
  DateTime? _endDate;
  late ApiForceSource futureGet;

  @override
  void initState() {
    super.initState();
    futureGet = ApiForceSource(
      futureGet: (bool e) => apiClient.getSearchNovel(widget.word),
    );
  }

  void _changeQueryParams() {
    final query = _starValue == 0
        ? widget.word
        : '${widget.word} ${_starValue}users入り';
    futureGet = ApiForceSource(
      futureGet: (bool e) => apiClient.getSearchNovel(
        query,
        search_target: searchTarget,
        sort: selectSort,
        start_date: _startDate,
        end_date: _endDate,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: HoverButton(
                  onPressed: () {
                    Leader.push(
                      context,
                      NovelSearchPage(initialQuery: widget.word),
                    );
                  },
                  builder: (context, states) => Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4.0,
                      vertical: 6.0,
                    ),
                    child: Text(
                      widget.word,
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ),
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDateRangeButton(context),
                  const SizedBox(width: 4),
                  _buildStar(context),
                  const SizedBox(width: 4),
                  IconButton(
                    icon: const Icon(FluentIcons.filter),
                    onPressed: () => _showFilterDialog(context),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: NovelLightingList(futureGet: () => futureGet.fetch(false)),
        ),
      ],
    );
  }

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

  Widget _buildDateRangeButton(BuildContext context) {
    final theme = FluentTheme.of(context);
    final hasRange = _startDate != null || _endDate != null;
    return DropDownButton(
      leading: Icon(
        FluentIcons.calendar,
        color: hasRange ? theme.accentColor : null,
      ),
      items: SearchDatePreset.values.map((preset) {
        return MenuFlyoutItem(
          text: Text(_getDatePresetLabel(context, preset)),
          onPressed: () {
            if (preset == SearchDatePreset.custom) {
              _showCustomDateRangeDialog(context);
              return;
            }
            final now = DateTime.now();
            setState(() {
              switch (preset) {
                case SearchDatePreset.none:
                  _startDate = null;
                  _endDate = null;
                case SearchDatePreset.day1:
                  _startDate = now.subtract(const Duration(days: 1));
                  _endDate = now;
                case SearchDatePreset.week1:
                  _startDate = now.subtract(const Duration(days: 7));
                  _endDate = now;
                case SearchDatePreset.month1:
                  _startDate = now.subtract(const Duration(days: 30));
                  _endDate = now;
                case SearchDatePreset.month6:
                  _startDate = now.subtract(const Duration(days: 180));
                  _endDate = now;
                case SearchDatePreset.year1:
                  _startDate = now.subtract(const Duration(days: 365));
                  _endDate = now;
                case SearchDatePreset.custom:
                  break;
              }
              _changeQueryParams();
            });
          },
        );
      }).toList(),
    );
  }

  Future<void> _showCustomDateRangeDialog(BuildContext context) async {
    final now = DateTime.now();
    DateTime start = _startDate ?? now.subtract(const Duration(days: 30));
    DateTime end = _endDate ?? now;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setD) {
            return ContentDialog(
              title: Text(I18n.of(context).date_preset_custom),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  DatePicker(
                    header: 'Start',
                    selected: start,
                    startDate: DateTime(now.year - 8),
                    endDate: now,
                    onChanged: (d) => setD(() => start = d),
                  ),
                  const SizedBox(height: 12),
                  DatePicker(
                    header: 'End',
                    selected: end,
                    startDate: DateTime(now.year - 8),
                    endDate: now,
                    onChanged: (d) => setD(() => end = d),
                  ),
                ],
              ),
              actions: [
                Button(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: Text(I18n.of(context).cancel),
                ),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: Text(I18n.of(context).ok),
                ),
              ],
            );
          },
        );
      },
    );
    if (confirmed == true) {
      setState(() {
        _startDate = start;
        _endDate = end;
        _changeQueryParams();
      });
    }
  }

  void _showFilterDialog(BuildContext context) {
    String tempTarget = searchTarget;
    String tempSort = selectSort;
    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setD) {
            return ContentDialog(
              title: Text(I18n.of(context).filter),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ComboBox<String>(
                    value: tempTarget,
                    isExpanded: true,
                    items: [
                      ComboBoxItem(
                        value: search_target[0],
                        child: Text(I18n.of(context).partial_match_for_tag),
                      ),
                      ComboBoxItem(
                        value: search_target[1],
                        child: Text(I18n.of(context).exact_match_for_tag),
                      ),
                      ComboBoxItem(
                        value: search_target[2],
                        child: Text(I18n.of(context).text),
                      ),
                      ComboBoxItem(
                        value: search_target[3],
                        child: Text(I18n.of(context).key_word),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setD(() => tempTarget = val);
                    },
                  ),
                  const SizedBox(height: 12),
                  ComboBox<String>(
                    value: tempSort,
                    isExpanded: true,
                    items: [
                      ComboBoxItem(
                        value: sort[0],
                        child: Text(I18n.of(context).date_desc),
                      ),
                      ComboBoxItem(
                        value: sort[1],
                        child: Text(I18n.of(context).date_asc),
                      ),
                      ComboBoxItem(
                        value: sort[2],
                        child: Text(I18n.of(context).popular_desc),
                      ),
                    ],
                    onChanged: (val) {
                      if (val == null) return;
                      final account = ref.read(accountStoreProvider).now;
                      if (account != null && val == sort[2]) {
                        if (account.isPremium == 0) {
                          BotToast.showText(text: 'not premium');
                          return;
                        }
                      }
                      setD(() => tempSort = val);
                    },
                  ),
                ],
              ),
              actions: [
                Button(
                  onPressed: () => Navigator.of(context).pop(),
                  child: Text(I18n.of(context).cancel),
                ),
                FilledButton(
                  onPressed: () {
                    setState(() {
                      searchTarget = tempTarget;
                      selectSort = tempSort;
                      _changeQueryParams();
                    });
                    Navigator.of(context).pop();
                  },
                  child: Text(I18n.of(context).apply),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildStar(BuildContext context) {
    return DropDownButton(
      leading: const Icon(FluentIcons.sort),
      title: _starValue > 0 ? Text('$_starValue') : null,
      items: starNum.map((int value) {
        return MenuFlyoutItem(
          text: Text(value > 0 ? "$value users入り" : "Default"),
          onPressed: () {
            setState(() {
              _starValue = value;
              _changeQueryParams();
            });
          },
        );
      }).toList(),
    );
  }
}
