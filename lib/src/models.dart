/// One page of a list.
class PaidworkAdsPage<T> {
  /// Made by the client.
  const PaidworkAdsPage(this.items, this.nextAfter);

  /// The items of this page.
  final List<T> items;

  /// Send it as `after` to get the next page. Null on the last page.
  final String? nextAfter;
}

/// An object from the API. [json] has every field, also the ones without a getter here.
abstract base class PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsObject(this.json);

  /// The object as the API sent it.
  final Map<String, Object?> json;

  String _text(String key) => json[key]?.toString() ?? '';
  String? _textOrNull(String key) => json[key]?.toString();
  int _count(String group, String key) =>
      switch (json[group]) {
        final Map<String, Object?> m => m[key] as int?,
        _ => null,
      } ??
      0;

  @override
  String toString() => '$runtimeType $json';
}

/// Money on the account. Amounts are US dollars with 2 decimals, as text, so that nothing is rounded.
final class PaidworkAdsBalance extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsBalance(super.json);

  /// The whole balance.
  String get balanceUsd => _text('balance_usd');

  /// Held for tasks that people have started.
  String get reservedUsd => _text('reserved_usd');

  /// What new work can still spend.
  String get availableUsd => _text('available_usd');
}

/// A campaign.
final class PaidworkAdsCampaign extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsCampaign(super.json);

  /// Its ID.
  String get id => _text('id');

  /// `in_review`, `active`, `paused`, `rejected` or `closed`.
  String get status => _text('status');

  /// `ad` (people open your link and send proof) or `tasks` (people answer).
  String get kind => _text('kind');

  /// Its title.
  String get title => _text('title');

  /// True when it was made with a test key: nobody sees it and nothing is charged.
  bool get isTest => json['test'] == true;

  /// What it may spend, in US dollars.
  String get budgetUsd => _text('budget_usd');

  /// What it has spent, in US dollars.
  String get spentUsd => _text('spent_usd');

  /// True when the review waits for money on the balance.
  bool get needsFunds => json['needs_funds'] == true;

  /// Why it was refused, when it was.
  String? get rejectionReason => _textOrNull('rejection_reason');

  /// Accepted actions or answers.
  int get accepted => _work('accepted');

  /// Actions or answers that wait for a decision.
  int get pending => _work('pending');

  /// Refused actions or answers. You do not pay for them.
  int get rejected => _work('rejected');

  int _work(String key) =>
      _count(json['completions'] is Map ? 'completions' : 'responses', key);
}

/// What one person did in an ad campaign.
final class PaidworkAdsCompletion extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsCompletion(super.json);

  /// Its ID.
  String get id => _text('id');

  /// `pending`, `accepted` or `rejected`.
  String get status => _text('status');

  /// What you paid, in US dollars.
  String get costUsd => _text('cost_usd');

  /// Links to the screenshots or the recording. They work only for a short time.
  List<Uri> get proofFiles => switch (json['proof']) {
        {'files': final List<Object?> files} => [
            for (final f in files) Uri.parse('$f'),
          ],
        _ => const [],
      };

  /// The link a person sent as proof.
  String? get proofLink => switch (json['proof']) {
        {'link': final String link} => link,
        _ => null,
      };

  /// Why it was refused, when it was.
  String? get rejectionReason => _textOrNull('rejection_reason');
}

/// One answer in a campaign with tasks.
final class PaidworkAdsAnswer extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsAnswer(super.json);

  /// Its ID.
  String get id => _text('id');

  /// The task it belongs to.
  String get unitId => _text('unit_id');

  /// `pending`, `accepted` or `rejected`.
  String get status => _text('status');

  /// What the person chose: `a` or `b`, or the text of the option.
  String? get choice => switch (json['answer']) {
        {'choice': final String choice} => choice,
        _ => null,
      };

  /// What you paid, in US dollars.
  String get costUsd => _text('cost_usd');
}

/// A question to people and what they answered.
final class PaidworkAdsQuestion extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsQuestion(super.json);

  /// Its ID. It is also the ID of a campaign.
  String get id => _text('id');

  /// `in_review`, `open`, `done`, `expired`, `paused` or `rejected`.
  String get status => _text('status');

  /// The answer most people chose. Null on a tie or without answers.
  String? get answer => switch (json['consensus']) {
        {'answer_text': final String text} => text,
        {'answer': final String answer} => answer,
        _ => null,
      };

  /// True when enough people chose the same answer.
  bool get agreed => switch (json['consensus']) {
        {'state': 'agreed'} => true,
        _ => false,
      };

  /// Share of the votes for [answer], 0-100.
  int get agreementPercent => _count('consensus', 'agreement_percent');
}

/// Something that happened: a campaign was approved, a proof was accepted and so on.
final class PaidworkAdsEvent extends PaidworkAdsObject {
  /// Wraps an answer of the API.
  const PaidworkAdsEvent(super.json);

  /// Its ID.
  String get id => _text('id');

  /// For example `campaign.approved` or `completion.accepted`.
  String get type => _text('type');

  /// The campaign it is about.
  String? get campaignId => switch (json['data']) {
        {'campaign_id': final String id} => id,
        _ => null,
      };
}
