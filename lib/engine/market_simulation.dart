import 'dart:convert';
import 'dart:math' as math;

enum MarketRegime { bull, sideways, bear, crash, recovery }

class CompanyConfig {
  const CompanyConfig({
    required this.symbol, required this.name, required this.sector,
    this.initialPrice = 100, this.beta = 1, this.annualVolatility = .30,
    this.earningsGrowth = .08, this.profitability = .12, this.debtRisk = .20,
    this.dividendYield = 0,
  });
  final String symbol, name, sector;
  final double initialPrice, beta, annualVolatility, earningsGrowth,
      profitability, debtRisk, dividendYield;
  Map<String, dynamic> toJson() => {
    'symbol': symbol, 'name': name, 'sector': sector,
    'initialPrice': initialPrice, 'beta': beta,
    'annualVolatility': annualVolatility, 'earningsGrowth': earningsGrowth,
    'profitability': profitability, 'debtRisk': debtRisk,
    'dividendYield': dividendYield,
  };
  factory CompanyConfig.fromJson(Map<String, dynamic> j) => CompanyConfig(
    symbol: j['symbol'], name: j['name'], sector: j['sector'],
    initialPrice: (j['initialPrice'] as num).toDouble(),
    beta: (j['beta'] as num).toDouble(),
    annualVolatility: (j['annualVolatility'] as num).toDouble(),
    earningsGrowth: (j['earningsGrowth'] as num).toDouble(),
    profitability: (j['profitability'] as num).toDouble(),
    debtRisk: (j['debtRisk'] as num).toDouble(),
    dividendYield: (j['dividendYield'] as num).toDouble(),
  );
  void validate() {
    if (symbol.trim().isEmpty || name.trim().isEmpty || sector.trim().isEmpty ||
        !initialPrice.isFinite || initialPrice <= 0 ||
        beta < 0 || beta > 5 || annualVolatility < 0 || annualVolatility > 3 ||
        debtRisk < 0 || debtRisk > 1) {
      throw ArgumentError('Invalid company configuration: $symbol');
    }
  }
}

class PricePoint {
  const PricePoint(this.tick, this.price);
  final int tick;
  final double price;
  Map<String, dynamic> toJson() => {'tick': tick, 'price': price};
  factory PricePoint.fromJson(Map<String, dynamic> j) =>
      PricePoint(j['tick'], (j['price'] as num).toDouble());
}

class StockQuote {
  const StockQuote({
    required this.symbol, required this.name, required this.sector,
    required this.price, required this.previousPrice, required this.history,
    required this.dividendYield,
  });
  final String symbol, name, sector;
  final double price, previousPrice, dividendYield;
  final List<PricePoint> history;
  double get changePercent =>
      previousPrice == 0 ? 0 : (price / previousPrice - 1) * 100;
}

class NewsEvent {
  const NewsEvent({
    required this.id, required this.headline, required this.body,
    required this.category, required this.impact, required this.createdAtTick,
    this.symbol, this.sector,
  });
  final String id, headline, body, category;
  final double impact;
  final int createdAtTick;
  final String? symbol, sector;
  Map<String, dynamic> toJson() => {
    'id': id, 'headline': headline, 'body': body, 'category': category,
    'impact': impact, 'createdAtTick': createdAtTick,
    'symbol': symbol, 'sector': sector,
  };
  factory NewsEvent.fromJson(Map<String, dynamic> j) => NewsEvent(
    id: j['id'], headline: j['headline'], body: j['body'],
    category: j['category'], impact: (j['impact'] as num).toDouble(),
    createdAtTick: j['createdAtTick'], symbol: j['symbol'], sector: j['sector'],
  );
}

class CalendarEvent {
  const CalendarEvent({
    required this.id, required this.title, required this.description,
    required this.dueTick, required this.kind, this.symbol,
  });
  final String id, title, description, kind;
  final int dueTick;
  final String? symbol;
  Map<String, dynamic> toJson() => {
    'id': id, 'title': title, 'description': description,
    'dueTick': dueTick, 'kind': kind, 'symbol': symbol,
  };
  factory CalendarEvent.fromJson(Map<String, dynamic> j) => CalendarEvent(
    id: j['id'], title: j['title'], description: j['description'],
    dueTick: j['dueTick'], kind: j['kind'], symbol: j['symbol'],
  );
}

class _Stock {
  _Stock(this.config)
      : price = config.initialPrice, fairValue = config.initialPrice,
        previousPrice = config.initialPrice, growth = config.earningsGrowth,
        profit = config.profitability, debt = config.debtRisk {
    history.add(PricePoint(0, price));
  }
  final CompanyConfig config;
  double price, fairValue, previousPrice, growth, profit, debt, momentum = 0;
  final List<PricePoint> history = [];
  Map<String, dynamic> toJson() => {
    'config': config.toJson(), 'price': price, 'fairValue': fairValue,
    'previousPrice': previousPrice, 'growth': growth, 'profit': profit,
    'debt': debt, 'momentum': momentum,
    'history': history.map((e) => e.toJson()).toList(),
  };
  factory _Stock.fromJson(Map<String, dynamic> j) {
    final s = _Stock(CompanyConfig.fromJson(j['config']));
    s
      ..price = (j['price'] as num).toDouble()
      ..fairValue = (j['fairValue'] as num).toDouble()
      ..previousPrice = (j['previousPrice'] as num).toDouble()
      ..growth = (j['growth'] as num).toDouble()
      ..profit = (j['profit'] as num).toDouble()
      ..debt = (j['debt'] as num).toDouble()
      ..momentum = (j['momentum'] as num).toDouble();
    s.history
      ..clear()
      ..addAll((j['history'] as List).map((e) => PricePoint.fromJson(e)));
    return s;
  }
}

class _Rng {
  _Rng(int seed) : state = seed.abs() % 2147483646 + 1;
  int state;
  double next() {
    state = (state * 48271) % 2147483647;
    return state / 2147483647;
  }
  double normal() {
    final u = math.max(next(), 1e-12);
    return math.sqrt(-2 * math.log(u)) * math.cos(2 * math.pi * next());
  }
}

/// Pure Dart reusable market world. One tick represents one game minute.
class MarketSimulation {
  MarketSimulation({
    required List<CompanyConfig> companies,
    int seed = 20261219,
    this.historyLimit = 1440,
    this.crashChancePerTick = .00001,
  }) : _rng = _Rng(seed), _stocks = {}, tickNumber = 0,
       regime = MarketRegime.sideways, _regimeRemaining = 0,
       interestRate = .045, inflation = .03, news = [], calendar = [] {
    for (final c in companies) {
      c.validate();
      if (_stocks.containsKey(c.symbol)) {
        throw ArgumentError('Duplicate symbol: ${c.symbol}');
      }
      _stocks[c.symbol] = _Stock(c);
    }
    if (_stocks.isEmpty) throw ArgumentError('At least one company is required.');
  }

  MarketSimulation._restore({
    required this._stocks, required this._rng, required this.tickNumber,
    required this.regime, required this._regimeRemaining,
    required this.interestRate, required this.inflation,
    required this.news, required this.calendar,
    required this.historyLimit, required this.crashChancePerTick,
  });

  final Map<String, _Stock> _stocks;
  final _Rng _rng;
  final int historyLimit;
  final double crashChancePerTick;
  int tickNumber;
  MarketRegime regime;
  int _regimeRemaining;
  double interestRate, inflation;
  final List<NewsEvent> news;
  final List<CalendarEvent> calendar;

  List<String> get symbols => List.unmodifiable(_stocks.keys);
  List<StockQuote> get quotes => _stocks.values.map(_quote).toList();
  StockQuote? quote(String symbol) {
    final s = _stocks[symbol];
    return s == null ? null : _quote(s);
  }
  StockQuote _quote(_Stock s) => StockQuote(
    symbol: s.config.symbol, name: s.config.name, sector: s.config.sector,
    price: s.price, previousPrice: s.previousPrice,
    history: List.unmodifiable(s.history),
    dividendYield: s.config.dividendYield,
  );

  void step() {
    tickNumber++;
    _advanceRegime();
    interestRate = _clamp(interestRate + (.045 - interestRate) * .001 +
        _rng.normal() * .00008, 0, .18);
    inflation = _clamp(inflation + (.03 - inflation) * .001 +
        _rng.normal() * .00004, -.01, .20);
    _processCalendar();
    final drift = switch (regime) {
      MarketRegime.bull => .00022,
      MarketRegime.sideways => 0.0,
      MarketRegime.bear => -.00028,
      MarketRegime.crash => -.0015,
      MarketRegime.recovery => .00045,
    };
    final marketShock = drift + _rng.normal() *
        (regime == MarketRegime.crash ? .009 : .003);
    for (final s in _stocks.values) {
      s.previousPrice = s.price;
      final valuation = _clamp(math.log(s.fairValue / s.price) * .003,
          -.01, .01);
      final companyDrift = (s.growth - .06) * .00025 +
          (s.profit - .10) * .00015 -
          s.debt * math.max(0, interestRate - .03) * .002;
      final noise = _rng.normal() * s.config.annualVolatility /
          math.sqrt(252 * 390);
      final ret = _clamp(s.config.beta * marketShock + companyDrift +
          valuation + s.momentum * .05 + noise, -.22, .15);
      s.price = math.max(.01, s.price * math.exp(ret)).toDouble();
      s.momentum = _clamp(s.momentum * .8 + ret * .2, -.08, .08);
      s.history.add(PricePoint(tickNumber, s.price));
      if (s.history.length > historyLimit) {
        s.history.removeRange(0, s.history.length - historyLimit);
      }
    }
    if (tickNumber % 240 == 0) _updateFundamentals();
    _maybeGenerateNews();
  }

  void _advanceRegime() {
    if (_regimeRemaining > 0) {
      _regimeRemaining--;
      if (_regimeRemaining == 0) {
        regime = regime == MarketRegime.crash
            ? MarketRegime.recovery
            : regime == MarketRegime.recovery
                ? MarketRegime.bull : MarketRegime.sideways;
        _regimeRemaining = regime == MarketRegime.recovery ? 180 : 0;
      }
      return;
    }
    if (regime != MarketRegime.crash && _rng.next() < crashChancePerTick) {
      triggerCrash();
    } else if (regime == MarketRegime.sideways && _rng.next() < .001) {
      regime = _rng.next() < .55 ? MarketRegime.bull : MarketRegime.bear;
      _regimeRemaining = 180 + (_rng.next() * 360).round();
    } else if ((regime == MarketRegime.bull || regime == MarketRegime.bear) &&
        _rng.next() < .0015) {
      regime = MarketRegime.sideways;
    }
  }

  void triggerCrash({double severity = .25}) {
    if (severity < .08 || severity > .60) {
      throw ArgumentError('Crash severity must be between 0.08 and 0.60.');
    }
    regime = MarketRegime.crash;
    _regimeRemaining = 35 + (_rng.next() * 85).round();
    for (final s in _stocks.values) {
      s.previousPrice = s.price;
      final drop = _clamp(severity * (.65 + s.config.beta * .35), .08, .48);
      s.price = math.max(.01, s.price * (1 - drop)).toDouble();
      s.momentum = -.04;
      s.history.add(PricePoint(tickNumber, s.price));
    }
    publishNews(NewsEvent(
      id: 'crash-$tickNumber', headline: 'MARKET ALERT: Broad market crash',
      body: 'Risk aversion spikes and liquidity falls across sectors.',
      category: 'Market Crisis', impact: -severity, createdAtTick: tickNumber,
    ));
  }

  void _updateFundamentals() {
    for (final s in _stocks.values) {
      s.growth = _clamp(s.growth * .99 + .08 * .01 +
          _rng.normal() * .004, -.6, .8);
      s.profit = _clamp(s.profit * .99 + .1 * .01 +
          _rng.normal() * .002, -.3, .45);
      s.debt = _clamp(s.debt * .995 + .2 * .005 +
          _rng.normal() * .001, 0, 1);
      s.fairValue = math.max(.01, s.fairValue *
          _clamp(1 + (s.growth - .08) * .001, .99, 1.01)).toDouble();
    }
  }

  void _maybeGenerateNews() {
    if (_rng.next() > .0012) return;
    final stock = _stocks.values.elementAt(
        (_rng.next() * _stocks.length).floor());
    final good = _rng.next() > .48;
    final impact = good ? .025 + _rng.next() * .05 : -.025 - _rng.next() * .05;
    publishNews(NewsEvent(
      id: 'news-$tickNumber-${stock.config.symbol}',
      headline: good
          ? '${stock.config.name} reports stronger business outlook'
          : '${stock.config.name} faces unexpected business pressure',
      body: good ? 'Investors reassess the company growth outlook.'
          : 'Investors reassess risk, profitability and future growth.',
      category: 'Company News', impact: impact, createdAtTick: tickNumber,
      symbol: stock.config.symbol, sector: stock.config.sector,
    ));
    stock.fairValue = math.max(.01, stock.fairValue * (1 + impact * .12)).toDouble();
    stock.momentum += impact * .1;
  }

  void publishNews(NewsEvent event) {
    news.insert(0, event);
    if (news.length > 100) news.removeLast();
  }

  void scheduleEvent(CalendarEvent event) {
    if (event.dueTick <= tickNumber) {
      throw ArgumentError('Event must be scheduled in the future.');
    }
    calendar.add(event);
    calendar.sort((a, b) => a.dueTick.compareTo(b.dueTick));
  }

  void _processCalendar() {
    final due = calendar.where((e) => e.dueTick <= tickNumber).toList();
    calendar.removeWhere((e) => e.dueTick <= tickNumber);
    for (final e in due) {
      publishNews(NewsEvent(
        id: 'event-${e.id}', headline: e.title, body: e.description,
        category: e.kind, impact: 0, createdAtTick: tickNumber,
        symbol: e.symbol,
      ));
    }
  }

  void addCompany(CompanyConfig config) {
    config.validate();
    if (_stocks.containsKey(config.symbol)) {
      throw ArgumentError('Duplicate symbol: ${config.symbol}');
    }
    final s = _Stock(config);
    s.history
      ..clear()
      ..add(PricePoint(tickNumber, s.price));
    _stocks[config.symbol] = s;
  }

  String saveState() => jsonEncode({
    'version': 2, 'tickNumber': tickNumber, 'regime': regime.name,
    'regimeRemaining': _regimeRemaining, 'interestRate': interestRate,
    'inflation': inflation, 'rngState': _rng.state,
    'historyLimit': historyLimit, 'crashChancePerTick': crashChancePerTick,
    'stocks': _stocks.map((k, v) => MapEntry(k, v.toJson())),
    'news': news.map((e) => e.toJson()).toList(),
    'calendar': calendar.map((e) => e.toJson()).toList(),
  });

  factory MarketSimulation.loadState(String value) {
    final j = jsonDecode(value) as Map<String, dynamic>;
    if (j['version'] != 2) throw FormatException('Unsupported market save.');
    final stocks = (j['stocks'] as Map<String, dynamic>).map(
        (k, v) => MapEntry(k, _Stock.fromJson(v)));
    final rng = _Rng(1)..state = j['rngState'] as int;
    return MarketSimulation._restore(
      _stocks: stocks, _rng: rng, tickNumber: j['tickNumber'],
      regime: MarketRegime.values.byName(j['regime']),
      _regimeRemaining: j['regimeRemaining'],
      interestRate: (j['interestRate'] as num).toDouble(),
      inflation: (j['inflation'] as num).toDouble(),
      news: (j['news'] as List).map((e) => NewsEvent.fromJson(e)).toList(),
      calendar: (j['calendar'] as List)
          .map((e) => CalendarEvent.fromJson(e)).toList(),
      historyLimit: j['historyLimit'],
      crashChancePerTick: (j['crashChancePerTick'] as num).toDouble(),
    );
  }

  static double _clamp(num v, double min, double max) =>
      v.clamp(min, max).toDouble();
}
