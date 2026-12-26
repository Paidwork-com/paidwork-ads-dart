import 'dart:convert';

import 'package:paidwork_ads/paidwork_ads.dart';
import 'package:test/test.dart';

void main() {
  // Signed by the server of Paidwork Ads.
  const secret = 'example-signing-key';
  const signature =
      't=1800000000,v1=ad60e9635ea83ce20a33ac9b70806e57976e9ec73fbc68884afed479206531d8';
  final body = utf8.encode(
    '{"type":"completion.accepted","note":"zażółć"}',
  );
  final sentAt = DateTime.fromMillisecondsSinceEpoch(1800000000 * 1000);

  bool verify({
    List<int>? b,
    String? s = signature,
    String key = secret,
    Duration late = Duration.zero,
  }) =>
      PaidworkAdsWebhook.verify(
        body: b ?? body,
        signature: s,
        secret: key,
        now: sentAt.add(late),
      );

  test('a real call', () {
    expect(verify(), isTrue);
    expect(verify(late: const Duration(minutes: 5)), isTrue);
  });

  test('anything else is refused', () {
    expect(verify(late: const Duration(minutes: 5, seconds: 1)), isFalse);
    expect(verify(late: const Duration(minutes: -6)), isFalse);
    expect(verify(b: [...body, 32]), isFalse);
    expect(verify(key: 'other'), isFalse);
    expect(verify(s: null), isFalse);
    expect(verify(s: ''), isFalse);
    expect(verify(s: signature.replaceFirst('t=18', 't=19')), isFalse);
    expect(verify(s: '$signature,v1=${'0' * 64}'), isFalse);
    expect(() => verify(key: ''), throwsArgumentError);
  });
}
