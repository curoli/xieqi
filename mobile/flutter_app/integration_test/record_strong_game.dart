import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_app/board.dart';
import 'package:flutter_app/game_service.dart';
import 'package:flutter_app/main.dart' as app;
import 'package:flutter_app/src/rust/api/game.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

final dir = Directory.systemTemp;
File marker(String name) => File('${dir.path}/xieqi-video-$name');
Future<void> tick(WidgetTester tester, [int ms = 100]) async {
  await tester.pump(Duration(milliseconds: ms));
  await Future<void>.delayed(Duration(milliseconds: ms));
}

Future<void> waitFor(
  WidgetTester tester,
  bool Function() condition, {
  required Duration timeout,
  required String label,
}) async {
  final watch = Stopwatch()..start();
  while (!condition()) {
    if (watch.elapsed > timeout) throw StateError('Timeout: $label');
    await tick(tester);
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets('record the genuine app playing Strong vs Strong', (
    tester,
  ) async {
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
    // Real app entry point, real preference store, native Rust library.
    final store = PreferenceGameStore();
    await store.saveLanguage('en');
    await store.saveSkin('linen');
    await store.saveHumanColor(null);
    await store.save('');
    await store.saveStrength(ComputerStrength.standard);
    app.main();
    final board = find.byType(XieqiBoard);
    await waitFor(
      tester,
      () => board.evaluate().isNotEmpty,
      timeout: const Duration(seconds: 45),
      label: 'initial board',
    );
    await tester.pumpAndSettle();
    GameView view() => tester.widget<XieqiBoard>(board).view;
    expect(view().movetext, isEmpty);
    expect(view().computerBoth, isFalse);
    Future<void> mode(String label) async {
      await tester.tap(find.byKey(const Key('game-mode')));
      await tester.pumpAndSettle();
      await tester.tap(find.text(label).last);
      await tick(tester);
    }

    await mode('Human vs Computer');
    await waitFor(
      tester,
      () => view().humanColor == 'White',
      timeout: const Duration(seconds: 15),
      label: 'human White',
    );
    await tester.pumpAndSettle();
    // Start recording before selecting Strong. The host signals after the
    // real iOS simulator screen recorder has started, not a Flutter widget export.
    await marker('ready').writeAsString('ready');
    await waitFor(
      tester,
      () => marker('go').existsSync(),
      timeout: const Duration(minutes: 2),
      label: 'host recorder',
    );
    await tick(tester, 1000);
    await tester.tap(find.byKey(const Key('computer-strength')));
    await tester.pumpAndSettle();
    await tick(tester, 1500);
    await tester.tap(find.text('Strong').last);
    await tester.pumpAndSettle();
    expect(await store.loadStrength(), ComputerStrength.strong);
    expect(find.byTooltip('Computer strength · Strong'), findsOneWidget);
    await tick(tester, 900);
    await mode('Computer vs Computer');
    await waitFor(
      tester,
      () => view().computerBoth,
      timeout: const Duration(seconds: 15),
      label: 'computer vs computer',
    );
    expect(find.byTooltip('Computer strength · Strong'), findsOneWidget);
    final watch = Stopwatch()..start();
    var last = '';
    final log = marker('game-log');
    await log.writeAsString('strength=Strong; computerBoth=true\n');
    // Keep actual UI frames flowing while the app runs its real searches.
    while (true) {
      final current = view();
      if (current.movetext != last) {
        expect(await store.loadStrength(), ComputerStrength.strong);
        expect(current.computerBoth, isTrue);
        last = current.movetext;
        await log.writeAsString('$last\n', mode: FileMode.append, flush: true);
      }
      if (current.winner != null) {
        expect(current.computerTurn, isFalse);
        expect(current.legalMoves, isEmpty);
        await log.writeAsString(
          'winner=${current.winner}\n',
          mode: FileMode.append,
          flush: true,
        );
        await tester.pumpAndSettle();
        expect(find.text('${current.winner} wins'), findsOneWidget);
        break;
      }
      if (watch.elapsed > const Duration(minutes: 7)) {
        // Do not fake a result if a legitimate game takes longer.
        await log.writeAsString(
          'game still in progress at recording limit\n',
          mode: FileMode.append,
          flush: true,
        );
        break;
      }
      await tick(tester);
    }
    await tick(tester, 5000);
    await marker('done').writeAsString('done');
    await waitFor(
      tester,
      () => marker('stop').existsSync(),
      timeout: const Duration(minutes: 2),
      label: 'host recorder stopped',
    );
  }, timeout: const Timeout(Duration(minutes: 15)));
}
