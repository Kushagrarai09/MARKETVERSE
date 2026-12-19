import 'dart:convert';
import 'dart:math' as math;
import 'game_clock.dart';
import 'market_simulation.dart';
import 'money_ledger.dart';
import '../data/company_catalog.dart';

class Holding {
  Holding({required this.symbol, required this.quantity, required this.costBasisCents});
  final String symbol;
  int quantity;
  int costBasisCents;
  double averageCostDollars(int decimals) =>
      quantity == 0 ? 0 : costBasisCents / 100 / quantity;
  Map<String,dynamic> toJson()=>{'symbol':symbol,'quantity':quantity,'costBasisCents':costBasisCents};
  factory Holding.fromJson(Map<String,dynamic> j)=>Holding(
    symbol:j['symbol'],quantity:j['quantity'],costBasisCents:j['costBasisCents']);
}
class TradeRecord {
  const TradeRecord({required this.symbol,required this.side,required this.quantity,
    required this.price,required this.totalCents,required this.tick});
  final String symbol,side; final int quantity; final double price;
  final int totalCents,tick;
  Map<String,dynamic> toJson()=>{'symbol':symbol,'side':side,'quantity':quantity,
    'price':price,'totalCents':totalCents,'tick':tick};
  factory TradeRecord.fromJson(Map<String,dynamic> j)=>TradeRecord(
    symbol:j['symbol'],side:j['side'],quantity:j['quantity'],
    price:(j['price'] as num).toDouble(),totalCents:j['totalCents'],tick:j['tick']);
}
class GameState {
  GameState.newGame({int startingCashCents=10000000,int seed=20261219})
    : clock=GameClock(), bank=MoneyLedger(startingCheckingCents:startingCashCents),
      market=MarketSimulation(companies:companyCatalog,seed:seed),
      holdings={},trades=[],lastInterestDay=0,lastSavedAt=DateTime.now().toUtc();
  GameState._restore({required this.clock,required this.bank,required this.market,
    required this.holdings,required this.trades,required this.lastInterestDay,
    required this.lastSavedAt});
  final GameClock clock; final MoneyLedger bank; final MarketSimulation market;
  final Map<String,Holding> holdings; final List<TradeRecord> trades;
  int lastInterestDay; DateTime lastSavedAt;
  double get portfolioValueDollars {
    var result=0.0;
    for(final h in holdings.values) {
      result += (market.quote(h.symbol)?.price ?? 0) * h.quantity;
    }
    return result;
  }
  double get unrealizedPnlDollars {
    var result=0.0;
    for(final h in holdings.values) {
      final quote=market.quote(h.symbol);
      if(quote!=null) result += quote.price*h.quantity-h.costBasisCents/100;
    }
    return result;
  }
  double get realizedPnlDollars {
    // Derived from trades; sell proceeds minus proportional buy cost basis.
    final remaining=<String,int>{};
    final costs=<String,int>{};
    var realized=0;
    for(final t in trades) {
      if(t.side=='BUY') {
        remaining[t.symbol]=(remaining[t.symbol]??0)+t.quantity;
        costs[t.symbol]=(costs[t.symbol]??0)+t.totalCents;
      } else {
        final oldQty=remaining[t.symbol]??0;
        final oldCost=costs[t.symbol]??0;
        final used=oldQty==0?0:(oldCost*t.quantity/oldQty).round();
        realized += t.totalCents-used;
        remaining[t.symbol]=math.max(0,oldQty-t.quantity);
        costs[t.symbol]=math.max(0,oldCost-used);
      }
    }
    return realized/100;
  }
  double get netWorthDollars =>
      bank.bankCashCents/100+portfolioValueDollars-bank.liabilitiesCents/100;

  void buy(String symbol,int quantity) {
    if(quantity<=0) throw ArgumentError('Quantity must be positive.');
    final q=market.quote(symbol);
    if(q==null) throw ArgumentError('Unknown stock: $symbol');
    final gross=(q.price*quantity*100).round();
    final fee=math.max(1,(gross*.0005).round());
    bank.buyStock(gross+fee,tick:market.tickNumber);
    final h=holdings.putIfAbsent(symbol,()=>Holding(
      symbol:symbol,quantity:0,costBasisCents:0));
    h
      ..quantity+=quantity
      ..costBasisCents+=gross+fee;
    trades.add(TradeRecord(symbol:symbol,side:'BUY',quantity:quantity,
      price:q.price,totalCents:gross+fee,tick:market.tickNumber));
  }
  void sell(String symbol,int quantity) {
    if(quantity<=0) throw ArgumentError('Quantity must be positive.');
    final h=holdings[symbol];
    if(h==null || h.quantity<quantity) throw StateError('Not enough shares to sell.');
    final q=market.quote(symbol)!;
    final gross=(q.price*quantity*100).round();
    final fee=math.max(1,(gross*.0005).round());
    final proceeds=math.max(0,gross-fee);
    final allocated=(h.costBasisCents*quantity/h.quantity).round();
    h
      ..quantity-=quantity
      ..costBasisCents-=allocated;
    if(h.quantity==0) holdings.remove(symbol);
    bank.sellStock(proceeds,tick:market.tickNumber);
    trades.add(TradeRecord(symbol:symbol,side:'SELL',quantity:quantity,
      price:q.price,totalCents:proceeds,tick:market.tickNumber));
  }

  void advanceOneMinute() {
    market.step();
    clock.advanceMinutes(1);
    final day=(clock.currentTime.millisecondsSinceEpoch ~/ 86400000);
    final elapsed=day-lastInterestDay;
    if(elapsed>0) {
      bank.accrueInterest(elapsedGameDays:elapsed,tick:market.tickNumber);
      lastInterestDay=day;
    }
  }

  String save() => jsonEncode({
    'version':1,'clock':clock.toJson(),'bank':bank.toJson(),
    'market':market.saveState(),
    'holdings':holdings.map((k,v)=>MapEntry(k,v.toJson())),
    'trades':trades.map((e)=>e.toJson()).toList(),
    'lastInterestDay':lastInterestDay,
    'lastSavedAt':lastSavedAt.toIso8601String(),
  });
  factory GameState.load(String value) {
    final j=jsonDecode(value) as Map<String,dynamic>;
    if(j['version']!=1) throw FormatException('Unsupported game save version.');
    final game=GameState._restore(
      clock:GameClock.fromJson(j['clock']),
      bank:MoneyLedger.fromJson(j['bank']),
      market:MarketSimulation.loadState(j['market']),
      holdings:(j['holdings'] as Map<String,dynamic>).map(
        (k,v)=>MapEntry(k,Holding.fromJson(v))),
      trades:(j['trades'] as List).map((e)=>TradeRecord.fromJson(e)).toList(),
      lastInterestDay:j['lastInterestDay'],
      lastSavedAt:DateTime.parse(j['lastSavedAt']),
    );
    return game;
  }
}