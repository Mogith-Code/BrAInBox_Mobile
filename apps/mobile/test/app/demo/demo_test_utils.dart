import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:brainbox_core/brainbox_core.dart';
import 'package:brainbox_mobile/app/demo/demo_ai_interceptor.dart';
import 'package:brainbox_mobile/app/demo/demo_engine.dart';
import 'package:brainbox_mobile/app/demo/demo_mode.dart';
import 'package:brainbox_mobile/app/demo/demo_seed.dart';
import 'package:dio/dio.dart';

/// Reads the bundled demo files straight from `assets/demo` (tests run in
/// apps/mobile).
DemoSeed loadSeedFromDisk() {
  Map<String, dynamic> read(String path) =>
      jsonDecode(File(path).readAsStringSync()) as Map<String, dynamic>;
  final manifest = read(DemoSeed.manifestPath);
  return DemoSeed.fromJson(manifest, [
    for (final p in manifest['unit_files'] as List) read('$p'),
  ], read('${manifest['viva_file']}'));
}

/// Every file under assets/demo, as asset paths.
Set<String> demoAssetPaths() => {
  for (final f in Directory('assets/demo').listSync(recursive: true))
    if (f is File) f.path.replaceAll(r'\', '/'),
};

/// The real network, replaced: records every request that reaches it.
class RecordingAdapter implements HttpClientAdapter {
  RecordingAdapter([this.replies = const {}]);

  /// "GET /path" -> (status, json body). Unknown requests get 200 `{}`.
  final Map<String, (int, Object?)> replies;
  final List<RequestOptions> calls = [];

  List<String> get paths => [for (final c in calls) '${c.method} ${c.path}'];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    calls.add(options);
    final (status, body) =
        replies['${options.method} ${options.path}'] ??
        (200, <String, dynamic>{});
    return ResponseBody.fromString(
      jsonEncode(body),
      status,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

/// A clock tests can move forward.
class TestClock {
  DateTime now = DateTime.utc(2026, 11, 24, 9);
  void advance(Duration d) => now = now.add(d);
}

/// An [ApiClient] with the demo interceptor in front of [adapter].
({ApiClient client, DemoEngine engine, RecordingAdapter adapter}) demoClient({
  DemoSeed? seed,
  Map<String, (int, Object?)> replies = const {},
  DemoTiming timing = DemoTiming.instant,
}) {
  final engine = DemoEngine(seed ?? loadSeedFromDisk(), timing: timing);
  final adapter = RecordingAdapter(replies);
  final dio = Dio(BaseOptions(baseUrl: 'http://test.local/api/v1'))
    ..httpClientAdapter = adapter;
  final client = ApiClient(
    dio: dio,
    getIdToken: ({bool forceRefresh = false}) async => 'test-token',
    leadingInterceptors: [DemoAiInterceptor(engine)],
  );
  engine.realGet = demoRealGet(client.dio);
  return (client: client, engine: engine, adapter: adapter);
}
