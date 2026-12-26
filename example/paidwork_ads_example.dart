import 'dart:io';

import 'package:paidwork_ads/paidwork_ads.dart';

/// Run it with a test key, so nobody sees the campaign and nothing is charged:
///
///     PAIDWORK_ADS_KEY=pwk_test_... dart run example/paidwork_ads_example.dart
Future<void> main() async {
  final ads = PaidworkAds(Platform.environment['PAIDWORK_ADS_KEY'] ?? '');
  if (!ads.isTest) {
    stderr.writeln('Use a key that starts with pwk_test_.');
    exitCode = 1;
    return;
  }

  try {
    final balance = await ads.balance();
    print('Available: \$${balance.availableUsd}');

    // People open your link, create an account and send a screenshot.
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
    print('Campaign ${campaign.id}: ${campaign.status}');

    // Test mode only: a review and three made-up results.
    await ads.simulate(campaign.id, count: 3);
    final page = await ads.completions(campaign.id);
    for (final completion in page.items) {
      print('${completion.status}, cost \$${completion.costUsd}');
    }

    // Ask people one question.
    final question = await ads.ask(
      'Which name is easier to remember?',
      ['Block Fox', 'Cube Panda'],
      people: 5,
      context: 'It is a puzzle game for phones.',
    );
    await ads.simulate(question.id, count: 5);
    final result = await ads.question(question.id);
    print('${result.answer} (${result.agreementPercent}%)');
  } on PaidworkAdsException catch (e) {
    print(e);
    exitCode = 1;
  } finally {
    ads.close();
  }
}
