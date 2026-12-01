// The main viva path in demo mode (DEMO_AI), on a real device or emulator:
//   cd apps/mobile
//   flutter test integration_test/demo_viva_path_test.dart --dart-define=DEMO_AI=true
// (the flag is needed for the "Demo data" label check)
//
// Sign-in uses the in-memory fake backend so the test needs no Firebase
// account; AI features use the real demo layer and bundled seed assets.
// Non-AI requests go to a recording stand-in for the backend, and the test
// checks that no AI route ever reached it.
import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/app.dart';
import 'package:brainbox_mobile/app/demo/demo_engine.dart';
import 'package:brainbox_mobile/app/demo/demo_label.dart';
import 'package:brainbox_mobile/app/demo/demo_mode.dart';
import 'package:brainbox_mobile/app/demo/demo_seed.dart';
import 'package:brainbox_mobile/app/demo/demo_storage.dart';
import 'package:brainbox_mobile/app/dev/fake_backend.dart';
import 'package:brainbox_mobile/app/router.dart';
import 'package:brainbox_mobile/app/routes.dart';
import 'package:brainbox_mobile/features/offline/offline_cache.dart';
import 'package:brainbox_mobile/features/visuals/data/recent_visuals_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../test/app/demo/demo_test_utils.dart';
import '../test/helpers/fake_app.dart';

/// AI routes from docs/demo/ai-route-audit.md that must never hit the network.
final _aiRoutes = RegExp(
  r'^(POST /learn/ask|POST /learn/topics/[^/]+/notes/generate|'
  r'POST /learn/uploads$|POST /visuals/generate|POST /papers/generate|'
  r'POST /evaluations$|POST /evaluations/ocr|POST /posts/suggest-topic|'
  r'.*demo-)',
);

Future<void> _wait(WidgetTester tester, Duration total) async {
  final end = DateTime.now().add(total);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo mode: Ask BrAInBox and visuals answer from saved data', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({'welcome_seen': true});
    final backend = FakeBackend(latency: Duration.zero);
    backend.setSignedIn(backend.accounts['nethmi.p@gmail.com']);

    final seed = await DemoSeed.load(rootBundle);
    final d = demoClient(
      seed: seed,
      timing: const DemoTiming(
        job: Duration(seconds: 2),
        reply: Duration(milliseconds: 800),
      ),
    );
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          ...fakeOverrides(backend),
          demoEngineProvider.overrideWithValue(d.engine),
          apiClientProvider.overrideWithValue(d.client),
          offlineCacheProvider.overrideWithValue(
            DemoSafeOfflineCache(d.engine.isDemoData),
          ),
          recentVisualsStoreProvider.overrideWithValue(
            DemoRecentVisualsStore(),
          ),
        ],
        child: const BrainBoxApp(),
      ),
    );
    await _wait(tester, const Duration(seconds: 3));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(BrainBoxApp)),
    );
    final router = container.read(routerProvider);

    // 1. Ask BrAInBox: a strong match, then a non-Biology question.
    router.push(AppRoutes.ask);
    await _wait(tester, const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).last, 'What is osmosis?');
    await tester.tap(find.byTooltip('Send'));
    await _wait(tester, const Duration(seconds: 2));
    expect(find.textContaining('partially permeable membrane'), findsWidgets);

    await tester.enterText(
      find.byType(TextField).last,
      'Who won the cricket world cup?',
    );
    await tester.tap(find.byTooltip('Send'));
    await _wait(tester, const Duration(seconds: 2));
    expect(
      find.textContaining("couldn't find this in the approved"),
      findsWidgets,
    );

    // 2. Generate a visual: shown from a bundled image.
    router.push(AppRoutes.generateVisual);
    await _wait(tester, const Duration(seconds: 1));
    await tester.enterText(
      find.byType(TextField).first,
      'structure of a nephron',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await _wait(tester, const Duration(milliseconds: 500));
    final generate = find.text('Generate visual').last;
    await tester.ensureVisible(generate);
    await tester.tap(generate);
    await _wait(tester, const Duration(seconds: 6));
    expect(find.textContaining('nephron'), findsWidgets);
    expect(
      find.byWidgetPredicate(
        (w) => w is Image && w.image is AssetImage,
        description: 'bundled demo image',
      ),
      findsWidgets,
    );

    // 3. The "Demo data" label is on screen the whole time.
    expect(find.byType(DemoDataLabel), findsOneWidget);

    // 4. No AI request reached the network.
    final leaked = d.adapter.paths.where(_aiRoutes.hasMatch).toList();
    expect(leaked, isEmpty, reason: leaked.join(', '));
  });
}
