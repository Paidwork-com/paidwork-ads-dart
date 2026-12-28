import 'dart:convert';

import 'package:http/http.dart' as http;

import 'exception.dart';
import 'models.dart';

/// Client for the Paidwork Ads API.
///
/// The key can spend the money of the account: keep it on your server or your own computer, never inside an app
/// or a page that other people get. Keys that start with `pwk_test_` work in test mode: nobody sees the campaigns
/// and nothing is charged.
class PaidworkAds {
  /// [apiKey] comes from Settings > API keys on ads.paidwork.com.
  ///
  /// [client] is closed by [close] only when you did not pass your own.
  PaidworkAds(
    String apiKey, {
    Uri? baseUrl,
    http.Client? client,
    this.timeout = const Duration(seconds: 60),
  })  : _key = apiKey.trim(),
        _base = baseUrl ?? Uri.parse('https://ads.paidwork.com/api/v1'),
        _client = client ?? http.Client(),
        _ownClient = client == null {
    if (!RegExp(r'^[\x21-\x7e]+$').hasMatch(_key)) {
      // The key itself is not repeated here, so it cannot end up in a log.
      throw ArgumentError('The API key is empty or has a wrong character.');
    }
    if (_base.scheme != 'https') {
      throw ArgumentError.value(_base, 'baseUrl', 'must start with https');
    }
  }

  final String _key;
  final Uri _base;
  final http.Client _client;
  final bool _ownClient;

  /// How long to wait for one answer.
  final Duration timeout;

  /// True when the key works in test mode.
  bool get isTest => _key.startsWith('pwk_test_');

  /// Frees the connections. Do not use the object afterwards.
  void close() {
    if (_ownClient) _client.close();
  }

  /// The account, the scopes of the key and its spending limits.
  Future<Map<String, Object?>> me() => send('GET', ['me']);

  /// How much money there is.
  Future<PaidworkAdsBalance> balance() async =>
      PaidworkAdsBalance(await send('GET', ['balance']));

  /// A link where the owner of the account can add funds. Nothing is charged until they pay there.
  Future<Uri> topUpLink(int amountUsd, {String? idempotencyKey}) async {
    final answer = await send(
      'POST',
      ['balance', 'top-ups'],
      body: {'amount_usd': amountUsd},
      idempotencyKey: idempotencyKey,
    );
    return Uri.parse('${answer['checkout_url']}');
  }

  /// Your campaigns, newest first.
  Future<PaidworkAdsPage<PaidworkAdsCampaign>> campaigns({
    int? limit,
    String? after,
  }) async =>
      _page(
        await send('GET', ['campaigns'],
            query: {'limit': limit, 'after': after}),
        'campaigns',
        PaidworkAdsCampaign.new,
      );

  /// One campaign with its numbers.
  Future<PaidworkAdsCampaign> campaign(String id) async =>
      _campaign(await send('GET', ['campaigns', id]));

  /// Creates a campaign where people open your link, do something and send proof. It starts in review.
  ///
  /// [type] is `traffic`, `leads`, `sales`, `engagement` or `jobs`. Say in [instructions] what to do and what the
  /// proof must show. Amounts are US dollars as text, for example `0.40`. [proof] is `screenshot`, `video`, `link`
  /// or `event`. [countries] are two-letter codes. [more] has any other field from the API reference.
  ///
  /// Send the same [idempotencyKey] when you try again, and no second campaign is made.
  Future<PaidworkAdsCampaign> createAdCampaign({
    required String type,
    required String title,
    required String instructions,
    required String rewardUsd,
    required String budgetUsd,
    String? url,
    String? proof,
    List<String>? countries,
    List<String>? languages,
    Map<String, Object?> more = const {},
    String? idempotencyKey,
  }) async =>
      _campaign(
        await send(
          'POST',
          ['campaigns'],
          body: {
            ...more,
            'type': type,
            'title': title,
            'instructions': instructions,
            'reward_per_action_usd': rewardUsd,
            'budget_usd': budgetUsd,
            if (url != null) 'url': url,
            if (proof != null) 'proof': proof,
            if (countries != null) 'countries': countries,
            if (languages != null) 'languages': languages,
          },
          idempotencyKey: idempotencyKey,
        ),
      );

  /// Creates a campaign where people compare two answers or pick a label. It starts in review.
  ///
  /// [template] is `pairwise` (units with `prompt`, `response_a` and `response_b`) or `classification` (units with
  /// `prompt` and `choices`). A unit can have a picture above the question (`image_url`), and in `pairwise` the answers
  /// can be pictures (`response_a_image_url`, `response_b_image_url`): public addresses of JPG, PNG, WebP or GIF files.
  /// Amounts are US dollars as text, for example `0.10`.
  Future<PaidworkAdsCampaign> createTaskCampaign({
    required String template,
    required String title,
    required String instructions,
    required String rewardUsd,
    required String budgetUsd,
    required List<Map<String, Object?>> units,
    int? answersPerUnit,
    List<String>? countries,
    List<String>? languages,
    String? idempotencyKey,
  }) async =>
      _campaign(
        await send(
          'POST',
          ['campaigns'],
          body: {
            'template': template,
            'title': title,
            'instructions': instructions,
            'reward_per_response_usd': rewardUsd,
            'budget_usd': budgetUsd,
            'units': units,
            if (answersPerUnit != null) 'responses_per_unit': answersPerUnit,
            if (countries != null) 'countries': countries,
            if (languages != null) 'languages': languages,
          },
          idempotencyKey: idempotencyKey,
        ),
      );

  /// Changes what the campaign may spend, in US dollars as text.
  Future<PaidworkAdsCampaign> setBudget(String id, String budgetUsd) async =>
      _campaign(
        await send('PATCH', ['campaigns', id], body: {'budget_usd': budgetUsd}),
      );

  /// Stops new people from starting.
  Future<void> pauseCampaign(String id) =>
      send('POST', ['campaigns', id, 'pause']);

  /// Lets people start again. A campaign with a link is reviewed again first, so its status is `in_review` for a while.
  Future<void> resumeCampaign(String id) =>
      send('POST', ['campaigns', id, 'resume']);

  /// Deletes a campaign for good. Refused while work waits for a decision.
  Future<void> deleteCampaign(String id) => send('DELETE', ['campaigns', id]);

  /// Test keys only: approves the campaign and adds up to [count] made-up results.
  Future<PaidworkAdsCampaign> simulate(String id, {int count = 5}) async =>
      _campaign(
        await send(
          'POST',
          ['campaigns', id, 'simulate'],
          body: {'count': count},
        ),
      );

  /// What people did in an ad campaign, oldest first. [status] is `pending`, `accepted` or `rejected`.
  Future<PaidworkAdsPage<PaidworkAdsCompletion>> completions(
    String campaignId, {
    String? status,
    int? limit,
    String? after,
  }) async =>
      _page(
        await send(
          'GET',
          ['campaigns', campaignId, 'completions'],
          query: {'status': status, 'limit': limit, 'after': after},
        ),
        'completions',
        PaidworkAdsCompletion.new,
      );

  /// What people answered in a campaign with tasks, oldest first. [status] is `pending`, `accepted` or `rejected`.
  Future<PaidworkAdsPage<PaidworkAdsAnswer>> answers(
    String campaignId, {
    String? status,
    int? limit,
    String? after,
  }) async =>
      _page(
        await send(
          'GET',
          ['campaigns', campaignId, 'results'],
          query: {'status': status, 'limit': limit, 'after': after},
        ),
        'results',
        PaidworkAdsAnswer.new,
      );

  /// Asks [people] (1-20) one question with 2 to 6 [options]. Every accepted answer costs [rewardUsd].
  ///
  /// [imageUrl] is a picture shown above the question: a public address of a JPG, PNG, WebP or GIF up to 10 MB.
  /// People need minutes to hours: read the answer later with [question].
  Future<PaidworkAdsQuestion> ask(
    String question,
    List<String> options, {
    int people = 3,
    String rewardUsd = '0.10',
    String? context,
    String? imageUrl,
    int? deadlineMinutes,
    List<String>? countries,
    List<String>? languages,
    String? idempotencyKey,
  }) async =>
      _question(
        await send(
          'POST',
          ['ask'],
          body: {
            'question': question,
            'options': options,
            'people': people,
            'reward_usd': rewardUsd,
            if (context != null) 'context': context,
            if (imageUrl != null) 'image_url': imageUrl,
            if (deadlineMinutes != null) 'deadline_minutes': deadlineMinutes,
            if (countries != null) 'countries': countries,
            if (languages != null) 'languages': languages,
          },
          idempotencyKey: idempotencyKey,
        ),
      );

  /// The state of a question and the answer most people chose.
  Future<PaidworkAdsQuestion> question(
    String id, {
    int? minAgreementPercent,
  }) async =>
      _question(
        await send(
          'GET',
          ['ask', id],
          query: {'min_agreement_percent': minAgreementPercent},
        ),
      );

  /// Numbers of all campaigns or one, for the last [days] (7, 30 or 90).
  Future<Map<String, Object?>> analytics({int days = 30, String? campaignId}) =>
      send(
        'GET',
        ['analytics'],
        query: {'range': days, 'campaign_id': campaignId},
      );

  /// Decisions on your campaigns. Without [after] the newest ones; with it, what happened since, oldest first.
  ///
  /// Test keys have no events.
  Future<PaidworkAdsPage<PaidworkAdsEvent>> events({
    String? after,
    int? limit,
    List<String>? types,
    String? campaignId,
  }) async =>
      _page(
        await send(
          'GET',
          ['events'],
          query: {
            'after': after,
            'limit': limit,
            'types': types?.join(','),
            'campaign_id': campaignId,
          },
        ),
        'events',
        PaidworkAdsEvent.new,
      );

  /// Any other endpoint of the API: https://ads.paidwork.com/developers/reference
  ///
  /// [path] has the parts of the address, for example `['campaigns', id, 'funnel']`. Throws a
  /// [PaidworkAdsException] when the API refuses.
  Future<Map<String, Object?>> send(
    String method,
    List<String> path, {
    Map<String, Object?> query = const {},
    Object? body,
    String? idempotencyKey,
  }) async {
    if (path.any((p) => p.isEmpty || p == '.' || p == '..')) {
      throw ArgumentError.value(path, 'path', 'has an empty or wrong part');
    }
    final given = {
      for (final MapEntry(:key, :value) in query.entries)
        if (value != null) key: '$value',
    };
    final request = http.Request(
      method,
      _base.replace(
        pathSegments: [
          ..._base.pathSegments.where((p) => p.isNotEmpty),
          ...path,
        ],
        queryParameters: given.isEmpty ? null : given,
      ),
    )
      // The key must not follow a redirect to another address.
      ..followRedirects = false
      ..headers['Authorization'] = 'Bearer $_key'
      ..headers['Accept'] = 'application/json';
    if (idempotencyKey != null) {
      request.headers['Idempotency-Key'] = idempotencyKey;
    }
    if (body != null) {
      request.headers['Content-Type'] = 'application/json; charset=utf-8';
      request.bodyBytes = utf8.encode(jsonEncode(body));
    }
    final response = await _client
        .send(request)
        .then(http.Response.fromStream)
        .timeout(timeout);

    Object? answer;
    try {
      answer = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      answer = null;
    }
    final ok = response.statusCode >= 200 && response.statusCode < 300;
    if (ok && answer is Map<String, Object?>) return answer;

    final error = switch (answer) {
      {'error': final Map<String, Object?> e} => e,
      _ => const <String, Object?>{},
    };
    final wait = int.tryParse(response.headers['retry-after'] ?? '');
    throw PaidworkAdsException(
      response.statusCode,
      error['code']?.toString() ?? 'unexpected_answer',
      error['message']?.toString() ?? 'The API did not answer as expected.',
      field: error['field']?.toString(),
      requestId:
          error['request_id']?.toString() ?? response.headers['x-request-id'],
      retryAfter: wait == null ? null : Duration(seconds: wait),
      error: error,
    );
  }

  static Map<String, Object?> _object(Map<String, Object?> json, String key) =>
      switch (json[key]) {
        final Map<String, Object?> m => m,
        _ => throw FormatException('No "$key" in the answer of the API'),
      };

  static PaidworkAdsCampaign _campaign(Map<String, Object?> json) =>
      PaidworkAdsCampaign(_object(json, 'campaign'));

  static PaidworkAdsQuestion _question(Map<String, Object?> json) =>
      PaidworkAdsQuestion(_object(json, 'ask'));

  static PaidworkAdsPage<T> _page<T>(
    Map<String, Object?> json,
    String key,
    T Function(Map<String, Object?>) make,
  ) =>
      PaidworkAdsPage([
        for (final item in json[key] as List<Object?>? ?? const [])
          make(item! as Map<String, Object?>),
      ], json['next_after'] as String?);
}
