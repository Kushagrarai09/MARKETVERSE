import 'dart:convert';

enum LedgerKind {
  initialDeposit, deposit, withdrawal, loanDisbursement, loanRepayment,
  savingsInterest, loanInterest, stockBuy, stockSell, dividend,
}

class LedgerEntry {
  const LedgerEntry({
    required this.id, required this.kind, required this.amountCents,
    required this.description, required this.tick,
  });
  final String id, description;
  final LedgerKind kind;
  final int amountCents;
  final int tick;
  Map<String, dynamic> toJson() => {
    'id': id, 'kind': kind.name, 'amountCents': amountCents,
    'description': description, 'tick': tick,
  };
  factory LedgerEntry.fromJson(Map<String, dynamic> j) => LedgerEntry(
    id:j['id'],kind:LedgerKind.values.byName(j['kind']),
    amountCents:j['amountCents'],description:j['description'],tick:j['tick']);
}

class MoneyLedger {
  MoneyLedger({required int startingCheckingCents})
      : checkingCents = startingCheckingCents, savingsCents = 0,
        loanPrincipalCents = 0, accruedLoanInterestCents = 0,
        entries = [] {
    if (startingCheckingCents < 0) throw ArgumentError('Starting cash cannot be negative.');
    _record(LedgerKind.initialDeposit, startingCheckingCents, 'Starting game capital', 0);
  }
  MoneyLedger._restore({
    required this.checkingCents, required this.savingsCents,
    required this.loanPrincipalCents, required this.accruedLoanInterestCents,
    required this.entries,
  });
  int checkingCents, savingsCents, loanPrincipalCents, accruedLoanInterestCents;
  final List<LedgerEntry> entries;
  int get bankCashCents => checkingCents + savingsCents;
  int get liabilitiesCents => loanPrincipalCents + accruedLoanInterestCents;

  void deposit(int cents, int tick) {
    _positive(cents);
    if (cents > checkingCents) throw StateError('Insufficient checking balance.');
    checkingCents -= cents;
    savingsCents += cents;
    _record(LedgerKind.deposit, cents, 'Transferred checking to savings', tick);
    _assertValid();
  }

  void withdraw(int cents, int tick) {
    _positive(cents);
    if (cents > savingsCents) throw StateError('Insufficient savings balance.');
    savingsCents -= cents;
    checkingCents += cents;
    _record(LedgerKind.withdrawal, cents, 'Transferred savings to checking', tick);
    _assertValid();
  }

  void borrow(int cents, {required int tick, int maximumLoanCents = 2500000}) {
    _positive(cents);
    if (cents > maximumLoanCents - loanPrincipalCents) {
      throw StateError('Loan limit exceeded.');
    }
    checkingCents += cents;
    loanPrincipalCents += cents;
    _record(LedgerKind.loanDisbursement, cents, 'Virtual loan disbursed', tick);
    _assertValid();
  }

  void accrueInterest({
    required int elapsedGameDays,
    required int tick,
    double savingsApy = .03,
    double loanApr = .09,
  }) {
    if (elapsedGameDays <= 0) return;
    final savingsInterest = (savingsCents *
      (mathPow(1 + savingsApy, elapsedGameDays / 365) - 1)).round();
    if (savingsInterest > 0) {
      savingsCents += savingsInterest;
      _record(LedgerKind.savingsInterest, savingsInterest, 'Savings interest', tick);
    }
    final base = loanPrincipalCents + accruedLoanInterestCents;
    final loanInterest = (base * loanApr * elapsedGameDays / 365).round();
    if (loanInterest > 0) {
      accruedLoanInterestCents += loanInterest;
      _record(LedgerKind.loanInterest, loanInterest, 'Loan interest accrued', tick);
    }
    _assertValid();
  }

  void repay(int cents, {required int tick}) {
    _positive(cents);
    if (cents > checkingCents) throw StateError('Insufficient checking balance.');
    var remaining = cents;
    final interestPayment = remaining < accruedLoanInterestCents
        ? remaining : accruedLoanInterestCents;
    accruedLoanInterestCents -= interestPayment;
    remaining -= interestPayment;
    final principalPayment = remaining < loanPrincipalCents
        ? remaining : loanPrincipalCents;
    loanPrincipalCents -= principalPayment;
    checkingCents -= cents;
    _record(LedgerKind.loanRepayment, cents, 'Loan repayment', tick);
    _assertValid();
  }

  void buyStock(int cents, {required int tick}) {
    _positive(cents);
    if (cents > checkingCents) throw StateError('Insufficient checking balance.');
    checkingCents -= cents;
    _record(LedgerKind.stockBuy, cents, 'Stock purchase', tick);
    _assertValid();
  }

  void sellStock(int cents, {required int tick}) {
    _positive(cents);
    checkingCents += cents;
    _record(LedgerKind.stockSell, cents, 'Stock sale proceeds', tick);
    _assertValid();
  }

  void addDividend(int cents, {required int tick}) {
    if (cents <= 0) return;
    checkingCents += cents;
    _record(LedgerKind.dividend, cents, 'Dividend credited', tick);
  }

  void _record(LedgerKind kind, int cents, String description, int tick) {
    entries.add(LedgerEntry(id:'L${entries.length + 1}',kind:kind,
      amountCents:cents,description:description,tick:tick));
  }
  void _positive(int cents) {
    if (cents <= 0) throw ArgumentError('Amount must be positive.');
  }
  void _assertValid() {
    if (checkingCents < 0 || savingsCents < 0 ||
        loanPrincipalCents < 0 || accruedLoanInterestCents < 0) {
      throw StateError('Financial ledger invariant violated.');
    }
  }
  Map<String,dynamic> toJson() => {
    'checkingCents':checkingCents,'savingsCents':savingsCents,
    'loanPrincipalCents':loanPrincipalCents,
    'accruedLoanInterestCents':accruedLoanInterestCents,
    'entries':entries.map((e)=>e.toJson()).toList(),
  };
  factory MoneyLedger.fromJson(Map<String,dynamic> j) => MoneyLedger._restore(
    checkingCents:j['checkingCents'],savingsCents:j['savingsCents'],
    loanPrincipalCents:j['loanPrincipalCents'],
    accruedLoanInterestCents:j['accruedLoanInterestCents'],
    entries:(j['entries'] as List).map((e)=>LedgerEntry.fromJson(e)).toList(),
  );
  static double mathPow(num x, num exponent) {
    // Interest compounding is evaluated via dart:math in a tiny isolated helper.
    return _pow(x.toDouble(), exponent.toDouble());
  }
}
double _pow(double x, double y) => _exp(y * _log(x));
double _exp(double x) {
  var term = 1.0, sum = 1.0;
  for (var i = 1; i <= 30; i++) { term *= x / i; sum += term; }
  return sum;
}
double _log(double x) {
  if (x <= 0) throw ArgumentError('log domain');
  // Newton iteration for ln(x), stable for the small rate values used here.
  var y = x - 1;
  for (var i=0;i<30;i++) { y -= ( _exp(y) - x) / _exp(y); }
  return y;
}
