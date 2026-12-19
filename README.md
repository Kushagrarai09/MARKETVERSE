# MARKETVERSE

A local-first Flutter stock-market simulation game using virtual USD. The game launches directly into its playable Stock Market dashboard.

## Included gameplay

- Direct game dashboard entry with a persistent checking balance, savings balance, portfolio value, net worth and unrealized profit/loss.
- Checking and savings accounts with working deposit and withdrawal transfers.
- Virtual borrowing and repayment with loan principal and accrued-interest tracking.
- Twenty fictional companies across technology, finance, healthcare, energy, consumer, industrial and other sectors.
- Continuously simulated share prices with company-specific volatility and market-wide movement.
- Buy and sell trades, transaction fees, holdings, portfolio valuation and unrealized P&L.
- Bull, sideways, bear, crash and recovery market regimes.
- Generated company and market news plus a simulated events calendar.
- Local save and restore of prices, game clock, accounts, ledger, holdings, trades, news and scheduled events.

## Run with Flutter / FlutLab

1. Open the repository or upload its ZIP to FlutLab.
2. Allow Flutter dependencies to resolve.
3. Run `lib/main.dart`.

This is a local single-player simulation. It does not connect to real exchanges or move real money.

## Development checks

```bash
flutter pub get
dart format lib test
flutter analyze
flutter test
```
