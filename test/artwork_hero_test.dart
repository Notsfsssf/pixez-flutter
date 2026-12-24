import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/null_hero.dart';

void main() {
  testWidgets('missing tag or invalid dimensions preserve child size', (
    tester,
  ) async {
    for (final (tag, ratio) in [
      (null, 2 / 3),
      ('art', 0.0),
      ('art', double.infinity),
    ]) {
      await tester.pumpWidget(
        Center(
          child: NullHero(
            tag: tag,
            aspectRatio: ratio,
            child: const SizedBox(width: 100, height: 20),
          ),
        ),
      );
      expect(tester.getSize(find.byType(NullHero)), const Size(100, 20));
    }
  });

  testWidgets('cold and cached artwork flights have the same proportions', (
    tester,
  ) async {
    final nav = GlobalKey<NavigatorState>();
    const flight = Key('flight');
    const target = Key('target');
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: nav,
        home: Center(
          child: SizedBox(
            width: 100,
            height: 150,
            child: Hero(
              tag: 'art',
              flightShuttleBuilder: (_, _, _, _, _) =>
                  const SizedBox.expand(key: flight),
              child: const ColoredBox(color: Colors.blue),
            ),
          ),
        ),
      ),
    );
    Future<List<Size>> open(bool cached) async {
      nav.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => Scaffold(
            body: Center(
              child: SizedBox(
                width: 320,
                child: ListView(
                  children: [
                    NullHero(
                      tag: 'art',
                      aspectRatio: 2 / 3,
                      child: SizedBox(key: target, height: cached ? 480 : 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final frames = <Size>[];
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 16));
        final size = tester.getSize(find.byKey(flight));
        expect(size.aspectRatio, closeTo(2 / 3, .001));
        expect(
          size.height,
          greaterThanOrEqualTo(frames.isEmpty ? 150.0 : frames.last.height),
        );
        frames.add(size);
      }
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byKey(target)), const Size(320, 480));
      nav.currentState!.pop();
      await tester.pumpAndSettle();
      return frames;
    }

    final cold = await open(false);
    expect(await open(true), cold);
  });
}
