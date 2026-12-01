import 'package:brainbox_mobile/app/demo/demo_marker.dart';
import 'package:brainbox_mobile/app/demo/demo_matcher.dart';
import 'package:brainbox_mobile/app/demo/demo_seed.dart';
import 'package:flutter_test/flutter_test.dart';

import 'demo_test_utils.dart';

void main() {
  final seed = loadSeedFromDisk();
  final matcher = DemoMatcher(seed);

  DemoMatch<DemoAsk> ask(String q, {String? topic}) => matcher.best<DemoAsk>(
    q,
    seed.asks,
    title: (a) => a.question,
    aliases: (a) => a.aliases,
    keywords: (a) => a.keywords,
    topicCode: topic,
  )!;

  group('normalisation', () {
    test('case, punctuation and plurals', () {
      expect(DemoMatcher.normalize('What are ARTERIES?'), 'artery');
      expect(
        DemoMatcher.normalize('Cells, enzymes & genes!'),
        'cell enzyme gene',
      );
    });
    test('one typo in a long word still matches', () {
      expect(DemoMatcher.similar('osmosis', 'osmossis'), isTrue);
      expect(DemoMatcher.similar('cell', 'call'), isFalse);
    });
  });

  group('Ask BrAInBox matching', () {
    test('exact question', () {
      final m = ask('What is osmosis?');
      expect(m.item.id, 'demo-ask-u2-1');
      expect(m.strong, isTrue);
    });
    test('paraphrase', () {
      final m = ask('can you explain how water moves by osmosis');
      expect(m.item.topicCode, 'bio-2.8');
      expect(m.strong, isTrue);
    });
    test('typo-like input', () {
      final m = ask('wat is osmossis');
      expect(m.item.topicCode, 'bio-2.8');
    });
    test('selected topic breaks ties', () {
      final m = ask('explain this topic simply', topic: 'bio-6.6');
      expect(m.item.topicCode, 'bio-6.6');
    });
    test('weak biology prompt is not strong', () {
      final m = ask('tell me something about plants please');
      expect(m.strong, isFalse);
    });
    test('same input gives the same result', () {
      expect(
        ask('how do vaccines work').item.id,
        ask('how do vaccines work').item.id,
      );
    });
  });

  group('biology detection', () {
    test('biology prompts', () {
      expect(matcher.isBiology('structure of the nephron'), isTrue);
      expect(matcher.isBiology('photosynthsis in leaves'), isTrue);
    });
    test('clearly not biology', () {
      expect(matcher.isBiology('Who won the cricket world cup?'), isFalse);
      expect(matcher.isBiology('write python code to sort a list'), isFalse);
      expect(matcher.isBiology('capital of France'), isFalse);
    });
  });

  test('post topic suggestion picks a real topic', () {
    final t = matcher.bestTopic(
      'I am confused about Punnett squares in a dihybrid cross',
    );
    expect(t?.code, 'bio-6.2');
    expect(matcher.bestTopic('random words here'), isNull);
  });

  group('marking', () {
    for (final w in seed.written.where((w) => w.id.startsWith('demo-viva-'))) {
      test('${w.id}: good > partial > poor > empty', () {
        double score(String a) => DemoMarker.total(DemoMarker.mark(w, a));
        final good = score(w.samples['good']!);
        final partial = score(w.samples['partial']!);
        final poor = score(w.samples['poor']!);
        final empty = score('');
        expect(good, greaterThan(partial));
        expect(partial, greaterThan(poor));
        expect(poor, greaterThanOrEqualTo(empty));
        expect(empty, 0);
        expect(good, greaterThanOrEqualTo(w.marks * 0.7));
        expect(poor, lessThanOrEqualTo(w.marks * 0.2));
      });
    }

    test('irrelevant answer scores low', () {
      final w = seed.written.firstWhere((w) => w.id == 'demo-viva-1');
      final s = DemoMarker.total(
        DemoMarker.mark(
          w,
          'The cricket match was played in Colombo yesterday.',
        ),
      );
      expect(s, 0);
    });
  });
}
