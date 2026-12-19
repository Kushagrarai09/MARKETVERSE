import 'package:flutter_test/flutter_test.dart';
import 'package:marketverse/data/company_catalog.dart';
import 'package:marketverse/engine/game_state.dart';
import 'package:marketverse/engine/market_simulation.dart';
import 'package:marketverse/engine/money_ledger.dart';

void main() {
  group('Company catalogue', () {
    test('contains twenty unique fictional companies', () {
      expect(companyCatalog.length, 20);
      expect(companyCatalog.map((e) => e.symbol).toSet().length, 20);
    });
  });

  group('Money ledger', () {
    test('deposit and withdraw transfer funds between own accounts', () {
      final bank = MoneyLedger(startingCheckingCents: 100000);
      bank.deposit(25000, 1);
      expect(bank.checkingCents, 75000);
      expect(bank.savingsCents, 25000);
      bank.withdraw(10000, 2);
      expect(bank.checkingCents, 85000);
      expect(bank.savingsCents, 15000);
    });

    test('loan disbursement creates matching liability', () {
      final bank = MoneyLedger(startingCheckingCents: 100000);
      bank.borrow(50000, tick: 1);
      expect(bank.checkingCents, 150000);
      expect(bank.loanPrincipalCents, 50000);
      expect(bank.liabilitiesCents, 50000);
    });

    test('repayment settles interest before principal', () {
      final bank = MoneyLedger(startingCheckingCents: 100000);
      bank.borrow(50000, tick: 1);
      bank.accrueInterest(elapsedGameDays: 365, tick: 365, loanApr: .10);
      expect(bank.accruedLoanInterestCents, 5000);
      bank.repay(10000, tick: 366);
      expect(bank.accruedLoanInterestCents, 0);
      expect(bank.loanPrincipalCents, 45000);
    });

    test('deposit rejects insufficient checking cash', () {
      final bank = MoneyLedger(startingCheckingCents: 1000);
      expect(() => bank.deposit(1001, 1), throwsStateError);
    });
  });

  group('Game stock trading', () {
    test('buy and sell shares updates balance, holdings and P&L', () {
      final game = GameState.newGame(startingCashCents: 10000000, seed: 5);
      final initial = game.bank.checkingCents;
      game.buy('NOVA', 10);
      expect(game.holdings['NOVA']!.quantity, 10);
      expect(game.bank.checkingCents, lessThan(initial));
      final valueBeforeSale = game.market.quote('NOVA')!.price;
      game.sell('NOVA', 4);
      expect(game.holdings['NOVA']!.quantity, 6);
      expect(game.bank.checkingCents, greaterThan(initial -
          (valueBeforeSale * 10 * 100).round() - 1000));
      expect(game.trades.length, 2);
    });

    test('rejects selling shares not owned', () {
      final game = GameState.newGame();
      expect(() => game.sell('NOVA', 1), throwsStateError);
    });

    test('portfolio value and unrealized P&L are derived from holdings', () {
      final game = GameState.newGame();
      game.buy('NOVA', 2);
      expect(game.portfolioValueDollars, greaterThan(0));
      expect(game.netWorthDollars,
          closeTo(game.bank.bankCashCents / 100 + game.portfolioValueDollars -
              game.bank.liabilitiesCents / 100, 0.00001));
    });

    test('game save restores bank, stocks and positions', () {
      final game = GameState.newGame(seed: 88);
      game.bank.deposit(100000, 1);
      game.buy('NOVA', 3);
      for (var i = 0; i < 20; i++) {
        game.advanceOneMinute();
      }
      final restored = GameState.load(game.save());
      expect(restored.bank.checkingCents, game.bank.checkingCents);
      expect(restored.bank.savingsCents, game.bank.savingsCents);
      expect(restored.holdings['NOVA']!.quantity, 3);
      expect(restored.market.tickNumber, 20);
      game.advanceOneMinute();
      restored.advanceOneMinute();
      expect(restored.market.quote('NOVA')!.price,
          closeTo(game.market.quote('NOVA')!.price, 1e-12));
    });
  });

  group('Market lifecycle', () {
    test('market contains all companies and prices update', () {
      final market = MarketSimulation(companies: companyCatalog, seed: 2);
      expect(market.quotes.length, 20);
      final before = market.quote('NOVA')!.price;
      for (var i = 0; i < 20; i++) {
        market.step();
      }
      expect(market.quote('NOVA')!.price, isNot(before));
    });

    test('crash updates regime, prices and publishes news', () {
      final market = MarketSimulation(companies: companyCatalog);
      final before = market.quote('NOVA')!.price;
      market.triggerCrash(severity: .30);
      expect(market.regime, MarketRegime.crash);
      expect(market.quote('NOVA')!.price, lessThan(before));
      expect(market.news, isNotEmpty);
    });

    test('calendar event becomes news when due', () {
      final market = MarketSimulation(companies: companyCatalog);
      market.scheduleEvent(const CalendarEvent(
        id: 'earnings-nova',
        title: 'NOVA earnings release',
        description: 'Quarterly earnings have been published.',
        dueTick: 2,
        kind: 'Earnings',
        symbol: 'NOVA',
      ));
      market.step();
      expect(market.news, isEmpty);
      market.step();
      expect(market.news.first.headline, 'NOVA earnings release');
      expect(market.calendar, isEmpty);
    });
  });
}
