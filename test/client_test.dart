import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:paidwork_ads/paidwork_ads.dart';
import 'package:test/test.dart';

void main() {
  late http.Request sent;

  PaidworkAds ads(Object? answer,
          {int status = 200, Map<String, String>? headers}) =>
      PaidworkAds(
        ' pwk_test_abc ',
        client: MockClient((request) async {
          sent = request;
          return http.Response.bytes(
            utf8.encode(answer is String ? answer : jsonEncode(answer)),
            status,
            headers: headers ?? const {},
          );
        }),
      );

  Map<String, Object?> body() => jsonDecode(sent.body) as Map<String, Object?>;

  test('sends the key in a header and does not follow redirects', () async {
    final client = ads({'balance_usd': '9.10', 'available_usd': '7.00'});
    final balance = await client.balance();
    expect(balance.availableUsd, '7.00');
    expect(balance.balanceUsd, '9.10');
    expect(client.isTest, isTrue);
    expect('${sent.url}', 'https://ads.paidwork.com/api/v1/balance');
    expect(sent.headers['Authorization'], 'Bearer pwk_test_abc');
    expect(sent.followRedirects, isFalse);
  });

  test('a wrong key or address is refused before a request', () {
    for (final key in ['', '  ', 'pwk\nx', 'pwk ł']) {
      expect(
        () => PaidworkAds(key),
        throwsA(isA<ArgumentError>()
            .having((e) => '$e', 'text', isNot(contains('pwk')))),
      );
    }
    final http = Uri.parse('http://example.com/api');
    expect(() => PaidworkAds('pwk_a', baseUrl: http), throwsArgumentError);
  });

  test('creates an ad campaign', () async {
    final campaign = await ads({
      'campaign': {
        'id': 'c1',
        'status': 'in_review',
        'kind': 'ad',
        'test': true,
        'completions': {'pending': 1, 'accepted': 2, 'rejected': 3},
      },
    }, status: 201)
        .createAdCampaign(
      type: 'leads',
      title: 'Create an account',
      instructions: 'Create an account and send a screenshot.',
      rewardUsd: '0.40',
      budgetUsd: '20.00',
      url: 'https://example.com',
      countries: ['US'],
      more: {'proof_files': 2, 'budget_usd': 'not this one'},
      idempotencyKey: 'order-1',
    );
    expect(campaign.id, 'c1');
    expect(campaign.isTest, isTrue);
    expect([campaign.pending, campaign.accepted, campaign.rejected], [1, 2, 3]);
    expect(sent.method, 'POST');
    expect(sent.headers['Idempotency-Key'], 'order-1');
    expect(body(), {
      'type': 'leads',
      'title': 'Create an account',
      'instructions': 'Create an account and send a screenshot.',
      'reward_per_action_usd': '0.40',
      'budget_usd': '20.00',
      'url': 'https://example.com',
      'countries': ['US'],
      'proof_files': 2,
    });
  });

  test('creates a campaign with tasks', () async {
    final campaign = await ads({
      'campaign': {
        'id': 'c2',
        'responses': {'accepted': 4},
      },
    }).createTaskCampaign(
      template: 'pairwise',
      title: 'Which is better?',
      instructions: 'Choose the better answer.',
      rewardUsd: '0.10',
      budgetUsd: '5.00',
      answersPerUnit: 3,
      units: [
        {'prompt': 'p', 'response_a': 'a', 'response_b': 'b'},
      ],
    );
    expect(campaign.accepted, 4);
    expect(campaign.pending, 0);
    expect(body()['responses_per_unit'], 3);
    expect(body()['reward_per_response_usd'], '0.10');
  });

  test('IDs and filters cannot change the address', () async {
    final page = await ads({
      'completions': [
        {
          'id': 'x',
          'status': 'accepted',
          'cost_usd': '0.40',
          'proof': {
            'files': ['https://ads.paidwork.com/a.png'],
            'link': null,
          },
        },
        {'id': 'y', 'status': 'rejected', 'rejection_reason': 'Blurry'},
      ],
      'next_after': 'n&1',
    }).completions('a/b?c', status: 'accepted', after: 'n&1');
    expect(
      '${sent.url}',
      'https://ads.paidwork.com/api/v1/campaigns/a%2Fb%3Fc/completions?status=accepted&after=n%261',
    );
    expect(page.nextAfter, 'n&1');
    expect(page.items.first.proofFiles,
        [Uri.parse('https://ads.paidwork.com/a.png')]);
    expect(page.items.first.proofLink, isNull);
    expect(page.items.last.proofFiles, isEmpty);
    expect(page.items.last.rejectionReason, 'Blurry');
    for (final id in ['', '.', '..']) {
      await expectLater(ads(const {}).campaign(id), throwsArgumentError);
    }
  });

  test('a question and its answer', () async {
    final question = await ads({
      'ask': {
        'id': 'q',
        'status': 'done',
        'consensus': {
          'state': 'agreed',
          'answer': 'Tak',
          'answer_text': 'Tak, żółty',
          'agreement_percent': 80,
        },
      },
    }).question('q', minAgreementPercent: 70);
    expect(question.answer, 'Tak, żółty');
    expect(question.agreed, isTrue);
    expect(question.agreementPercent, 80);
    expect(sent.url.query, 'min_agreement_percent=70');

    final open = await ads({
      'ask': {'id': 'q', 'status': 'open'},
    }).ask(
      'Which one?',
      ['A', 'B'],
      people: 5,
      imageUrl: 'https://example.com/a.jpg',
    );
    expect(open.answer, isNull);
    expect(open.agreed, isFalse);
    expect(open.agreementPercent, 0);
    expect(body()['people'], 5);
    expect(body()['image_url'], 'https://example.com/a.jpg');
    expect(body()['reward_usd'], '0.10');
  });

  test('answers, events and the link to add funds', () async {
    final answers = await ads({
      'results': [
        {
          'id': 'r',
          'unit_id': 'u',
          'answer': {'choice': 'b'},
        },
      ],
      'next_after': null,
    }).answers('c');
    expect(answers.items.single.choice, 'b');
    expect(answers.nextAfter, isNull);

    final events = await ads({
      'events': [
        {
          'id': 'e',
          'type': 'completion.accepted',
          'data': {'campaign_id': 'c'},
        },
      ],
      'next_after': 'e',
    }).events(types: ['completion.accepted', 'campaign.approved']);
    expect(events.items.single.campaignId, 'c');
    expect(sent.url.queryParameters['types'],
        'completion.accepted,campaign.approved');

    final link = await ads({
      'checkout_url': 'https://checkout.example/x',
    }).topUpLink(50);
    expect(link.host, 'checkout.example');
  });

  test('errors of the API', () async {
    final refused = ads(
      {
        'error': {
          'code': 'rate_limited',
          'message': 'Slow down.',
          'field': 'x',
          'request_id': 'r1',
        },
      },
      status: 429,
      headers: {'retry-after': '7'},
    ).me();
    await expectLater(
      refused,
      throwsA(
        isA<PaidworkAdsException>()
            .having((e) => e.statusCode, 'statusCode', 429)
            .having((e) => e.code, 'code', 'rate_limited')
            .having(
                (e) => e.retryAfter, 'retryAfter', const Duration(seconds: 7))
            .having((e) => '$e', 'text',
                'PaidworkAdsException(429 rate_limited): Slow down. [field: x] [request: r1]'),
      ),
    );
    for (final (answer, status) in [
      ('<html>', 502),
      ('<html>', 200),
      ('[]', 200),
      ('', 301)
    ]) {
      await expectLater(
        ads(answer, status: status).me(),
        throwsA(
          isA<PaidworkAdsException>()
              .having((e) => e.code, 'code', 'unexpected_answer')
              .having((e) => e.statusCode, 'statusCode', status),
        ),
      );
    }
  });
}
