import 'package:fluent_ui/fluent_ui.dart' as fluent;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:material_ui/material_ui.dart' as material;
import 'package:pixez/er/prefer.dart';
import 'package:pixez/fluent/page/history/history_page.dart' as desktop;
import 'package:pixez/models/browsing_history.dart';
import 'package:pixez/page/history/history_page.dart' as mobile;
import 'package:pixez/page/history/history_store.dart';
import 'package:pixez/page/history/history_timeline.dart';
import 'package:pixez/src/generated/i18n/app_localizations.dart';

import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    SharedPreferences.setMockInitialValues({});
    await Prefer.init();
  });

  for (final useFluent in [false, true]) {
    testWidgets(
      '${useFluent ? 'Fluent' : 'Material'} groups mixed visits by local day',
      (tester) async {
        final today = DateTime(2026, 12, 9, 16, 37);
        final morning = DateTime(2026, 12, 9, 9, 2);
        final yesterday = DateTime(2026, 12, 8, 23, 45);
        final entries = [
          HistoryEntry(
            kind: HistoryKind.illust,
            targetId: 1,
            userId: 3,
            title: 'Newest',
            pictureUrl: '',
            time: today.millisecondsSinceEpoch,
          ),
          HistoryEntry(
            kind: HistoryKind.artist,
            targetId: 1,
            userId: 1,
            userName: 'Painter A',
            pictureUrl: '',
            time: morning.millisecondsSinceEpoch,
          ),
          HistoryEntry(
            kind: HistoryKind.illust,
            targetId: 2,
            userId: 3,
            title: 'Older',
            pictureUrl: '',
            time: yesterday.millisecondsSinceEpoch,
          ),
        ];
        const locale = Locale('en', 'US');
        final app = ProviderScope(
          overrides: [
            historyEntriesProvider('').overrideWith((_) => entries),
            historyEntriesProvider('Painter').overrideWith((_) => [entries[1]]),
          ],
          child: useFluent
              ? const fluent.FluentApp(
                  locale: locale,
                  localizationsDelegates: [
                    fluent.FluentLocalizations.delegate,
                    ...AppLocalizations.localizationsDelegates,
                  ],
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: desktop.HistoryPage(),
                )
              : const material.MaterialApp(
                  locale: locale,
                  localizationsDelegates:
                      AppLocalizations.localizationsDelegates,
                  supportedLocales: AppLocalizations.supportedLocales,
                  home: mobile.HistoryPage(),
                ),
        );
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        final context = tester.element(find.byType(HistoryTimeline));
        final dates = material.MaterialLocalizations.of(context);
        for (final day in [today, yesterday]) {
          expect(find.text(dates.formatFullDate(day)), findsOneWidget);
        }
        for (final time in [today, morning, yesterday]) {
          expect(
            find.text(
              dates.formatTimeOfDay(
                material.TimeOfDay.fromDateTime(time),
                alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                  context,
                ),
              ),
            ),
            findsOneWidget,
          );
        }
        double top(String name) => tester.getTopLeft(find.text(name)).dy;
        expect(top('Newest'), lessThan(top('Painter A')));
        expect(top('Painter A'), lessThan(top('Older')));
        await tester.enterText(find.byType(EditableText), 'Painter');
        await tester.pumpAndSettle();
        expect(find.text('Newest'), findsNothing);
        expect(find.text('Painter A'), findsOneWidget);
        await tester.tap(
          find.byIcon(
            useFluent
                ? fluent.WindowsIcons.grid_view
                : material.Icons.grid_view,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Newest'), findsNothing);
        expect(tester.getSize(find.byType(ClipOval)).width, greaterThan(120));
        await tester.tap(
          find.byIcon(
            useFluent ? fluent.FluentIcons.clear : material.Icons.close,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Newest'), findsOneWidget);
        expect(top('Newest'), closeTo(top('Painter A'), 1));
        expect(top('Older'), greaterThan(top('Newest')));
        for (final day in [today, yesterday]) {
          expect(find.text(dates.formatFullDate(day)), findsOneWidget);
        }
        expect(
          find.text(
            dates.formatTimeOfDay(
              material.TimeOfDay.fromDateTime(morning),
              alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(
                context,
              ),
            ),
          ),
          findsOneWidget,
        );

        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(app);
        await tester.pumpAndSettle();
        expect(top('Newest'), closeTo(top('Painter A'), 1));
        await tester.tap(
          find.byIcon(
            useFluent
                ? fluent.FluentIcons.list
                : material.Icons.view_list_outlined,
          ),
        );
        await tester.pumpAndSettle();
        expect(top('Newest'), lessThan(top('Painter A')));
      },
    );
  }
}
