import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/demo/demo_label.dart';
import 'package:brainbox_mobile/app/demo/demo_storage.dart';
import 'package:brainbox_mobile/features/visuals/presentation/widgets/visual_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('VisualImage shows a bundled asset for asset:// urls', (
    tester,
  ) async {
    const visual = Visual(
      id: 'demo-visual-1',
      title: 'Nephron',
      imageUrl: 'asset://demo/visuals/u5_nephron.png',
    );
    await tester.pumpWidget(
      const MaterialApp(home: VisualImage(visual: visual)),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<AssetImage>());
    expect(
      (image.image as AssetImage).assetName,
      'assets/demo/visuals/u5_nephron.png',
    );
  });

  testWidgets('a normal url still uses the network', (tester) async {
    const visual = Visual(
      id: 'v1',
      title: 'Real',
      imageUrl: 'https://example.com/a.png',
    );
    await tester.pumpWidget(
      const MaterialApp(home: VisualImage(visual: visual)),
    );
    final image = tester.widget<Image>(find.byType(Image));
    expect(image.image, isA<NetworkImage>());
  });

  testWidgets('the Demo data label is visible', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        debugShowCheckedModeBanner: false,
        home: DemoDataLabel(child: Scaffold(body: Text('screen'))),
      ),
    );
    expect(find.text('screen'), findsOneWidget);
    final banner = tester.widget<Banner>(find.byType(Banner));
    expect(banner.message, 'Demo data');
  });

  test('demo visual ids stay in memory, real ids are saved', () async {
    SharedPreferences.setMockInitialValues({});
    final store = DemoRecentVisualsStore();
    await store.add('real-1');
    await store.add('demo-visual-3');
    expect(await store.ids(), ['demo-visual-3', 'real-1']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getStringList('recent_visual_ids'), ['real-1']);
    expect(await DemoRecentVisualsStore().ids(), ['real-1']);
  });
}
