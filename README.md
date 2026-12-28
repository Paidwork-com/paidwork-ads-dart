# paidwork_ads

[![pub.dev](https://img.shields.io/pub/v/paidwork_ads?label=pub.dev&logo=dart&logoColor=white)](https://pub.dev/packages/paidwork_ads)

Client for the [Paidwork Ads](https://ads.paidwork.com) API in Dart. Real people visit your site, sign up, install your
app or answer a question, and you pay only for accepted work.

```
dart pub add paidwork_ads
```

## Create a campaign

Make a key in Paidwork Ads under Settings > API keys. Start with a test key (`pwk_test_...`): nobody sees the campaign
and nothing is charged.

```dart
import 'dart:io';

import 'package:paidwork_ads/paidwork_ads.dart';

final ads = PaidworkAds(Platform.environment['PAIDWORK_ADS_KEY']!);

final campaign = await ads.createAdCampaign(
  type: 'leads',
  title: 'Create a free account in our app',
  instructions: 'Open the link and create a free account. '
      'Send a screenshot of the page you see after you sign in.',
  url: 'https://example.com/signup',
  rewardUsd: '0.40',
  budgetUsd: '20.00',
  countries: ['US', 'GB'],
);
```

Every campaign is reviewed before people see it. Then read what they did:

```dart
String? after;
do {
  final page = await ads.completions(campaign.id, status: 'accepted', after: after);
  for (final completion in page.items) {
    print('${completion.costUsd} ${completion.proofFiles}');
  }
  after = page.nextAfter;
} while (after != null);
```

## Ask people a question

```dart
final question = await ads.ask(
  'Which name is easier to remember?',
  ['Block Fox', 'Cube Panda'],
  people: 5,
);

// People need minutes to hours, so read it later.
final result = await ads.question(question.id);
print('${result.answer} (${result.agreementPercent}%)');
```

Add `imageUrl` with a public address to show a picture above the question.

## Check a webhook

```dart
final real = PaidworkAdsWebhook.verify(
  body: rawBody, // the bytes exactly as they came
  signature: request.headers.value('Paidwork-Signature'),
  secret: Platform.environment['PAIDWORK_ADS_WEBHOOK_SECRET']!,
);
```

## Good to know

- **Keep the key on your server.** It can spend the money of your account, so never put it in a mobile app or a web
  page. Set spending limits on the key.
- Amounts are US dollars as text, for example `'0.40'`, so nothing is rounded.
- Send the same `idempotencyKey` when you try again after a lost connection, and no second campaign is made.
- When the API refuses, you get a `PaidworkAdsException` with `code`, `message` and `field`.
- `ads.send('GET', ['campaigns', id, 'funnel'])` calls any other endpoint from the
  [API reference](https://ads.paidwork.com/developers/reference). Every object has all its fields in `json`.

To reward people in your own Flutter app, see [paidwork_connect](https://pub.dev/packages/paidwork_connect).
