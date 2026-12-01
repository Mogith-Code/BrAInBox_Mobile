// End-to-end check of demo mode against a REAL local backend and a DISPOSABLE
// database, with the AI service unavailable. Skipped unless asked for:
//
//   flutter test integration_test/demo_local_backend_e2e_test.dart -d <device> \
//     --dart-define=E2E_LOCAL_BACKEND=true --dart-define=DEMO_AI=true \
//     --dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1
//
// The backend must run with DEV_LOGIN_ENABLED=true, ENVIRONMENT=dev (local only:
// "Bearer dev-token" is a test student and is accepted only from 127.0.0.1) and a
// registered, onboarded dev student. See docs/demo/VIVA_RUNBOOK.md > "E2E check".
//
// Only sign-in is faked (no Firebase file is needed): every other request goes
// through the app's real repositories, the demo interceptor and the real API.
import 'dart:async';

import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/app.dart';
import 'package:brainbox_mobile/app/demo/demo_ai_interceptor.dart';
import 'package:brainbox_mobile/app/demo/demo_engine.dart';
import 'package:brainbox_mobile/app/demo/demo_label.dart';
import 'package:brainbox_mobile/app/demo/demo_mode.dart';
import 'package:brainbox_mobile/app/demo/demo_seed.dart';
import 'package:brainbox_mobile/app/demo/demo_storage.dart';
import 'package:brainbox_mobile/app/dev/fake_backend.dart';
import 'package:brainbox_mobile/app/router.dart';
import 'package:brainbox_mobile/app/routes.dart';
import 'package:brainbox_mobile/features/auth/application/session_controller.dart';
import 'package:brainbox_mobile/features/auth/data/auth_repository.dart';
import 'package:brainbox_mobile/features/auth/data/fake_auth_repository.dart';
import 'package:brainbox_mobile/features/community/data/community_repository.dart';
import 'package:brainbox_mobile/features/evaluation/application/evaluation_controller.dart';
import 'package:brainbox_mobile/features/evaluation/data/evaluation_repository.dart';
import 'package:brainbox_mobile/features/exams/application/exams_controller.dart';
import 'package:brainbox_mobile/features/exams/domain/paper_models.dart';
import 'package:brainbox_mobile/features/notes/application/notes_controller.dart';
import 'package:brainbox_mobile/features/offline/offline_cache.dart';
import 'package:brainbox_mobile/features/syllabus/data/learn_repository.dart';
import 'package:brainbox_mobile/features/upload/application/uploads_controller.dart';
import 'package:brainbox_mobile/features/visuals/data/recent_visuals_store.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _enabled = bool.fromEnvironment('E2E_LOCAL_BACKEND');

/// Requests that must never reach the backend in demo mode.
final _aiRoute = RegExp(
  r'^(POST /learn/ask|POST /learn/topics/[^/]+/notes/generate|POST /learn/uploads$|'
  r'POST /visuals/generate|POST /papers/generate|POST /evaluations$|'
  r'POST /evaluations/pages|POST /evaluations/ocr|POST /posts/suggest-topic|.*demo-)',
);

/// Records every request that leaves the app.
class _Sent extends Interceptor {
  final List<String> paths = [];

  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    paths.add('${options.method} ${options.path}');
    handler.next(options);
  }
}

/// The tester of the running test, for [step].
late WidgetTester _tester;

/// Logs [name] and keeps pumping frames until [work] finishes. In a live
/// integration test some app futures only move on while frames are pumped.
/// Fails (instead of hanging) after 60 s.
Future<T> step<T>(String name, Future<T> work) async {
  debugPrint('E2E STEP $name');
  var done = false;
  late T value;
  Object? error;
  work.then(
    (v) {
      value = v;
      done = true;
    },
    onError: (Object e) {
      error = e;
      done = true;
    },
  );
  final end = DateTime.now().add(const Duration(seconds: 60));
  while (!done) {
    if (DateTime.now().isAfter(end)) {
      throw StateError('E2E step timed out: $name');
    }
    await _tester.pump(const Duration(milliseconds: 100));
  }
  if (error != null) throw error!;
  return value;
}

Future<void> _wait(WidgetTester tester, Duration total) async {
  final end = DateTime.now().add(total);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
  }
}

void _noErrorOnScreen(String step) {
  expect(find.byType(ErrorBanner), findsNothing, reason: step);
  expect(find.byType(AiErrorState), findsNothing, reason: step);
}

class _Run {
  _Run(this.tester, this.container, this.sent);

  final WidgetTester tester;
  final ProviderContainer container;
  final _Sent sent;
  final List<String> log = [];

  GoRouter get router => container.read(routerProvider);

  Future<void> open(String route, String step, {int seconds = 3}) async {
    unawaited(router.push<void>(route));
    await _wait(tester, Duration(seconds: seconds));
    _noErrorOnScreen(step);
    log.add('PASS $step');
  }

  Future<void> back() async {
    if (router.canPop()) router.pop();
    await _wait(tester, const Duration(milliseconds: 600));
  }
}

Future<_Run> _start(WidgetTester tester, DemoSeed seed) async {
  _tester = tester;
  SharedPreferences.setMockInitialValues({'welcome_seen': true});
  final backend = FakeBackend(latency: Duration.zero);
  backend.setSignedIn(backend.accounts['nethmi.p@gmail.com']);
  final engine = DemoEngine(
    seed,
    timing: const DemoTiming(
      job: Duration(seconds: 4),
      reply: Duration(seconds: 3),
    ),
  );
  final sent = _Sent();
  final client = ApiClient(
    getIdToken: ({bool forceRefresh = false}) async => 'dev-token',
    leadingInterceptors: [DemoAiInterceptor(engine), sent],
  );
  engine.realGet = demoRealGet(client.dio);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        authRepositoryProvider.overrideWithValue(FakeAuthRepository(backend)),
        authGuardEnabledProvider.overrideWithValue(false),
        demoEngineProvider.overrideWithValue(engine),
        apiClientProvider.overrideWithValue(client),
        offlineCacheProvider.overrideWithValue(
          DemoSafeOfflineCache(engine.isDemoData),
        ),
        recentVisualsStoreProvider.overrideWithValue(DemoRecentVisualsStore()),
      ],
      child: const BrainBoxApp(),
    ),
  );
  await _wait(tester, const Duration(seconds: 3));
  final container = ProviderScope.containerOf(
    tester.element(find.byType(BrainBoxApp)),
  );
  container.read(routerProvider).go(AppRoutes.home);
  await _wait(tester, const Duration(seconds: 4));
  return _Run(tester, container, sent);
}

Future<void> _askAndVisuals(_Run r, {required String round}) async {
  final tester = r.tester;
  // Ask BrAInBox: strong match, weak match, non-Biology.
  r.router.push(AppRoutes.ask);
  await _wait(tester, const Duration(seconds: 1));
  for (final (q, expected) in [
    ('What is osmosis?', 'partially permeable membrane'),
    ('tell me something about plants', 'Showing the closest saved example.'),
    ('Who won the cricket world cup?', "couldn't find this in the approved"),
  ]) {
    await tester.enterText(find.byType(TextField).last, q);
    await tester.tap(find.byTooltip('Send'));
    await _wait(tester, const Duration(seconds: 4));
    expect(find.textContaining(expected), findsWidgets, reason: q);
  }
  _noErrorOnScreen('ask');
  r.log.add('PASS $round ask: strong, weak, non-biology');
  await r.back();

  // Visuals: three prompts, each opens in the viewer from a bundled image.
  for (final prompt in [
    'structure of a nephron',
    'the nitrogen cycle',
    'stages of mitosis',
  ]) {
    r.router.push(AppRoutes.generateVisual);
    await _wait(tester, const Duration(seconds: 1));
    await tester.enterText(find.byType(TextField).first, prompt);
    FocusManager.instance.primaryFocus?.unfocus();
    await _wait(tester, const Duration(milliseconds: 500));
    final generate = find.text('Generate visual').last;
    await tester.ensureVisible(generate);
    await tester.tap(generate);
    await _wait(tester, const Duration(seconds: 7));
    expect(
      find.byWidgetPredicate((w) => w is Image && w.image is AssetImage),
      findsWidgets,
      reason: prompt,
    );
    _noErrorOnScreen('visual $prompt');
    await r.back();
  }
  r.log.add('PASS $round visuals x3 (bundled images)');

  // Model paper with chosen units and counts, answered and submitted.
  final paperId = await step(
    'action 1',
    r.container
        .read(generatePaperControllerProvider.notifier)
        .generate(
          const PaperBlueprint(
            unitNumbers: [2, 6],
            mcqCount: 10,
            structuredCount: 1,
            essayCount: 1,
          ),
        ),
  );
  expect(paperId, startsWith('demo-paper-'));
  await r.open(AppRoutes.examAttemptPath(paperId!), '$round paper attempt');
  final keep = r.container.listen(
    examAttemptControllerProvider(paperId),
    (_, _) {},
  );
  final paper = await step(
    'action 2',
    r.container.read(
      paperDetailProvider((id: paperId, hideOutdated: false)).future,
    ),
  );
  expect(paper.questions, hasLength(12));
  final attempt = r.container.read(
    examAttemptControllerProvider(paperId).notifier,
  );
  for (final q in paper.ofType(PaperQuestionType.mcq)) {
    attempt.selectOption(q.id, 'A');
  }
  for (final q in paper.questions.where(
    (q) => q.type != PaperQuestionType.mcq,
  )) {
    attempt.setWritten(
      q.id,
      'Glycolysis in the cytoplasm splits glucose into pyruvate.',
    );
  }
  final result = await step('action 3', attempt.submit(paper));
  keep.close();
  expect(result, isNotNull);
  expect(result!.status, 'graded');
  await r.back();
  await r.open(AppRoutes.examResult, '$round paper result');
  expect(find.text('No exam results found.'), findsNothing);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo mode against the real local backend', skip: !_enabled, (
    tester,
  ) async {
    final seed = await DemoSeed.load(rootBundle);
    final r = await _start(tester, seed);
    final api = r.container.read(apiClientProvider);

    // Home (real backend) and the "Demo data" label.
    _noErrorOnScreen('home');
    expect(find.byType(DemoDataLabel), findsOneWidget);
    r.log.add('PASS home');

    // Diagnostic result (real, already completed for the dev student).
    await r.open(AppRoutes.diagnosticResult, 'diagnostic result');
    await r.back();

    // Syllabus units and topics (real).
    r.router.go(AppRoutes.learn);
    await _wait(r.tester, const Duration(seconds: 4));
    // Unit 1 is at the top of the (lazy) unit list.
    expect(find.textContaining('Introduction to Biology'), findsWidgets);
    _noErrorOnScreen('syllabus');
    r.log.add('PASS syllabus');
    final topic = Map<String, dynamic>.from(
      await step(
        'action 4',
        api.get<Map<String, dynamic>>('/learn/topics/bio-6.1'),
      ),
    );
    final topicId = topic['id'] as String;

    // Notes and short notes: generated from the seed, shown by the real screen.
    for (final type in [NoteType.full, NoteType.short]) {
      final keep = r.container.listen(
        noteGenerationControllerProvider(topicId),
        (_, _) {},
      );
      await step(
        'generate $type notes',
        r.container
            .read(noteGenerationControllerProvider(topicId).notifier)
            .generate(NoteGenerationRequest(type: type)),
      );
      await _wait(r.tester, const Duration(seconds: 6));
      keep.close();
      final note = await step(
        'action 5',
        r.container.read(learnRepositoryProvider).fetchNote(topicId, type),
      );
      expect(note?.id, startsWith('demo-note-'), reason: '$type');
    }
    await r.open(AppRoutes.topicNotesPath(topicId), 'notes screen');
    expect(find.textContaining('Mendel'), findsWidgets);
    await r.back();
    await r.open(AppRoutes.shortNotesPath(topicId), 'short notes screen');
    await r.back();

    // Upload a PDF, view the summary, save it to short notes.
    final pdf = await step(
      'load sample file',
      rootBundle.load('assets/demo/ocr/handwritten_answer.png'),
    );
    final uploadId = await step(
      'start upload',
      r.container
          .read(uploadsControllerProvider.notifier)
          .startUpload(
            PickedUploadFile(
              name: 'Genetics revision notes.pdf',
              bytes: pdf.buffer.asUint8List(),
              size: pdf.lengthInBytes,
            ),
            topicId: topicId,
          ),
    );
    expect(uploadId, startsWith('demo-upload-'));
    await _wait(r.tester, const Duration(seconds: 7));
    await r.open(AppRoutes.uploads, 'uploads list');
    await r.back();
    await r.open(AppRoutes.uploadDetailPath(uploadId!), 'upload summary');
    expect(find.textContaining("Mendel"), findsWidgets);
    await step(
      'action 6',
      r.container
          .read(uploadsControllerProvider.notifier)
          .saveToShortNotes(uploadId),
    );
    await r.back();
    r.log.add('PASS upload, summary, save to short notes');

    // Ask, visuals, model paper - twice in a row (viva flow 15).
    await _askAndVisuals(r, round: 'round 1');
    await _askAndVisuals(r, round: 'round 2');

    // Written answers: good, partial and poor.
    final repo = r.container.read(evaluationRepositoryProvider);
    final w = seed.written.firstWhere((w) => w.id == 'demo-viva-1');
    await r.open(AppRoutes.writtenQuestions, 'written questions list');
    expect(find.textContaining('aerobic respiration'), findsWidgets);
    await r.back();
    final marks = <String, double>{};
    for (final level in ['good', 'partial', 'poor']) {
      final id = await step(
        'action 7',
        r.container
            .read(evaluationSubmitProvider.notifier)
            .evaluate(questionId: w.id, answerText: w.samples[level]!),
      );
      final e = await step('action 8', repo.fetchEvaluation(id!));
      marks[level] = e.estimatedMarks!;
      await r.open(AppRoutes.evaluationFeedbackPath(id), 'feedback $level');
      await r.back();
    }
    expect(marks['good']!, greaterThan(marks['partial']!));
    expect(marks['partial']!, greaterThan(marks['poor']!));
    r.log.add(
      'PASS written marks good=${marks['good']} '
      'partial=${marks['partial']} poor=${marks['poor']}',
    );

    // Handwritten answer with the prepared photo.
    final photo = await rootBundle.load(seed.ocr.image);
    final ocrId = await step(
      'action 9',
      r.container
          .read(evaluationSubmitProvider.notifier)
          .readHandwriting(
            questionId: seed.ocr.questionId,
            pages: [
              (
                bytes: photo.buffer.asUint8List(),
                name: 'answer.png',
                mimeType: 'image/png',
              ),
            ],
          ),
    );
    final ocr = await step('action 10', repo.fetchEvaluation(ocrId!));
    expect(ocr.ocrText, seed.ocr.text);
    final marked = await step(
      'action 11',
      r.container
          .read(evaluationSubmitProvider.notifier)
          .evaluate(
            questionId: seed.ocr.questionId,
            answerText: ocr.ocrText!,
            evaluationId: ocrId,
          ),
    );
    expect(
      (await step('action 12', repo.fetchEvaluation(marked!))).isMarked,
      isTrue,
    );
    r.log.add('PASS handwritten OCR sample -> marked');

    // Community topic suggestion: a real topic id from the backend.
    final suggestion = await step(
      'action 13',
      r.container
          .read(communityRepositoryProvider)
          .suggestTopic(
            title: 'Dihybrid cross',
            body: 'How do I get the 9:3:3:1 Punnett square ratio?',
          ),
    );
    final realTopic = await step(
      'action 14',
      api.get<Map<String, dynamic>>('/learn/topics/bio-6.2'),
    );
    expect(suggestion.topicId, realTopic['id']);
    r.log.add('PASS community topic suggestion');

    // Insights, recommendations and study plan (real backend).
    await r.open(AppRoutes.insights, 'insights');
    await r.back();
    await r.open(AppRoutes.nextSteps, 'recommendations');
    await r.back();
    await r.open(AppRoutes.studyPlan, 'study plan');
    await r.back();

    // No AI request left the app.
    final leaked = r.sent.paths.where(_aiRoute.hasMatch).toList();
    expect(leaked, isEmpty, reason: leaked.join(', '));
    r.log.add('PASS ${r.sent.paths.length} real requests, 0 AI requests');
    debugPrint(
      'E2E RESULTS\n${r.log.join('\n')}\nREAL REQUESTS\n'
      '${r.sent.paths.toSet().join('\n')}',
    );
  });

  testWidgets(
    'after a restart the demo starts clean and still works',
    skip: !_enabled,
    (tester) async {
      // A new engine = a new app process: nothing demo-made survives.
      final seed = await DemoSeed.load(rootBundle);
      final r = await _start(tester, seed);
      final api = r.container.read(apiClientProvider);
      final uploads = await step(
        'action 15',
        api.get<Map<String, dynamic>>('/learn/uploads'),
      );
      expect(
        (uploads['items'] as List).where(
          (u) => '${(u as Map)['id']}'.startsWith('demo-'),
        ),
        isEmpty,
      );
      await _askAndVisuals(r, round: 'after restart');
      final leaked = r.sent.paths.where(_aiRoute.hasMatch).toList();
      expect(leaked, isEmpty, reason: leaked.join(', '));
      debugPrint('E2E RESTART\n${r.log.join('\n')}');
    },
  );
}
