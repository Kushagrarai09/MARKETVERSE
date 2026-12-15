import 'package:marketverse/engine/market_simulation.dart';
import 'package:test/test.dart';

const nova = CompanyConfig(
  symbol: 'NOVA',
  name: 'Nova Technologies',
  sector: 'Technology',
  initialPrice: 250,
  beta: 1.35,
  annualVolatility: 0.42,
  earningsGrowth: 0.18,
  profitability: 0.16,
  debtRisk: 0.12,
);

MarketSimulation makeMarket({int seed = 42}) => MarketSimulation(
      seed: seed,
      crashChancePerTick: 0,
      companies: const [nova],
    );

void main() {
  group('MarketSimulation', () {
    test('initializes a company at its configured price', () {
      final market = makeMarket();
      expect(market.company('NOVA')!.price, 250);
      expect(market.company('NOVA')!.history.length, 1);
      expect(market.tickNumber, 0);
    });

    test('advances ticks and appends bounded price history', () {
      final market = MarketSimulation(
        companies: const [nova],
        seed: 7,
        crashChancePerTick: 0,
        historyLimit: 5,
      );

      for (var i = 0; i < 12; i++) {
        market.step();
      }

      final stock = market.company('NOVA')!;
      expect(market.tickNumber, 12);
      expect(stock.history.length, 5);
      expect(stock.history.last.tick, 12);
      expect(stock.price.isFinite, isTrue);
      expect(stock.price, greaterThan(0));
    });

    test('explicit crash lowers the share price and enters crash regime', () {
      final market = makeMarket();
      final before = market.company('NOVA')!.price;

      market.triggerCrash(severity: 0.30);

      expect(market.regime, MarketRegime.crash);
      expect(market.company('NOVA')!.price, lessThan(before));
    });

    test('adds a new company to an existing market world', () {
      final market = makeMarket();
      market.step();
      market.addCompany(
        const CompanyConfig(
          symbol: 'BANK',
          name: 'Example Bank',
          sector: 'Financials',
          initialPrice: 500,
        ),
      );

      expect(market.symbols, containsAll(['NOVA', 'BANK']));
      expect(market.company('BANK')!.price, 500);
      expect(market.company('BANK')!.history.single.tick, 1);
    });

    test('rejects duplicate symbols', () {
      final market = makeMarket();
      expect(() => market.addCompany(nova), throwsArgumentError);
    });

    test('rejects invalid company configuration', () {
      expect(
        () => MarketSimulation(
          companies: const [
            CompanyConfig(
              symbol: 'BAD',
              name: 'Bad Company',
              sector: 'Unknown',
              initialPrice: -1,
            ),
          ],
        ),
        throwsArgumentError,
      );
    });

    test('save and restore reproduces the same future prices', () {
      final original = makeMarket();
      for (var i = 0; i < 100; i++) {
        original.step();
      }

      final restored = MarketSimulation.loadState(original.saveState());

      for (var i = 0; i < 50; i++) {
        original.step();
        restored.step();
      }

      expect(restored.tickNumber, original.tickNumber);
      expect(
        restored.company('NOVA')!.price,
        closeTo(original.company('NOVA')!.price, 1e-12),
      );
      expect(restored.regime, original.regime);
    });

    test('different seeds produce different paths', () {
      final first = makeMarket(seed: 1);
      final second = makeMarket(seed: 2);

      for (var i = 0; i < 30; i++) {
        first.step();
        second.step();
      }

      expect(first.company('NOVA')!.price,
          isNot(second.company('NOVA')!.price));
    });
  });
}
