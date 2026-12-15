# MARKETVERSE

A local-first, virtual-money stock-market simulation for Android, built with Flutter and Dart.

## Repository status

This repository starts with the standalone Dart market simulation engine. The engine is deliberately separated from Flutter UI so it can be tested as a Dart package and embedded in the Android application.

## Current engine capabilities

- Multiple companies configured through data rather than symbol-specific code.
- Shared market regimes: bull, sideways, bear, crash, and recovery.
- Company-specific volatility, beta, growth, profitability, and debt-risk parameters.
- Seedable randomness for repeatable simulation runs.
- Tick-based price history and serializable simulation state.
- No real-money trading, brokerage connectivity, or live-market execution.

## Requirements

- Dart SDK 3.3 or newer
- Flutter SDK only when integrating the engine into the Android app

## Run

```bash
dart pub get
dart run example/market_demo.dart
```

## Validate

```bash
dart format --output=none --set-exit-if-changed .
dart analyze
dart test
```

## Model limitations

This is a synthetic market model for gameplay and experimentation. It is not a forecasting system and does not reproduce every mechanism of a real exchange. The current milestone generates prices using market regimes and company characteristics; a limit-order-book matching engine, richer fundamentals, event/news system, and persistence integration are subsequent milestones.
