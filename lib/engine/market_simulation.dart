import 'dart:convert';
import 'dart:math' as math;

/// MARKETVERSE continuous, deterministic, local stock-market simulator.
///
/// This is a synthetic game simulation, not a forecast and not a live exchange.
/// It has no network, backend, brokerage, or real-money functionality.
enum MarketRegime { bull, sideways, bear, crash, recovery }

class CompanyConfig {
  const CompanyConfig({
    required this.symbol,
    required this.name,
    required this.sector,
    this.initialPrice = 100.0,
    this.beta = 1.0,
    this.annualVolatility = 0.30,
    this.earningsGrowth = 0.08,
    this.profitability = 0.12,
    this.debtRisk = 0.20,
    this.dividendYield = 0.0,
  });

  final String symbol;
  final String name;
  final String sector;
  final double initialPrice;
  final double beta;
  final double annualVolatility;
  final double earningsGrowth;
  final double profitability;
  final double debtRisk;
  final double dividendYield;

  void validate() {
    if (symbol.trim().isEmpty) throw ArgumentError('symbol cannot be empty.');
    if (name.trim().isEmpty) throw ArgumentError('name cannot be empty.');
    if (sector.trim().isEmpty) throw ArgumentError('sector cannot be empty.');
    if (!initialPrice.isFinite || initialPrice <= 0) {
      throw ArgumentError('initialPrice must be finite and greater than zero.');
    }
    if (!beta.isFinite || beta < 0 || beta > 5) {
      throw ArgumentError('beta must be between 0 and 5.');
    }
    if (!annualVolatility.isFinite ||
        annualVolatility < 0 ||
        annualVolatility > 3) {
      throw ArgumentError('annualVolatility must be between 0 and 3.');
    }
    if (!earningsGrowth.isFinite ||
        earningsGrowth < -1 ||
        earningsGrowth > 2) {
      throw ArgumentError('earningsGrowth must be between -1 and 2.');
    }
    if (!profitability.isFinite ||
        profitability < -1 ||
        profitability > 1) {
      throw ArgumentError('profitability must be between -1 and 1.');
    }
    if (!debtRisk.isFinite || debtRisk < 0 || debtRisk > 1) {
      throw ArgumentError('debtRisk must be between 0 and 1.');
    }
    if (!dividendYield.isFinite ||
        dividendYield < 0 ||
        dividendYield > 1) {
      throw ArgumentError('dividendYield must be between 0 and 1.');
    }
  }

  Map<String, dynamic> toJson() => {
        'symbol': symbol,
        'name': name,
        'sector': sector,
        'initialPrice': initialPrice,
        'beta': beta,
        'annualVolatility': annualVolatility,
        'earningsGrowth': earningsGrowth,
        'profitability': profitability,
        'debtRisk': debtRisk,
        'dividendYield': dividendYield,
      };

  factory CompanyConfig.fromJson(Map<String, dynamic> json) =>
      CompanyConfig(
        symbol: json['symbol'] as String,
        name: json['name'] as String,
        sector: json['sector'] as String,
        initialPrice: (json['initialPrice'] as num).toDouble(),
        beta: (json['beta'] as num).toDouble(),
        annualVolatility: (json['annualVolatility'] as num).toDouble(),
        earningsGrowth: (json['earningsGrowth'] as num).toDouble(),
        profitability: (json['profitability'] as num).toDouble(),
        debtRisk: (json['debtRisk'] as num).toDouble(),
        dividendYield: (json['dividendYield'] as num).toDouble(),
      );
}

class PricePoint {
  const PricePoint(this.tick, this.price);

  final int tick;
  final double price;

  Map<String, dynamic> toJson() => {'tick': tick, 'price': price};

  factory PricePoint.fromJson(Map<String, dynamic> json) =>
      PricePoint(json['tick'] as int, (json['price'] as num).toDouble());
}

class CompanySnapshot {
  const CompanySnapshot({
    required this.symbol,
    required this.name,
    required this.sector,
    required this.price,
    required this.fairValue,
    required this.changePercent,
    required this.history,
  });

  final String symbol;
  final String name;
  final String sector;
  final double price;
  final double fairValue;
  final double changePercent;
  final List<PricePoint> history;
}

class _CompanyState {
  _CompanyState.create(this.config)
      : price = config.initialPrice,
        fairValue = config.initialPrice,
        earningsGrowth = config.earningsGrowth,
        profitability = config.profitability,
        debtRisk = config.debtRisk,
        lastPrice = config.initialPrice {
    history.add(PricePoint(0, price));
  }

  final CompanyConfig config;
  double price;
  double fairValue;
  double momentum = 0;
  double earningsGrowth;
  double profitability;
  double debtRisk;
  double lastPrice;
  final List<PricePoint> history = [];

  Map<String, dynamic> toJson() => {
        'config': config.toJson(),
        'price': price,
        'fairValue': fairValue,
        'momentum': momentum,
        'earningsGrowth': earningsGrowth,
        'profitability': profitability,
        'debtRisk': debtRisk,
        'lastPrice': lastPrice,
        'history': history.map((point) => point.toJson()).toList(),
      };

  factory _CompanyState.fromJson(Map<String, dynamic> json) {
    final state = _CompanyState.create(
      CompanyConfig.fromJson(json['config'] as Map<String, dynamic>),
    );
    state
      ..price = (json['price'] as num).toDouble()
      ..fairValue = (json['fairValue'] as num).toDouble()
      ..momentum = (json['momentum'] as num).toDouble()
      ..earningsGrowth = (json['earningsGrowth'] as num).toDouble()
      ..profitability = (json['profitability'] as num).toDouble()
      ..debtRisk = (json['debtRisk'] as num).toDouble()
      ..lastPrice = (json['lastPrice'] as num).toDouble();
    state.history
      ..clear()
      ..addAll((json['history'] as List).map(
        (item) => PricePoint.fromJson(item as Map<String, dynamic>),
      ));
    return state;
  }
}

/// Small serializable pseudo-random stream. Keeping its state in the save file
/// makes future simulation steps reproducible after restoring a save.
class _RandomStream {
  _RandomStream(int seed) : _state = seed.abs() % 2147483646 + 1;

  int _state;

  double nextDouble() {
    _state = (_state * 48271) % 2147483647;
    return _state / 2147483647.0;
  }

  double normal() {
    final u1 = math.max(1e-12, nextDouble());
    final u2 = nextDouble();
    return math.sqrt(-2 * math.log(u1)) * math.cos(2 * math.pi * u2);
  }

  Map<String, dynamic> toJson() => {'state': _state};

  factory _RandomStream.fromJson(Map<String, dynamic> json) {
    final random = _RandomStream(1);
    random._state = json['state'] as int;
    return random;
  }
}

class MarketSimulation {
  MarketSimulation({
    required List<CompanyConfig> companies,
    int seed = 20261215,
    this.historyLimit = 1500,
    this.fundamentalUpdateEvery = 60,
    this.crashChancePerTick = 0.000025,
  })  : _random = _RandomStream(seed),
        _sectorMomentum = {},
        tickNumber = 0,
        regime = MarketRegime.sideways,
        _regimeTicksRemaining = 0,
        interestRate = 0.045,
        inflation = 0.035,
        _marketMomentum = 0,
        _companies = {} {
    if (companies.isEmpty) {
      throw ArgumentError('Add at least one company to the simulation.');
    }
    if (historyLimit < 2) {
      throw ArgumentError('historyLimit must be at least 2.');
    }
    if (fundamentalUpdateEvery < 0) {
      throw ArgumentError('fundamentalUpdateEvery cannot be negative.');
    }
    if (!crashChancePerTick.isFinite ||
        crashChancePerTick < 0 ||
        crashChancePerTick > 1) {
      throw ArgumentError('crashChancePerTick must be between 0 and 1.');
    }
    for (final config in companies) {
      config.validate();
      if (_companies.containsKey(config.symbol)) {
        throw ArgumentError('Duplicate company symbol: ${config.symbol}.');
      }
      _companies[config.symbol] = _CompanyState.create(config);
      _sectorMomentum.putIfAbsent(config.sector, () => 0.0);
    }
  }

  MarketSimulation._restore({
    required Map<String, _CompanyState> companies,
    required _RandomStream random,
    required this.historyLimit,
    required this.fundamentalUpdateEvery,
    required this.crashChancePerTick,
    required this.tickNumber,
    required this.regime,
    required int regimeTicksRemaining,
    required this.interestRate,
    required this.inflation,
    required double marketMomentum,
    required Map<String, double> sectorMomentum,
  })  : _companies = companies,
        _random = random,
        _regimeTicksRemaining = regimeTicksRemaining,
        _marketMomentum = marketMomentum,
        _sectorMomentum = sectorMomentum;

  final Map<String, _CompanyState> _companies;
  final _RandomStream _random;
  final int historyLimit;
  final int fundamentalUpdateEvery;
  final double crashChancePerTick;
  final Map<String, double> _sectorMomentum;
  int tickNumber;
  MarketRegime regime;
  int _regimeTicksRemaining;
  double interestRate;
  double inflation;
  double _marketMomentum;

  List<String> get symbols => List.unmodifiable(_companies.keys);

  CompanySnapshot? company(String symbol) {
    final state = _companies[symbol];
    if (state == null) return null;
    final change = state.lastPrice == 0
        ? 0.0
        : (state.price / state.lastPrice - 1) * 100;
    return CompanySnapshot(
      symbol: state.config.symbol,
      name: state.config.name,
      sector: state.config.sector,
      price: state.price,
      fairValue: state.fairValue,
      changePercent: change,
      history: List.unmodifiable(state.history),
    );
  }

  List<CompanySnapshot> get allCompanies =>
      symbols.map((symbol) => company(symbol)!).toList(growable: false);

  /// Advances the shared market world by one simulation tick.
  void step() {
    tickNumber++;
    _updateRegime();
    _updateMacroEconomy();
    _updateSectorMomentum();

    if (fundamentalUpdateEvery > 0 &&
        tickNumber % fundamentalUpdateEvery == 0) {
      _updateFundamentals();
    }

    final marketReturn = _marketReturn();
    for (final state in _companies.values) {
      state.lastPrice = state.price;
      final config = state.config;
      final sectorReturn = _sectorMomentum[config.sector] ?? 0;
      final growthAlpha = (state.earningsGrowth - 0.06) * 0.0015;
      final qualityAlpha = (state.profitability - 0.10) * 0.001;
      final debtPenalty =
          state.debtRisk * math.max(0, interestRate - 0.03) * 0.012;
      final valuationPull = _clamp(
        math.log(state.fairValue / state.price) * 0.004,
        -0.012,
        0.012,
      );
      final noise =
          _random.normal() * config.annualVolatility / math.sqrt(252 * 6.5 * 60);
      final momentumEffect = state.momentum * 0.08;
      final rateSensitivity = -math.max(0, config.beta - 0.5) *
          math.max(0, interestRate - 0.04) *
          0.001;

      var logReturn = config.beta * marketReturn +
          sectorReturn +
          growthAlpha +
          qualityAlpha -
          debtPenalty +
          valuationPull +
          momentumEffect +
          rateSensitivity +
          noise;
      logReturn = _clamp(logReturn, -0.25, 0.18);
      state.price = math.max(0.01, state.price * math.exp(logReturn)).toDouble();
      state.momentum =
          _clamp(0.75 * state.momentum + 0.25 * logReturn, -0.08, 0.08);
      _record(state);
    }
  }

  void _updateRegime() {
    if (_regimeTicksRemaining > 0) {
      _regimeTicksRemaining--;
      if (_regimeTicksRemaining == 0) {
        if (regime == MarketRegime.crash) {
          regime = MarketRegime.recovery;
          _regimeTicksRemaining = 80 + (_random.nextDouble() * 160).round();
        } else if (regime == MarketRegime.recovery) {
          regime = _random.nextDouble() < 0.65
              ? MarketRegime.bull
              : MarketRegime.sideways;
          _regimeTicksRemaining = 150 + (_random.nextDouble() * 350).round();
        } else {
          regime = MarketRegime.sideways;
        }
      }
      return;
    }

    if (regime != MarketRegime.crash &&
        regime != MarketRegime.recovery &&
        _random.nextDouble() < crashChancePerTick) {
      _beginCrash();
      return;
    }

    if (regime == MarketRegime.sideways) {
      final chance = _random.nextDouble();
      if (chance < 0.0015) {
        regime = MarketRegime.bull;
        _regimeTicksRemaining = 250 + (_random.nextDouble() * 500).round();
      } else if (chance < 0.003) {
        regime = MarketRegime.bear;
        _regimeTicksRemaining = 120 + (_random.nextDouble() * 350).round();
      }
    } else if (regime == MarketRegime.bull && _random.nextDouble() < 0.001) {
      regime = MarketRegime.sideways;
      _regimeTicksRemaining = 100;
    } else if (regime == MarketRegime.bear && _random.nextDouble() < 0.002) {
      regime = MarketRegime.sideways;
      _regimeTicksRemaining = 100;
    }
  }

  /// Forces a market-wide crash; useful for game events, testing and scenarios.
  void triggerCrash({double severity = 0.25}) {
    if (!severity.isFinite || severity < 0.08 || severity > 0.60) {
      throw ArgumentError('severity must be between 0.08 and 0.60.');
    }
    _beginCrash(severity: severity);
  }

  void _beginCrash({double? severity}) {
    regime = MarketRegime.crash;
    _regimeTicksRemaining = 12 + (_random.nextDouble() * 35).round();
    final shock = severity ?? (0.12 + _random.nextDouble() * 0.25);
    for (final state in _companies.values) {
      final stockDrop =
          _clamp(shock * (0.65 + state.config.beta * 0.35), 0.08, 0.48);
      state.lastPrice = state.price;
      state.price = math.max(0.01, state.price * (1 - stockDrop)).toDouble();
      state.momentum = math.min(state.momentum, -0.025).toDouble();
      _record(state);
    }
  }

  void _updateMacroEconomy() {
    interestRate = _clamp(
      interestRate +
          (0.045 - interestRate) * 0.002 +
          _random.normal() * 0.00015,
      0.0,
      0.18,
    );
    inflation = _clamp(
      inflation +
          (0.035 - inflation) * 0.0015 +
          _random.normal() * 0.00008,
      -0.01,
      0.20,
    );
  }

  void _updateSectorMomentum() {
    for (final sector in _sectorMomentum.keys.toList()) {
      _sectorMomentum[sector] = _clamp(
        (_sectorMomentum[sector] ?? 0) * 0.92 + _random.normal() * 0.0008,
        -0.012,
        0.012,
      );
    }
  }

  void _updateFundamentals() {
    for (final state in _companies.values) {
      state.earningsGrowth = _clamp(
        state.earningsGrowth * 0.985 +
            0.08 * 0.015 +
            _random.normal() * 0.008,
        -0.60,
        0.80,
      );
      state.profitability = _clamp(
        state.profitability * 0.98 +
            0.10 * 0.02 +
            _random.normal() * 0.004,
        -0.30,
        0.45,
      );
      state.debtRisk = _clamp(
        state.debtRisk * 0.995 +
            0.20 * 0.005 +
            _random.normal() * 0.003,
        0.0,
        1.0,
      );
      final valuationChange = (state.earningsGrowth - 0.08) * 0.002 +
          (state.profitability - 0.10) * 0.001 -
          (state.debtRisk - 0.20) * 0.001;
      state.fairValue = math.max(
        0.01,
        state.fairValue * _clamp(1 + valuationChange, 0.99, 1.01),
      ).toDouble();
    }
  }

  double _marketReturn() {
    switch (regime) {
      case MarketRegime.bull:
        return 0.00035 + _random.normal() * 0.0030;
      case MarketRegime.sideways:
        return _random.normal() * 0.0025;
      case MarketRegime.bear:
        return -0.00045 + _random.normal() * 0.0040;
      case MarketRegime.crash:
        return -0.0020 + _random.normal() * 0.0080;
      case MarketRegime.recovery:
        return 0.00065 + _random.normal() * 0.0040;
    }
  }

  void _record(_CompanyState state) {
    state.history.add(PricePoint(tickNumber, state.price));
    if (state.history.length > historyLimit) {
      state.history.removeRange(0, state.history.length - historyLimit);
    }
  }

  /// Adds a newly listed company to this existing simulation world.
  void addCompany(CompanyConfig config) {
    config.validate();
    if (_companies.containsKey(config.symbol)) {
      throw ArgumentError('A company with ${config.symbol} already exists.');
    }
    final state = _CompanyState.create(config);
    state.history
      ..clear()
      ..add(PricePoint(tickNumber, state.price));
    _companies[config.symbol] = state;
    _sectorMomentum.putIfAbsent(config.sector, () => 0.0);
  }

  /// JSON snapshot for local persistence. Restore with [loadState].
  String saveState() => jsonEncode({
        'version': 1,
        'tickNumber': tickNumber,
        'regime': regime.name,
        'regimeTicksRemaining': _regimeTicksRemaining,
        'interestRate': interestRate,
        'inflation': inflation,
        'marketMomentum': _marketMomentum,
        'sectorMomentum': _sectorMomentum,
        'random': _random.toJson(),
        'historyLimit': historyLimit,
        'fundamentalUpdateEvery': fundamentalUpdateEvery,
        'crashChancePerTick': crashChancePerTick,
        'companies': _companies.map((key, value) => MapEntry(key, value.toJson())),
      });

  factory MarketSimulation.loadState(String json) {
    final decoded = jsonDecode(json) as Map<String, dynamic>;
    if (decoded['version'] != 1) {
      throw FormatException('Unsupported simulation save version.');
    }
    final rawCompanies = decoded['companies'] as Map<String, dynamic>;
    final companies = rawCompanies.map(
      (key, value) => MapEntry(
        key,
        _CompanyState.fromJson(value as Map<String, dynamic>),
      ),
    );
    final sectors = (decoded['sectorMomentum'] as Map<String, dynamic>).map(
      (key, value) => MapEntry(key, (value as num).toDouble()),
    );

    return MarketSimulation._restore(
      companies: companies,
      random: _RandomStream.fromJson(decoded['random'] as Map<String, dynamic>),
      historyLimit: decoded['historyLimit'] as int,
      fundamentalUpdateEvery: decoded['fundamentalUpdateEvery'] as int,
      crashChancePerTick: (decoded['crashChancePerTick'] as num).toDouble(),
      tickNumber: decoded['tickNumber'] as int,
      regime: MarketRegime.values.firstWhere(
        (value) => value.name == decoded['regime'],
      ),
      regimeTicksRemaining: decoded['regimeTicksRemaining'] as int,
      interestRate: (decoded['interestRate'] as num).toDouble(),
      inflation: (decoded['inflation'] as num).toDouble(),
      marketMomentum: (decoded['marketMomentum'] as num).toDouble(),
      sectorMomentum: sectors,
    );
  }

  static double _clamp(num value, double min, double max) =>
      value.clamp(min, max).toDouble();
}
