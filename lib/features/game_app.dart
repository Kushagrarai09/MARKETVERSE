import 'package:flutter/material.dart';

import '../engine/game_state.dart';
import '../engine/market_simulation.dart';
import '../persistence/save_manager.dart';

class MarketVerseApp extends StatefulWidget {
  const MarketVerseApp({super.key});

  @override
  State<MarketVerseApp> createState() => _MarketVerseAppState();
}

class _MarketVerseAppState extends State<MarketVerseApp>
    with WidgetsBindingObserver {
  final SaveManager _saves = SaveManager();
  GameState? _game;
  bool _loading = true;
  bool _tickScheduled = false;
  int _tab = 1; // Enter directly into the Stock Market dashboard.

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _loadGame();
  }

  Future<void> _loadGame() async {
    try {
      _game = await _saves.load() ?? GameState.newGame();
    } catch (_) {
      _game = GameState.newGame();
    }
    if (!mounted) return;
    setState(() => _loading = false);
    _tick();
  }

  void _tick() {
    if (_tickScheduled) return;
    _tickScheduled = true;
    Future.delayed(const Duration(seconds: 1), () async {
      _tickScheduled = false;
      if (!mounted || _game == null) return;
      setState(() {
        for (var i = 0; i < 5; i++) {
          _game!.advanceOneMinute();
        }
      });
      if (_game!.market.tickNumber % 15 == 0) {
        try {
          await _saves.save(_game!);
        } catch (_) {
          // Do not stop the simulation because local storage is temporarily busy.
        }
      }
      _tick();
    });
  }

  Future<void> _save({bool showMessage = false}) async {
    final game = _game;
    if (game == null) return;
    try {
      await _saves.save(game);
      if (showMessage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Game saved on this device')),
        );
      }
    } catch (error) {
      if (showMessage && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Unable to save game: $error')),
        );
      }
    }
  }

  void _refresh() {
    if (mounted) setState(() {});
    _save();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive ||
        state == AppLifecycleState.detached) {
      _save();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _save();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading || _game == null) {
      return const MaterialApp(
        home: Scaffold(body: Center(child: CircularProgressIndicator())),
      );
    }

    final game = _game!;
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF0B1118),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF25B889),
          brightness: Brightness.dark,
        ),
        cardTheme: const CardThemeData(
          color: Color(0xFF14212B),
          elevation: 0,
        ),
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text(
            'MARKETVERSE',
            style: TextStyle(fontWeight: FontWeight.w900, letterSpacing: 1.2),
          ),
          actions: [
            IconButton(
              tooltip: 'Save game',
              icon: const Icon(Icons.save_outlined),
              onPressed: () => _save(showMessage: true),
            ),
          ],
        ),
        body: Column(
          children: [
            _TopBalance(game: game),
            Expanded(
              child: IndexedStack(
                index: _tab,
                children: [
                  _BankView(game: game, refresh: _refresh),
                  _MarketView(game: game, refresh: _refresh),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: NavigationBar(
          selectedIndex: _tab,
          onDestinationSelected: (value) => setState(() => _tab = value),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.account_balance),
              label: 'Bank',
            ),
            NavigationDestination(
              icon: Icon(Icons.candlestick_chart),
              label: 'Stock Market',
            ),
          ],
        ),
      ),
    );
  }
}

String _usd(double value) => '\$' + value.toStringAsFixed(2);
String _money(int cents) => _usd(cents / 100);

class _TopBalance extends StatelessWidget {
  const _TopBalance({required this.game});

  final GameState game;

  @override
  Widget build(BuildContext context) {
    final pnl = game.unrealizedPnlDollars;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF164438), Color(0xFF142431)],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF285548)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'CHECKING BALANCE',
                style: TextStyle(fontSize: 10, color: Colors.white70),
              ),
              Text(
                'NET WORTH  ' + _usd(game.netWorthDollars),
                style: const TextStyle(fontSize: 10, color: Colors.white70),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            _money(game.bank.checkingCents),
            style: const TextStyle(fontSize: 27, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 16,
            runSpacing: 8,
            children: [
              _Metric('SAVINGS', _money(game.bank.savingsCents)),
              _Metric('PORTFOLIO', _usd(game.portfolioValueDollars)),
              _Metric(
                'UNREALIZED P&L',
                (pnl >= 0 ? '+' : '') + _usd(pnl),
                color: pnl >= 0
                    ? const Color(0xFF4ADEA6)
                    : const Color(0xFFFF737D),
              ),
              _Metric('MARKET', game.market.regime.name.toUpperCase()),
            ],
          ),
        ],
      ),
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.label, this.value, {this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 9, color: Colors.white60)),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      );
}

class _BankView extends StatelessWidget {
  const _BankView({required this.game, required this.refresh});

  final GameState game;
  final VoidCallback refresh;

  Future<void> _amountDialog(
    BuildContext context,
    String title,
    void Function(int cents) action,
  ) async {
    final controller = TextEditingController();
    final amount = await showDialog<double>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(
            prefixText: '\$ ',
            hintText: 'Amount in USD',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              double.tryParse(controller.text.trim()),
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (amount == null) return;

    try {
      if (!amount.isFinite || amount <= 0) {
        throw ArgumentError('Enter an amount greater than zero.');
      }
      action((amount * 100).round());
      refresh();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _Heading(
            'Bank accounts',
            'Checking, savings and virtual credit',
          ),
          Row(
            children: [
              Expanded(
                child: _BalanceCard(
                  'CHECKING',
                  _money(game.bank.checkingCents),
                  Icons.account_balance_wallet,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _BalanceCard(
                  'SAVINGS',
                  _money(game.bank.savingsCents),
                  Icons.savings,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _amountDialog(
                    context,
                    'Deposit to savings',
                    (cents) => game.bank.deposit(cents, game.market.tickNumber),
                  ),
                  icon: const Icon(Icons.south_west),
                  label: const Text('Deposit'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _amountDialog(
                    context,
                    'Withdraw to checking',
                    (cents) => game.bank.withdraw(cents, game.market.tickNumber),
                  ),
                  icon: const Icon(Icons.north_east),
                  label: const Text('Withdraw'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _amountDialog(
                    context,
                    'Borrow virtual money',
                    (cents) => game.bank.borrow(
                      cents,
                      tick: game.market.tickNumber,
                    ),
                  ),
                  icon: const Icon(Icons.add_card),
                  label: const Text('Borrow'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton.tonalIcon(
                  onPressed: () => _amountDialog(
                    context,
                    'Repay loan',
                    (cents) => game.bank.repay(
                      cents,
                      tick: game.market.tickNumber,
                    ),
                  ),
                  icon: const Icon(Icons.payments),
                  label: const Text('Repay'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Loan overview',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  _Line('Loan principal', _money(game.bank.loanPrincipalCents)),
                  _Line(
                    'Accrued interest',
                    _money(game.bank.accruedLoanInterestCents),
                  ),
                  _Line('Total liabilities', _money(game.bank.liabilitiesCents)),
                  const SizedBox(height: 8),
                  const Text(
                    'Savings APY 3.0% · Loan APR 9.0%',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 18),
          const _Heading('Recent activity', 'Local transaction ledger'),
          ...game.bank.entries.reversed.take(20).map(
                (entry) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.receipt_long, size: 18),
                  title: Text(
                    entry.description,
                    style: const TextStyle(fontSize: 12),
                  ),
                  subtitle: Text(
                    'Tick ${entry.tick} · ${entry.kind.name}',
                    style: const TextStyle(fontSize: 10, color: Colors.white54),
                  ),
                  trailing: Text(
                    _money(entry.amountCents),
                    style: const TextStyle(fontSize: 12),
                  ),
                ),
              ),
        ],
      );
}

class _MarketView extends StatelessWidget {
  const _MarketView({required this.game, required this.refresh});

  final GameState game;
  final VoidCallback refresh;

  Future<void> _tradeDialog(
    BuildContext context,
    String symbol,
    bool buy,
  ) async {
    final controller = TextEditingController(text: '1');
    final quantity = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text((buy ? 'Buy ' : 'Sell ') + symbol),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Number of shares'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(
              dialogContext,
              int.tryParse(controller.text.trim()),
            ),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (quantity == null) return;

    try {
      if (buy) {
        game.buy(symbol, quantity);
      } else {
        game.sell(symbol, quantity);
      }
      refresh();
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    }
  }

  void _showNews(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Market news',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (game.market.news.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Market news will appear as the simulation runs.'),
              ),
            ...game.market.news.map(
              (news) => ListTile(
                title: Text(news.headline),
                subtitle: Text(
                  '${news.category} · tick ${news.createdAtTick}\n${news.body}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showCalendar(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Game calendar',
              style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
            if (game.market.calendar.isEmpty)
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('No upcoming events are scheduled.'),
              ),
            ...game.market.calendar.map(
              (event) => ListTile(
                title: Text(event.title),
                subtitle: Text(
                  '${event.kind} · tick ${event.dueTick}\n${event.description}',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _Heading(
            'Stock market',
            '${game.market.symbols.length} fictional companies · USD · always open',
          ),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'GLOBAL MARKET',
                        style: TextStyle(fontSize: 10, color: Colors.white54),
                      ),
                      Text(
                        game.market.regime.name.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${game.clock.currentTime.toUtc().toString().substring(0, 16)} UTC',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'RATE ${(game.market.interestRate * 100).toStringAsFixed(2)}%',
                      ),
                      Text(
                        'INFLATION ${(game.market.inflation * 100).toStringAsFixed(2)}%',
                        style: const TextStyle(
                          fontSize: 11,
                          color: Colors.white54,
                        ),
                      ),
                      Text(
                        'TICK ${game.market.tickNumber}',
                        style: const TextStyle(
                          fontSize: 10,
                          color: Colors.white54,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showNews(context),
                  icon: const Icon(Icons.newspaper),
                  label: Text('News ${game.market.news.length}'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _showCalendar(context),
                  icon: const Icon(Icons.calendar_month),
                  label: Text('Calendar ${game.market.calendar.length}'),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ...game.market.quotes.map(
            (quote) => Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 8,
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: const Color(0xFF233644),
                      child: Text(quote.symbol.substring(0, 1)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            quote.symbol,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${quote.name} · ${quote.sector}',
                            style: const TextStyle(
                              fontSize: 10,
                              color: Colors.white54,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          _usd(quote.price),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          (quote.changePercent >= 0 ? '+' : '') +
                              quote.changePercent.toStringAsFixed(2) +
                              '%',
                          style: TextStyle(
                            fontSize: 10,
                            color: quote.changePercent >= 0
                                ? const Color(0xFF42D9A0)
                                : const Color(0xFFFF737D),
                          ),
                        ),
                      ],
                    ),
                    IconButton(
                      tooltip: 'Buy ${quote.symbol}',
                      onPressed: () => _tradeDialog(context, quote.symbol, true),
                      icon: const Icon(
                        Icons.add_circle,
                        color: Color(0xFF42D9A0),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Sell ${quote.symbol}',
                      onPressed: () => _tradeDialog(context, quote.symbol, false),
                      icon: const Icon(
                        Icons.remove_circle_outline,
                        color: Color(0xFFFF737D),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          const _Heading('Your holdings', 'Market value and unrealized P&L'),
          if (game.holdings.isEmpty)
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('No shares yet. Buy a stock to begin.'),
            )
          else
            ...game.holdings.values.map((holding) {
              final quote = game.market.quote(holding.symbol);
              if (quote == null) return const SizedBox.shrink();
              final marketValue = quote.price * holding.quantity;
              final pnl = marketValue - holding.costBasisCents / 100;
              return _Line(
                '${holding.symbol} × ${holding.quantity}',
                '${_usd(marketValue)}  (${pnl >= 0 ? '+' : ''}${_usd(pnl)})',
                valueColor: pnl >= 0
                    ? const Color(0xFF42D9A0)
                    : const Color(0xFFFF737D),
              );
            }),
        ],
      );
}

class _BalanceCard extends StatelessWidget {
  const _BalanceCard(this.title, this.value, this.icon);

  final String title;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFF42D9A0)),
              const SizedBox(height: 8),
              Text(title, style: const TextStyle(fontSize: 10, color: Colors.white54)),
              Text(
                value,
                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
      );
}

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.subtitle);

  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12, top: 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.bold)),
            Text(subtitle, style: const TextStyle(fontSize: 11, color: Colors.white54)),
          ],
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line(this.label, this.value, {this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(label, style: const TextStyle(color: Colors.white60, fontSize: 12)),
            Text(
              value,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 12,
                color: valueColor,
              ),
            ),
          ],
        ),
      );
}
