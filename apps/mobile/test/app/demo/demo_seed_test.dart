import 'dart:convert';
import 'dart:io';

import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/demo/demo_seed.dart';
import 'package:brainbox_mobile/features/evaluation/domain/evaluation_models.dart';
import 'package:brainbox_mobile/features/syllabus/domain/learn_models.dart';
import 'package:brainbox_mobile/features/tutor/data/tutor_repository.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_test_utils.dart';

void main() {
  final seed = loadSeedFromDisk();

  test(
    'seed validation passes (ids, topics, MCQ answers, rubrics, assets)',
    () {
      expect(seed.validate(assetPaths: demoAssetPaths()), isEmpty);
    },
  );

  test('units and topic codes match the backend syllabus file', () {
    // The backend repo is read only and may sit next to this one.
    final file = File(
      '../../../../Brainbox_Backend/backend_ro/data/syllabus/learn_biology_2025.json',
    );
    expect(seed.units, hasLength(10));
    if (!file.existsSync()) return; // CI without the backend checkout.
    final syllabus = jsonDecode(file.readAsStringSync()) as Map;
    final codes = {
      for (final u in syllabus['units'] as List)
        for (final t in (u as Map)['topics'] as List)
          'bio-${(t as Map)['number']}',
    };
    expect(seed.topicsByCode.keys.toSet(), codes);
  });

  test('meets the minimum coverage for every unit', () {
    for (final unit in seed.units) {
      bool inUnit(String? code) =>
          code != null && seed.topicsByCode[code]?.unitNumber == unit.number;
      final notes = seed.notes.where((n) => inUnit(n.topicCode));
      final mcqs = seed.mcqs.where((q) => inUnit(q.topicCode));
      final structured = seed.written.where(
        (w) =>
            inUnit(w.topicCode) &&
            w.type == 'structured' &&
            !w.id.startsWith('demo-viva-'),
      );
      final essays = seed.written.where(
        (w) =>
            inUnit(w.topicCode) &&
            w.type == 'essay' &&
            !w.id.startsWith('demo-viva-'),
      );
      final asks = seed.asks.where((a) => inUnit(a.topicCode));
      final uploads = seed.uploads.where((u) => inUnit(u.topicCode));
      final visuals = seed.visuals.where(
        (v) => inUnit(v.topicCode) && !v.id.contains('-viva-'),
      );
      final reason = 'unit ${unit.number}';
      expect(notes.length, greaterThanOrEqualTo(3), reason: reason);
      expect(mcqs.length, greaterThanOrEqualTo(25), reason: reason);
      expect(structured.length, greaterThanOrEqualTo(4), reason: reason);
      expect(essays.length, greaterThanOrEqualTo(2), reason: reason);
      expect(asks.length, greaterThanOrEqualTo(5), reason: reason);
      expect(uploads.length, greaterThanOrEqualTo(1), reason: reason);
      expect(visuals.length, greaterThanOrEqualTo(2), reason: reason);
    }
    expect(seed.uploads.where((u) => u.id.contains('-viva-')), hasLength(3));
    expect(seed.visuals.where((v) => v.id.contains('-viva-')), hasLength(5));
    final viva = seed.written.where((w) => w.id.startsWith('demo-viva-'));
    expect(viva, hasLength(3));
    for (final w in viva) {
      expect(w.samples.keys, containsAll(['good', 'partial', 'poor']));
    }
  });

  test('every item has source metadata', () {
    final all = <DemoItem>[
      ...seed.notes,
      ...seed.mcqs,
      ...seed.written,
      ...seed.asks,
      ...seed.uploads,
      ...seed.visuals,
    ];
    for (final item in all) {
      expect(['captured', 'repo', 'authored'], contains(item.source));
    }
  });

  test('every seed item parses through the real app models', () {
    for (final n in seed.notes) {
      for (final type in ['full', 'short']) {
        final note = TopicNote.fromJson({
          'id': n.id,
          'type': type,
          'blocks': type == 'full' ? n.full : n.short,
          'read_minutes': 3,
          'ai_generated': true,
        });
        expect(note.blocks, isNotEmpty);
        expect(note.blocks.whereType<UnknownBlock>(), isEmpty, reason: n.id);
      }
    }
    for (final v in seed.visuals) {
      final visual = Visual.fromJson({
        ...v.json,
        'image_url': 'asset://${v.image.replaceFirst('assets/', '')}',
        'is_ai_generated': true,
      });
      expect(visual.width, isNotNull, reason: v.id);
      expect(visual.labels, isNotEmpty, reason: v.id);
    }
    for (final a in seed.asks) {
      final answer = TutorAnswer.fromJson({
        'answer': a.answer,
        'grounded': true,
        'sources': a.sources,
      });
      expect(answer.answer, isNotEmpty);
    }
    for (final u in seed.uploads) {
      final upload = Upload.fromJson({
        'id': u.id,
        'file_name': 'x.pdf',
        'status': 'done',
        'summary': u.summary,
        'key_points': u.keyPoints,
      });
      expect(upload.keyPoints, isNotEmpty);
    }
    for (final w in seed.written) {
      final q = WrittenQuestion.fromJson({
        'id': w.id,
        'question_type': w.type,
        'stem': w.stem,
        'marks': w.marks,
      });
      expect(q.marks, w.marks);
    }
  });

  group('validator catches broken data', () {
    Map<String, dynamic> read(String p) =>
        jsonDecode(File(p).readAsStringSync()) as Map<String, dynamic>;
    final manifest = read(DemoSeed.manifestPath);
    final viva = read('${manifest['viva_file']}');

    List<String> problemsWith(void Function(Map<String, dynamic>) breakIt) {
      final unit = read('assets/demo/units/u1.json');
      breakIt(unit);
      return DemoSeed.fromJson(manifest, [unit], viva).validate();
    }

    test('duplicate id', () {
      final p = problemsWith((u) {
        final list = u['mcqs'] as List;
        list.add(Map<String, dynamic>.from(list.first as Map));
      });
      expect(p.join(), contains('duplicated id'));
    });

    test('unknown topic code', () {
      final p = problemsWith(
        (u) => ((u['mcqs'] as List).first as Map)['topic_code'] = 'bio-99.9',
      );
      expect(p.join(), contains('unknown topic code'));
    });

    test('MCQ without a single valid answer', () {
      final p = problemsWith(
        (u) => ((u['mcqs'] as List).first as Map)['answer'] = 7,
      );
      expect(p.join(), contains('is not an option'));
    });

    test('missing image asset', () {
      final unit = read('assets/demo/units/u1.json');
      final p = DemoSeed.fromJson(manifest, [
        unit,
      ], viva).validate(assetPaths: {'assets/demo/nothing.png'});
      expect(p.join(), contains('missing image'));
    });
  });
}
