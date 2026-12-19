import 'package:flutter/material.dart';
import '../engine/game_state.dart';
import '../persistence/save_manager.dart';
import '../engine/market_simulation.dart';

class MarketVerseApp extends StatefulWidget {
  const MarketVerseApp({super.key});
  @override
  State<MarketVerseApp> createState() => _MarketVerseAppState();
}

class _MarketVerseAppState extends State<MarketVerseApp> with WidgetsBindingObserver {
  final saves = SaveManager();
  GameState? game;
  int tab = 1; // Launch directly into the Stock Market dashboard.
  bool loading = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    loadGame();
  }

  Future<void> loadGame() async {
    try {
      game = await saves.load() ?? GameState.newGame();
    } catch (_) {
      game = GameState.newGame();
    }
    if (!mounted) return;
    setState(() => loading = false);
    tick();
  }

  bool _tickScheduled = false;

  void tick() {
    if (_tickScheduled) return;
    _tickScheduled = true;
    Future.delayed(const Duration(seconds: 1), () async {
      _tickScheduled = false;
      if (!mounted || game == null) return;
      setState(() {
        for (var i = 0; i < 5; i++) {
          game!.advanceOneMinute();
        }
      });
      if (game!.market.tickNumber % 15 == 0) {
        try {
          await saves.save(game!);
        } catch (_) {
          // Keep simulation alive if local storage is temporarily unavailable.
        }
      }
      tick();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((state == AppLifecycleState.paused || state == AppLifecycleState.inactive) && game != null) {
      saves.save(game!);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    if (game != null) saves.save(game!);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (loading || game == null) {
      return const MaterialApp(home: Scaffold(body: Center(child: CircularProgressIndicator())));
    }
    final g = game!;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B1118),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF25B889), brightness: Brightness.dark),
        cardTheme: const CardThemeData(color: Color(0xFF14212B), elevation: 0),
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('MARKETVERSE', style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2)),
          actions: [
            IconButton(
              icon: const Icon(Icons.save_outlined),
              onPressed: () async {
                await saves.save(g);
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Game saved on this device')));
                }
              },
            ),
          ],
        ),
        body: Column(children: [
          _TopBalance(game: g),
          Expanded(child: IndexedStack(
            index: tab,
            children: [
              _BankView(game: g, refresh: refresh),
              _MarketView(game: g, refresh: refresh),
            ],
          )),
        ]),
        bottomNavigationBar: NavigationBar(
          selectedIndex: tab,
          onDestinationSelected: (v) => setState(() => tab = v),
          destinations: const [
            NavigationDestination(icon: Icon(Icons.account_balance), label: 'Bank'),
            NavigationDestination(icon: Icon(Icons.candlestick_chart), label: 'Stock Market'),
          ],
        ),
      ),
    );
  }

  void refresh() {
    setState(() {});
    if (game != null) saves.save(game!);
  }
}

class _TopBalance extends StatelessWidget {
  const _TopBalance({required this.game});
  final GameState game;
  String usd(double v) => '\

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.checkingCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('SAVINGS', usd(game.bank.savingsCents / 100)),
          const SizedBox(width: 14),
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '$' + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.bankCashCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '\

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('\\ + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '\\ + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.bankCashCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '$' + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.bankCashCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '\$' + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('\\ + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '\\ + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('\\ + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '\\ + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.bankCashCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '$' + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + v.toStringAsFixed(2);

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF164438), Color(0xFF142431)]),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('TOTAL BANK BALANCE', style: TextStyle(fontSize: 10, color: Colors.white70)),
          Text('NET WORTH  ' + usd(game.netWorthDollars), style: const TextStyle(fontSize: 10, color: Colors.white70)),
        ]),
        const SizedBox(height: 5),
        Text(usd(game.bank.bankCashCents / 100), style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold)),
        const SizedBox(height: 10),
        Row(children: [
          _Metric('PORTFOLIO', usd(game.portfolioValueDollars)),
          const SizedBox(width: 18),
          _Metric('UNREALIZED P&L', (pnl >= 0 ? '+' : '') + usd(pnl),
              color: pnl >= 0 ? const Color(0xFF4ADEA6) : const Color(0xFFFF737D)),
          const Spacer(),
          Text(game.market.regime.name.toUpperCase(),
              style: const TextStyle(color: Color(0xFF4ADEA6), fontWeight: FontWeight.bold)),
        ]),
      ]),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});
  final String label, value;
  final Color? color;
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
    Text(value, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
  ]);
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;
  String money(int cents) => '\$' + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('$' + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (cents / 100).toStringAsFixed(2);

  Future<void> amountDialog(BuildContext context, String title, void Function(int) action) async {
    final c = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(prefixText: '\\$ ', hintText: 'Amount in USD')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, double.tryParse(c.text.trim())),
              child: const Text('Confirm')),
        ],
      ),
    );
    if (amount == null) return;
    try {
      if (!amount.isFinite || amount <= 0) throw ArgumentError('Enter an amount greater than zero.');
      action((amount * 100).round());
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    const _Heading('Bank accounts', 'Checking, savings and virtual credit'),
    Row(children: [
      Expanded(child: _BalanceCard('CHECKING', money(game.bank.checkingCents), Icons.account_balance_wallet)),
      const SizedBox(width: 10),
      Expanded(child: _BalanceCard('SAVINGS', money(game.bank.savingsCents), Icons.savings)),
    ]),
    const SizedBox(height: 12),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Deposit to savings',
          (v) => game.bank.deposit(v, game.market.tickNumber)), icon: const Icon(Icons.south_west), label: const Text('Deposit'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Withdraw to checking',
          (v) => game.bank.withdraw(v, game.market.tickNumber)), icon: const Icon(Icons.north_east), label: const Text('Withdraw'))),
    ]),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Borrow virtual money',
          (v) => game.bank.borrow(v, tick: game.market.tickNumber)), icon: const Icon(Icons.add_card), label: const Text('Borrow'))),
      const SizedBox(width: 8),
      Expanded(child: FilledButton.tonalIcon(onPressed: () => amountDialog(context, 'Repay loan',
          (v) => game.bank.repay(v, tick: game.market.tickNumber)), icon: const Icon(Icons.payments), label: const Text('Repay'))),
    ]),
    const SizedBox(height: 18),
    Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      const Text('Loan overview', style: TextStyle(fontWeight: FontWeight.bold)),
      const SizedBox(height: 12),
      _Line('Loan principal', money(game.bank.loanPrincipalCents)),
      _Line('Accrued interest', money(game.bank.accruedLoanInterestCents)),
      _Line('Total liabilities', money(game.bank.liabilitiesCents)),
      const SizedBox(height: 8),
      const Text('Savings APY 3.0% · Loan APR 9.0%', style: TextStyle(color: Colors.white54, fontSize: 11)),
    ]))),
    const SizedBox(height: 18),
    const _Heading('Recent activity', 'Local transaction ledger'),
    ...game.bank.entries.reversed.take(15).map((e) => ListTile(
      dense: true,
      leading: const Icon(Icons.receipt_long, size: 18),
      title: Text(e.description, style: const TextStyle(fontSize: 12)),
      subtitle: Text('Tick ' + e.tick.toString() + ' · ' + e.kind.name, style: const TextStyle(fontSize: 10, color: Colors.white54)),
      trailing: Text(money(e.amountCents), style: const TextStyle(fontSize: 12)),
    )),
  ]);
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});
  final GameState game;
  final VoidCallback refresh;

  Future<void> tradeDialog(BuildContext context, String symbol, bool buy) async {
    final c = TextEditingController(text: '1');
    final qty = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(controller: c, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares')),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(c.text)), child: const Text('Confirm')),
        ],
      ),
    );
    if (qty == null) return;
    try {
      if (buy) {
        game.buy(symbol, qty);
      } else {
        game.sell(symbol, qty);
      }
      refresh();
    } catch (e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    }
  }

  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.all(16), children: [
    _Heading('Stock market', game.market.symbols.length.toString() + ' fictional companies · USD · always open'),
    Card(child: Padding(padding: const EdgeInsets.all(14), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('GLOBAL MARKET', style: TextStyle(fontSize: 10, color: Colors.white54)),
        Text(game.market.regime.name.toUpperCase(), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
        Text(game.clock.currentTime.toUtc().toString().substring(0, 16) + ' UTC',
            style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
      Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Text('RATE ' + (game.market.interestRate * 100).toStringAsFixed(2) + '%'),
        Text('INFLATION ' + (game.market.inflation * 100).toStringAsFixed(2) + '%',
            style: const TextStyle(fontSize: 11, color: Colors.white54)),
        Text('TICK ' + game.market.tickNumber.toString(), style: const TextStyle(fontSize: 10, color: Colors.white54)),
      ]),
    ]))),
    const SizedBox(height: 8),
    Row(children: [
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        isScrollControlled: true, builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Market news', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          ...game.market.news.map((n) => ListTile(title: Text(n.headline),
            subtitle: Text(n.category + ' · tick ' + n.createdAtTick.toString() + '\n' + n.body))),
        ])), icon: const Icon(Icons.newspaper), label: Text('News ' + game.market.news.length.toString()))),
      const SizedBox(width: 8),
      Expanded(child: OutlinedButton.icon(onPressed: () => showModalBottomSheet(context: context,
        builder: (_) => ListView(padding: const EdgeInsets.all(16), children: [
          const Text('Upcoming events', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
          if (game.market.calendar.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No events scheduled')),
          ...game.market.calendar.map((e) => ListTile(title: Text(e.title),
            subtitle: Text(e.kind + ' · tick ' + e.dueTick.toString() + '\n' + e.description))),
        ])), icon: const Icon(Icons.calendar_month), label: Text('Calendar ' + game.market.calendar.length.toString()))),
    ]),
    const SizedBox(height: 10),
    ...game.market.quotes.map((q) => Card(child: Padding(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      child: Row(children: [
        CircleAvatar(backgroundColor: const Color(0xFF233644), child: Text(q.symbol.substring(0, 1))),
        const SizedBox(width: 10),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(q.symbol, style: const TextStyle(fontWeight: FontWeight.bold)),
          Text(q.name + ' · ' + q.sector, style: const TextStyle(fontSize: 10, color: Colors.white54)),
        ])),
        Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Text('\\ + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '$' + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + q.price.toStringAsFixed(2), style: const TextStyle(fontWeight: FontWeight.bold)),
          Text((q.changePercent >= 0 ? '+' : '') + q.changePercent.toStringAsFixed(2) + '%',
            style: TextStyle(fontSize: 10, color: q.changePercent >= 0 ? const Color(0xFF42D9A0) : const Color(0xFFFF737D))),
        ]),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, true),
            icon: const Icon(Icons.add_circle, color: Color(0xFF42D9A0))),
        IconButton(onPressed: () => tradeDialog(context, q.symbol, false),
            icon: const Icon(Icons.remove_circle_outline, color: Color(0xFFFF737D))),
      ]),
    ))),
    const SizedBox(height: 14),
    const _Heading('Your holdings', 'Market value and unrealized P&L'),
    if (game.holdings.isEmpty) const Padding(padding: EdgeInsets.all(16), child: Text('No shares yet. Buy a stock to begin.'))
    else ...game.holdings.values.map((h) {
      final q = game.market.quote(h.symbol)!;
      final pnl = q.price * h.quantity - h.costBasisCents / 100;
      return _Line(h.symbol + ' × ' + h.quantity.toString(),
          '\\ + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
 + (q.price * h.quantity).toStringAsFixed(2) + '  (' + (pnl >= 0 ? '+' : '') + pnl.toStringAsFixed(2) + ')');
    }),
  ]);
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);
  final String title, value; final IconData icon;
  @override
  Widget build(BuildContext context) => Card(child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
    Icon(icon, color: const Color(0xFF42D9A0)),
    const SizedBox(height: 8),
    Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
    Text(value, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
  ])));
}
class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);
  final String title, subtitle;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 12, top: 4),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
      Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
    ]));
}
class _Line extends StatelessWidget {
  const _Line(this.label, this.value);
  final String label, value;
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 12)),
    ]));
}
