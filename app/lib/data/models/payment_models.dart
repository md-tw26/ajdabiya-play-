/// What a player types into the card form. Only the sandbox shows that form:
/// with a real company the card is typed on the company's own page, and this
/// app never sees it.
class CardDetails {
  const CardDetails({required this.number, required this.expiry, required this.cvc, required this.holder});

  final String number;
  final String expiry;
  final String cvc;
  final String holder;

  String get digits => number.replaceAll(RegExp(r'[^0-9]'), '');

  /// Which answer the pretend company should give. This word is all that
  /// leaves the phone; the number stays on it.
  String get testOutcome => switch (digits) {
    final String d when d.endsWith('0002') => 'test_declined',
    final String d when d.endsWith('9995') => 'test_no_funds',
    _ => 'test_ok',
  };
}

enum PaymentState { waiting, paid, failed }

/// A card payment as the server knows it. The server asks the payment company
/// itself; nothing the app says can make a payment "paid".
class CardPayment {
  const CardPayment({
    required this.id,
    required this.amount,
    required this.state,
    this.problem = '',
    this.page,
    this.toWallet = false,
  });

  final String id;
  final int amount;
  final PaymentState state;

  /// Why it failed: "declined", "insufficient_funds" …
  final String problem;

  /// The company's page to open, when the card is typed there.
  final Uri? page;

  /// The money came after the hour was gone, so it went into the wallet.
  final bool toWallet;
}
