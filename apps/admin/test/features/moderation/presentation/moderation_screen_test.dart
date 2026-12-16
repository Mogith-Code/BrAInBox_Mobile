import 'package:brainbox_admin/features/moderation/data/moderation_repository.dart';
import 'package:brainbox_admin/features/moderation/domain/moderation_models.dart';
import 'package:brainbox_admin/features/moderation/presentation/moderation_screen.dart';
import 'package:brainbox_core/brainbox_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RefusingRepository extends FakeModerationRepository {
  @override
  Future<void> deleteGroup(String groupId) async => throw const ApiException(
    code: 'GROUP_PROTECTED',
    message: "General and the unit groups can't be deleted",
    statusCode: 409,
  );
}

Future<FakeModerationRepository> _pump(
  WidgetTester tester, [
  FakeModerationRepository? repository,
]) async {
  tester.view.physicalSize = const Size(1400, 1100);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final repo = repository ?? FakeModerationRepository();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [moderationRepositoryProvider.overrideWithValue(repo)],
      child: const MaterialApp(
        home: Scaffold(
          body: Padding(padding: EdgeInsets.all(16), child: ModerationScreen()),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return repo;
}

void main() {
  test("reads today's visual reports from the backend", () {
    final item = ModerationItem.fromJson({
      'id': 'r1',
      'visual_id': 'v1',
      'reason': 'wrong_label',
      'status': 'pending',
      'target_type': 'visual',
      'reported_by': 'u1',
      'visual_title': 'Nephron',
      'created_at': '2026-11-01T10:00:00Z',
    });
    expect(item.targetType, ReportTarget.visual);
    expect(item.visualTitle, 'Nephron');
    expect(item.reportCount, 1);
  });

  testWidgets('shows the queue with AI flags and the groups', (tester) async {
    await _pump(tester);

    expect(find.text('Community moderation'), findsOneWidget);
    expect(find.text('4 reported · 6 study groups'), findsOneWidget);
    expect(find.textContaining('leaked 2026 papers'), findsOneWidget);
    expect(find.text('AI flag: Spam / external link · 96%'), findsOneWidget);
    expect(find.text('3 student reports'), findsOneWidget);
    expect(find.text('Exam stress & tips'), findsOneWidget);
    expect(find.text('No moderator'), findsOneWidget);
  });

  testWidgets('Remove takes the report out of the queue', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('Remove').first);
    await tester.pumpAndSettle();

    expect(find.textContaining('leaked 2026 papers'), findsNothing);
    expect(find.text('Removed.'), findsOneWidget);
  });

  testWidgets('New group adds it to the list', (tester) async {
    await _pump(tester);

    await tester.tap(find.text('New group'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Unit 7 · Molecular');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.text('Unit 7 · Molecular'), findsOneWidget);
  });

  test('a group can only be deleted when the backend says so', () {
    final json = {'id': 'g1', 'name': 'General', 'members': 0};
    expect(StudyGroup.fromJson(json).canDelete, isFalse);
    expect(
      StudyGroup.fromJson({...json, 'can_delete': true}).canDelete,
      isTrue,
    );
  });

  testWidgets('only deletable groups have a delete button', (tester) async {
    await _pump(tester);

    expect(find.byTooltip('Delete Exam stress & tips'), findsOneWidget);
    expect(find.byTooltip('Delete Unit 6 · Genetics'), findsNothing);
  });

  testWidgets('Delete asks first, then removes the group', (tester) async {
    final repo = await _pump(tester);
    final button = find.byTooltip('Delete Exam stress & tips');

    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.textContaining('This group has 640 members'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await repo.groups(), hasLength(6));

    await tester.tap(button);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();
    expect(find.text('Exam stress & tips'), findsNothing);
    expect(find.text('Group "Exam stress & tips" deleted.'), findsOneWidget);
    expect(await repo.groups(), hasLength(5));
  });

  testWidgets('a failed delete keeps the group and says why', (tester) async {
    await _pump(tester, _RefusingRepository());

    await tester.tap(find.byTooltip('Delete Exam stress & tips'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete group'));
    await tester.pumpAndSettle();

    expect(find.text('Exam stress & tips'), findsOneWidget);
    expect(
      find.text("General and the unit groups can't be deleted"),
      findsOneWidget,
    );
  });
}
