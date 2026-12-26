import 'dart:convert';

import 'package:crypto/crypto.dart';

/// Checks that a webhook call really comes from Paidwork Ads.
abstract final class PaidworkAdsWebhook {
  static final _header = RegExp(r'^t=(\d{1,12}),v1=([a-f0-9]{64})$');

  /// True when [signature] (the `Paidwork-Signature` header) fits [body] and is not older than [tolerance].
  ///
  /// [body] is the raw request body, exactly as it came: do not decode and encode it again.
  /// [secret] was shown once, when the webhook was created.
  static bool verify({
    required List<int> body,
    required String? signature,
    required String secret,
    Duration tolerance = const Duration(minutes: 5),
    DateTime? now,
  }) {
    if (secret.isEmpty) {
      throw ArgumentError.value('', 'secret', 'is empty');
    }
    final match = _header.firstMatch(signature ?? '');
    if (match == null) return false;
    final time = int.parse(match[1]!);
    final seconds = (now ?? DateTime.now()).millisecondsSinceEpoch ~/ 1000;
    if ((seconds - time).abs() > tolerance.inSeconds) return false;
    final expected = Hmac(
      sha256,
      utf8.encode(secret),
    ).convert([...utf8.encode('$time.'), ...body]).toString();
    final given = match[2]!;
    // Compares every character, so the time says nothing about the signature.
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= expected.codeUnitAt(i) ^ given.codeUnitAt(i);
    }
    return difference == 0;
  }
}
