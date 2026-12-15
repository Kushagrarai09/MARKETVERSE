import 'dart:async';
import 'dart:io';

import '../lib/engine/market_simulation.dart';

void main() {
  final market = MarketSimulation(
    seed: 20261215,
    crashChancePerTick: 0.000025,
    companies: const [
      CompanyConfig(
        symbol: 'NOVA',
        name: 'Nova Technologies',
        sector: 'Technology',
        initialPrice: 250,
        beta: 1.35,
        annualVolatility: 0.42,
        earningsGrowth: 0.18,
        profitability: 0.16,
        debtRisk: 0.12,
      ),
      CompanyConfig(
        symbol: 'MOTR',
        name: 'MotorWorks',
        sector: 'Automotive',
        initialPrice: 820,
        beta: 1.10,
        annualVolatility: 0.32,
        earningsGrowth: 0.09,
        profitability: 0.11,
        debtRisk: 0.35,
      ),
      CompanyConfig(
        symbol: 'STBL',
        name: 'Stable Consumer',
        sector: 'Consumer Staples',
        initialPrice: 145,
        beta: 0.65,
        annualVolatility: 0.18,
        earningsGrowth: 0.06,
        profitability: 0.14,
        debtRisk: 0.15,
        dividendYield: 0.025,
      ),
    ],
  );

  // One simulation tick per second. The Dart process runs until interrupted.
  // In Flutter, use a lifecycle-aware service and persist state on pause.
  Timer.periodic(const Duration(seconds: 1), (timer) {
    market.step();

    final lines = market.allCompanies.map((stock) {
      return '${stock.symbol}=${stock.price.toStringAsFixed(2)}';
    }).join(' | ');

    stdout.writeln(
      'tick=${market.tickNumber} regime=${market.regime.name} $lines',
    );

    if (market.tickNumber % 30 == 0) {
      File('marketverse-save.json').writeAsStringSync(market.saveState());
    }
  });
}
