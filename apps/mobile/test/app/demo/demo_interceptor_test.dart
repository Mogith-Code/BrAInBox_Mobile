import 'dart:io';

import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/demo/demo_ai_interceptor.dart';
import 'package:brainbox_mobile/app/demo/demo_engine.dart';
import 'package:brainbox_mobile/app/demo/demo_mode.dart';
import 'package:brainbox_mobile/app/demo/demo_storage.dart';
import 'package:brainbox_mobile/features/offline/offline_cache.dart';
import 'package:brainbox_mobile/features/syllabus/data/api_learn_repository.dart';
import 'package:brainbox_mobile/features/syllabus/domain/learn_models.dart';
import 'package:brainbox_mobile/features/visuals/data/diagram_renderer.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';

import 'demo_test_utils.dart';

Map<String, dynamic> m(Object? o) => Map<String, dynamic>.from(o! as Map);

FormData pdf(String name, {String? topicId}) => FormData.fromMap({
  'file': MultipartFile.fromBytes([1, 2, 3], filename: name),
  'topic_id': ?topicId,
  'summary_length': 'medium',
});

void main() {
  group('flag off', () {
    test('DEMO_AI is off by default and nothing demo is registered', () {
      expect(Env.demoAi, isFalse);
      final client = ApiClient();
      expect(client.dio.interceptors.whereType<DemoAiInterceptor>(), isEmpty);
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(c.read(demoEngineProvider), isNull);
      expect(c.read(offlineCacheProvider), isNot(isA<DemoSafeOfflineCache>()));
    });

    test('flags check passes when only one flag is set', () {
      expect(Env.checkFlags, returnsNormally);
    });
  });

  group('AI routes are served locally with zero transport calls', () {
    test('every AI route of the audit', () async {
      final d = demoClient();
      final api = d.client;

      // Ask BrAInBox
      final answer = m(
        await api.post<Object?>(
          '/learn/ask',
          data: {'question': 'What is osmosis?', 'topic_id': 'bio-2.8'},
        ),
      );
      expect(answer['grounded'], isTrue);

      // Notes and short notes
      for (final type in ['full', 'short']) {
        final started = m(
          await api.post<Object?>(
            '/learn/topics/bio-2.8/notes/generate',
            data: {'type': type, 'depth': 'standard'},
          ),
        );
        final job = m(
          await api.get<Object?>('/learn/jobs/${started['job_id']}'),
        );
        expect(job['status'], 'done');
        final note = TopicNote.fromJson(
          m(
            await api.get<Object?>(
              '/learn/topics/bio-2.8/notes',
              query: {'type': type},
            ),
          ),
        );
        expect(note.id, startsWith('demo-'));
        expect(note.blocks, isNotEmpty);
      }

      // Upload summary
      final up = m(
        await api.upload<Object?>(
          '/learn/uploads',
          formData: pdf('Cell membrane transport.pdf', topicId: 'bio-2.8'),
        ),
      );
      final uploadId = up['upload_id'] as String;
      final detail = Upload.fromJson(
        m(await api.get<Object?>('/learn/uploads/$uploadId')),
      );
      expect(detail.status, UploadStatus.done);
      expect(detail.summary, isNotEmpty);
      await api.post<Object?>('/learn/uploads/$uploadId/save-to-short-notes');
      await api.delete<Object?>('/learn/uploads/$uploadId');

      // Visuals
      final vjob = m(
        await api.post<Object?>(
          '/visuals/generate',
          data: {
            'prompt': 'structure of a nephron',
            'visual_type': 'structure',
            'style': 'flat_colour',
          },
        ),
      );
      final aiJob = AiJob.fromJson(
        m(await api.get<Object?>('/jobs/${vjob['job_id']}')),
      );
      expect(aiJob.status, AiJobStatus.succeeded);
      final visual = Visual.fromJson(
        m(await api.get<Object?>('/visuals/${aiJob.result!['visual_id']}')),
      );
      expect(visual.imageUrl, startsWith('asset://demo/visuals/'));
      await api.post<Object?>(
        '/visuals/${visual.id}/report',
        data: {'reason': 'unclear'},
      );

      // Model paper
      final pjob = m(
        await api.post<Object?>(
          '/papers/generate',
          data: {
            'unit_numbers': [6],
            'mcq_count': 5,
            'structured_count': 1,
          },
        ),
      );
      final pj = AiJob.fromJson(
        m(await api.get<Object?>('/jobs/${pjob['job_id']}')),
      );
      final paperId = pj.result!['paper_id'] as String;
      final paper = m(await api.get<Object?>('/papers/$paperId'));
      final result = m(
        await api.post<Object?>(
          '/papers/$paperId/submit',
          data: {
            'answers': [
              for (final q in paper['questions'] as List)
                {'question_id': (q as Map)['id'], 'selected': 'A'},
            ],
            'explain': true,
          },
        ),
      );
      expect(result['status'], 'graded');

      // Written answer marking
      final ev = m(
        await api.post<Object?>(
          '/evaluations',
          data: {'question_id': 'demo-viva-1', 'answer_text': 'glycolysis'},
        ),
      );
      await api.get<Object?>('/jobs/${ev['job_id']}');
      await api.get<Object?>('/evaluations/${ev['evaluation_id']}');
      await api.get<Object?>('/questions/demo-viva-1');

      // Handwriting OCR
      final pages = m(
        await api.upload<Object?>(
          '/evaluations/pages',
          formData: FormData.fromMap({
            'files': MultipartFile.fromBytes([1], filename: 'p.jpg'),
          }),
        ),
      );
      final ocr = m(
        await api.post<Object?>(
          '/evaluations/ocr',
          data: {
            'question_id': 'demo-viva-2',
            'image_paths': pages['image_paths'],
          },
        ),
      );
      final ocrEval = m(
        await api.get<Object?>('/evaluations/${ocr['evaluation_id']}'),
      );
      expect(ocrEval['status'], 'ocr_ready');
      expect(ocrEval['ocr_text'], contains('glomerulus'));

      expect(d.adapter.calls, isEmpty, reason: d.adapter.paths.join(', '));
    });

    test(
      'topic suggestion only asks the real backend for the topic id',
      () async {
        final d = demoClient(
          replies: {
            'GET /learn/topics/bio-6.2': (
              200,
              {'id': 'real-uuid-62', 'code': 'bio-6.2'},
            ),
          },
        );
        final s = m(
          await d.client.post<Object?>(
            '/posts/suggest-topic',
            data: {
              'title': 'Dihybrid cross help',
              'body': 'How do I get the 9:3:3:1 Punnett square ratio?',
            },
          ),
        );
        expect(s['topic_id'], 'real-uuid-62');
        expect(d.adapter.paths, ['GET /learn/topics/bio-6.2']);
        // The lookup is a normal, signed-in, non-AI request.
        expect(
          d.adapter.calls.single.headers['Authorization'],
          'Bearer test-token',
        );
      },
    );
  });

  group('non-AI routes', () {
    test('pass through unchanged and keep auth', () async {
      final d = demoClient(
        replies: {
          'GET /home/summary': (200, {'streak': 3}),
        },
      );
      final home = m(await d.client.get<Object?>('/home/summary'));
      expect(home['streak'], 3);
      await d.client.patch<Object?>('/settings', data: {'theme': 'dark'});
      expect(d.adapter.paths, ['GET /home/summary', 'PATCH /settings']);
      for (final c in d.adapter.calls) {
        expect(c.headers['Authorization'], 'Bearer test-token');
      }
      expect(d.adapter.calls[1].data, {'theme': 'dark'});
    });

    test('a demo id never reaches the backend', () async {
      final d = demoClient();
      for (final call in <Future<Object?> Function()>[
        () => d.client.get<Object?>('/visuals/demo-visual-999'),
        () => d.client.get<Object?>('/papers/demo-paper-999'),
        () => d.client.patch<Object?>('/mistakes/demo-1', data: {}),
        () => d.client.post<Object?>(
          '/groups/g1/posts',
          data: {'title': 't', 'body': 'b', 'topic_id': 'demo-x'},
        ),
      ]) {
        await expectLater(
          call(),
          throwsA(isA<ApiException>().having((e) => e.isNotFound, '404', true)),
        );
      }
      expect(d.adapter.calls, isEmpty);
    });

    test('real past-paper submit never starts AI work', () async {
      final d = demoClient();
      await d.client.post<Object?>(
        '/papers/real-paper/submit',
        data: {
          'answers': [
            {'question_id': 'q1', 'selected': 'B'},
            {'question_id': 'q2', 'answer_text': 'my long written answer'},
          ],
          'explain': true,
        },
      );
      final sent = m(d.adapter.calls.single.data);
      expect(sent['explain'], isFalse);
      for (final a in sent['answers'] as List) {
        expect((a as Map)['answer_text'], isNull);
      }
      expect(((sent['answers'] as List).first as Map)['selected'], 'B');
    });
  });

  group('merged lists', () {
    test(
      'uploads: real and demo items, and demo items when real fails',
      () async {
        final ok = demoClient(
          replies: {
            'GET /learn/uploads': (
              200,
              {
                'items': [
                  {'id': 'real-1', 'file_name': 'real.pdf', 'status': 'done'},
                ],
                'total': 1,
              },
            ),
          },
        );
        await ok.client.upload<Object?>(
          '/learn/uploads',
          formData: pdf('genetics.pdf'),
        );
        final list = m(await ok.client.get<Object?>('/learn/uploads'));
        final ids = [for (final i in list['items'] as List) (i as Map)['id']];
        expect(ids.first, startsWith('demo-'));
        expect(ids, contains('real-1'));
        expect(list['total'], 2);

        final down = demoClient(
          replies: {
            'GET /learn/uploads': (
              500,
              {
                'error': {'code': 'X', 'message': 'down'},
              },
            ),
          },
        );
        await down.client.upload<Object?>(
          '/learn/uploads',
          formData: pdf('kidney.pdf'),
        );
        final fallback = m(await down.client.get<Object?>('/learn/uploads'));
        expect(fallback['items'], hasLength(1));
      },
    );

    test('topic visuals: demo visual added to the real list', () async {
      final d = demoClient(
        replies: {
          'GET /topics/t-uuid/visuals': (
            200,
            {'topic_id': 't-uuid', 'topic_title': 'Kidney', 'visuals': []},
          ),
          'GET /learn/topics/t-uuid': (
            200,
            {'id': 't-uuid', 'code': 'bio-5.11'},
          ),
        },
      );
      final job = m(
        await d.client.post<Object?>(
          '/visuals/generate',
          data: {
            'prompt': 'nephron',
            'visual_type': 'structure',
            'style': 'flat_colour',
            'topic_id': 't-uuid',
          },
        ),
      );
      expect(job['job_id'], startsWith('demo-'));
      final list = m(await d.client.get<Object?>('/topics/t-uuid/visuals'));
      expect(list['visuals'], hasLength(1));
    });

    test(
      'written questions: demo viva questions merged; shown alone on failure',
      () async {
        final d = demoClient(
          replies: {
            'GET /evaluations/questions': (
              500,
              {
                'error': {'code': 'X', 'message': 'down'},
              },
            ),
          },
        );
        final list = m(
          await d.client.get<Object?>(
            '/evaluations/questions',
            query: {'size': 100, 'question_type': 'structured'},
          ),
        );
        expect(
          [for (final i in list['items'] as List) (i as Map)['id']],
          ['demo-viva-1', 'demo-viva-2'],
        );
      },
    );
  });

  group('job lifecycle', () {
    test('queued -> running -> succeeded over the job time', () async {
      final clock = TestClock();
      final d = demoClient(
        timing: DemoTiming(
          job: const Duration(seconds: 4),
          reply: Duration.zero,
          now: () => clock.now,
        ),
      );
      final job = m(
        await d.client.post<Object?>(
          '/visuals/generate',
          data: {
            'prompt': 'stages of mitosis',
            'visual_type': 'process',
            'style': 'flat_colour',
          },
        ),
      );
      Future<String> status() async =>
          m(await d.client.get<Object?>('/jobs/${job['job_id']}'))['status']
              as String;
      expect(await status(), 'queued');
      clock.advance(const Duration(milliseconds: 1500));
      expect(await status(), 'running');
      clock.advance(const Duration(seconds: 3));
      expect(await status(), 'succeeded');
    });

    test('JobPoller and the Learn repository both finish', () async {
      final d = demoClient();
      final poller = JobPoller(d.client, interval: Duration.zero);
      final job = m(
        await d.client.post<Object?>(
          '/evaluations',
          data: {
            'question_id': 'demo-viva-2',
            'answer_text': 'ultrafiltration in the glomerulus',
          },
        ),
      );
      final done = await poller.waitFor(job['job_id'] as String);
      expect(done.status, AiJobStatus.succeeded);

      final repo = ApiLearnRepository(d.client);
      final id = await repo.startNoteGeneration(
        'bio-6.1',
        const NoteGenerationRequest(),
      );
      expect((await repo.fetchJob(id)).status, JobStatus.done);
      expect(d.adapter.calls, isEmpty);
    });

    test('a non-biology visual fails with NOT_BIOLOGY', () async {
      final d = demoClient();
      final job = m(
        await d.client.post<Object?>(
          '/visuals/generate',
          data: {
            'prompt': 'the Eiffel tower at night',
            'visual_type': 'structure',
            'style': 'flat_colour',
          },
        ),
      );
      final j = AiJob.fromJson(
        m(await d.client.get<Object?>('/jobs/${job['job_id']}')),
      );
      expect(j.status, AiJobStatus.failed);
      expect(j.errorCode, 'NOT_BIOLOGY');
    });

    test('a non-biology question gets the not-found answer', () async {
      final d = demoClient();
      final a = m(
        await d.client.post<Object?>(
          '/learn/ask',
          data: {'question': 'Who won the cricket world cup?'},
        ),
      );
      expect(a['grounded'], isFalse);
      expect(a['answer'], DemoEngine.notFoundAnswer);
    });

    test('a weak biology question shows the closest example note', () async {
      final d = demoClient();
      final a = m(
        await d.client.post<Object?>(
          '/learn/ask',
          data: {'question': 'tell me something about plants'},
        ),
      );
      expect(a['answer'], contains('Showing the closest saved example.'));
    });
  });

  group('model paper', () {
    Future<(Map<String, dynamic>, Map<String, dynamic>)> generate(
      ({ApiClient client, DemoEngine engine, RecordingAdapter adapter}) d,
      Map<String, dynamic> body,
    ) async {
      final started = m(
        await d.client.post<Object?>('/papers/generate', data: body),
      );
      final job = AiJob.fromJson(
        m(await d.client.get<Object?>('/jobs/${started['job_id']}')),
      );
      final paper = m(
        await d.client.get<Object?>('/papers/${job.result!['paper_id']}'),
      );
      return (paper, job.result!);
    }

    test('honours units and counts, never repeats a question', () async {
      final d = demoClient();
      final (paper, result) = await generate(d, {
        'unit_numbers': [2, 6],
        'mcq_count': 20,
        'structured_count': 2,
        'essay_count': 1,
      });
      final qs = (paper['questions'] as List).cast<Map<String, dynamic>>();
      expect(qs.where((q) => q['question_type'] == 'mcq'), hasLength(20));
      expect(qs.where((q) => q['question_type'] == 'structured'), hasLength(2));
      expect(qs.where((q) => q['question_type'] == 'essay'), hasLength(1));
      expect(qs.map((q) => q['id']).toSet(), hasLength(qs.length));
      for (final q in qs) {
        expect(q['topic'], anyOf(startsWith('Unit 2:'), startsWith('Unit 6:')));
      }
      expect(result['warnings'], isEmpty);
    });

    test('a small pool gives the available number and a warning', () async {
      final d = demoClient();
      final (paper, result) = await generate(d, {
        'unit_numbers': [1],
        'mcq_count': 40,
      });
      expect(paper['questions'], hasLength(25));
      expect((result['warnings'] as List).single, contains('Only 25 of 40'));
    });

    test(
      'submit marks MCQs from the answer key and written by rubric',
      () async {
        final d = demoClient();
        final (paper, _) = await generate(d, {
          'unit_numbers': [2],
          'mcq_count': 5,
        });
        final seed = d.engine.seed;
        final answers = [
          for (final q
              in (paper['questions'] as List).cast<Map<String, dynamic>>())
            {
              'question_id': q['id'],
              'selected': String.fromCharCode(
                65 + seed.mcqs.firstWhere((x) => x.id == q['id']).answer,
              ),
            },
        ];
        final r = m(
          await d.client.post<Object?>(
            '/papers/${paper['id']}/submit',
            data: {'answers': answers},
          ),
        );
        expect(r['correct'], 5);
        expect(r['percent'], 100.0);
        expect(r['weak_topics'], isEmpty);
      },
    );
  });

  test('written marks vary with the answer', () async {
    final d = demoClient();
    final w = d.engine.seed.written.firstWhere((w) => w.id == 'demo-viva-2');
    Future<double> marks(String text) async {
      final ev = m(
        await d.client.post<Object?>(
          '/evaluations',
          data: {'question_id': w.id, 'answer_text': text},
        ),
      );
      final e = m(
        await d.client.get<Object?>('/evaluations/${ev['evaluation_id']}'),
      );
      expect(e['status'], 'succeeded');
      return (e['estimated_marks'] as num).toDouble();
    }

    final good = await marks(w.samples['good']!);
    final partial = await marks(w.samples['partial']!);
    final poor = await marks(w.samples['poor']!);
    expect(good, greaterThan(partial));
    expect(partial, greaterThan(poor));
  });

  group('offline cache', () {
    late Directory dir;
    setUpAll(() async {
      dir = await Directory.systemTemp.createTemp('bb_demo_hive');
      Hive.init(dir.path);
      await OfflineCache.open();
    });
    tearDownAll(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('demo replies are never saved; real replies still are', () async {
      final d = demoClient(
        replies: {
          'GET /learn/topics/bio-6.1': (
            200,
            {'id': 'u61', 'code': 'bio-6.1', 'title': 'Mendelian inheritance'},
          ),
          'GET /learn/subjects': (200, {'items': [], 'total': 0}),
        },
      );
      final repo = ApiLearnRepository(
        d.client,
        DemoSafeOfflineCache(d.engine.isDemoData),
      );
      final box = Hive.box<String>(OfflineCache.boxName)..clear();

      final jobId = await repo.startNoteGeneration(
        'bio-6.1',
        const NoteGenerationRequest(),
      );
      await repo.fetchJob(jobId);
      final note = await repo.fetchNote('bio-6.1', NoteType.full);
      expect(note!.id, startsWith('demo-'));
      // Topic detail is real but merged with the demo note flag: not saved.
      try {
        await repo.fetchTopic('bio-6.1');
      } catch (_) {
        // The short test reply may not parse into TopicDetail; the cache
        // decision happens before parsing, which is what is checked here.
      }
      await repo.fetchSubjects();

      expect(box.keys.where((k) => '$k'.contains('/notes')), isEmpty);
      expect(box.keys.where((k) => '$k' == '/learn/topics/bio-6.1'), isEmpty);
      expect(box.keys, contains('/learn/subjects'));
    });
  });

  test('demo visuals use bundled images, not Kroki', () async {
    final d = demoClient();
    for (final prompt in [
      'nitrogen cycle',
      'parts of a flower',
      'lytic cycle',
    ]) {
      final job = m(
        await d.client.post<Object?>(
          '/visuals/generate',
          data: {
            'prompt': prompt,
            'visual_type': 'process',
            'style': 'flat_colour',
          },
        ),
      );
      final j = AiJob.fromJson(
        m(await d.client.get<Object?>('/jobs/${job['job_id']}')),
      );
      final v = Visual.fromJson(
        m(await d.client.get<Object?>('/visuals/${j.result!['visual_id']}')),
      );
      final url = DiagramRenderer.imageUrlOf(v)!;
      expect(url, startsWith('asset://'));
      expect(url, isNot(contains('kroki')));
      expect(v.mermaidCode, isNull);
      expect(
        File('assets/${url.substring('asset://'.length)}').existsSync(),
        isTrue,
      );
    }
    expect(d.adapter.calls, isEmpty);
  });
}
