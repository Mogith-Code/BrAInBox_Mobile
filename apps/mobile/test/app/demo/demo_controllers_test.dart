import 'dart:typed_data';

import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/features/syllabus/data/learn_repository.dart';
import 'package:brainbox_mobile/features/upload/application/uploads_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_test_utils.dart';

void main() {
  test(
    'uploads controller: demo upload, summary, save to short notes',
    () async {
      final d = demoClient(
        replies: {
          'GET /learn/uploads': (200, {'items': [], 'total': 0}),
          'GET /learn/topics/t-uuid': (
            200,
            {'id': 't-uuid', 'code': 'bio-6.1'},
          ),
        },
      );
      final c = ProviderContainer(
        overrides: [
          apiClientProvider.overrideWithValue(d.client),
          learnPollIntervalProvider.overrideWithValue(Duration.zero),
        ],
      );
      addTearDown(c.dispose);
      final notifier = c.read(uploadsControllerProvider.notifier);
      final id = await notifier
          .startUpload(
            PickedUploadFile(
              name: 'Genetics revision notes.pdf',
              bytes: Uint8List.fromList(List.filled(1000, 1)),
              size: 1000,
            ),
            topicId: 't-uuid',
          )
          .timeout(const Duration(seconds: 10));
      expect(id, startsWith('demo-upload-'));
      final upload = await c.read(uploadDetailProvider(id!).future);
      expect(upload.status, UploadStatus.done);
      expect(upload.summary, contains('Mendel'));
      await notifier.saveToShortNotes(id);
      final note = await c
          .read(learnRepositoryProvider)
          .fetchNote('t-uuid', NoteType.short);
      expect(note?.id, startsWith('demo-note-'));
      expect(
        d.adapter.paths.where((p) => p.startsWith('POST')),
        isEmpty,
        reason: d.adapter.paths.join(', '),
      );
    },
  );
}
