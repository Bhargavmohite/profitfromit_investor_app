import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:profit_from_it_investors/network/client_aggregate_service.dart';
import 'package:profit_from_it_investors/provider/client_switch/client_switch_provider.dart';
import 'package:profit_from_it_investors/utility/app_color.dart';
import 'package:profit_from_it_investors/utility/client_selection_bottom_sheet.dart';
import 'package:provider/provider.dart';

// All-client mode is intentionally read-only. Per-client Taxometer, XIRR,
// FIFO realised gains, nominees and private messages retain their own scope.
class ClientAggregateScreen extends StatefulWidget {
  final int tab;
  final VoidCallback? onOpenMenu;
  final VoidCallback? onOpenHoldings;

  const ClientAggregateScreen({
    super.key,
    required this.tab,
    this.onOpenMenu,
    this.onOpenHoldings,
  });

  @override
  State<ClientAggregateScreen> createState() => _ClientAggregateScreenState();
}

class _ClientAggregateScreenState extends State<ClientAggregateScreen> {
  late Future<Map<String, dynamic>> _overview;

  @override
  void initState() {
    super.initState();
    _overview = ClientAggregateService.overview();
  }

  void _refresh() {
    setState(() => _overview = ClientAggregateService.overview(refresh: true));
  }

  @override
  Widget build(BuildContext context) {
    final scope = context.watch<ClientSwitchProvider>();
    final titles = [
      'All Clients Overview',
      'Combined Analytics',
      'Taxometer',
      'Daily Movers',
    ];
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          onPressed: widget.onOpenMenu,
          icon: const Icon(Icons.menu_rounded),
        ),
        title: Text(
          titles[widget.tab],
          style: GoogleFonts.poppins(fontSize: 17, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Back to My Profile',
            onPressed: scope.canReturnToMyProfile
                ? () async {
                    await scope.returnToMaster();
                  }
                : null,
            icon: const Icon(Icons.assignment_ind_outlined),
          ),
          IconButton(
            tooltip: 'Switch client',
            onPressed: () => _selectClient(context),
            icon: const Icon(Icons.swap_horiz_rounded),
          ),
          IconButton(
            tooltip: 'Refresh totals',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _overview,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            if (snapshot.hasError) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(25),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.cloud_off_rounded,
                        color: Colors.blueGrey,
                        size: 38,
                      ),
                      const SizedBox(height: 12),
                      Text('${snapshot.error}', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: _refresh,
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              );
            }
            return const Center(
              child: CircularProgressIndicator(color: AppColor.primary),
            );
          }
          final data = snapshot.data!;
          return RefreshIndicator(
            onRefresh: () async {
              _refresh();
              try {
                await _overview;
              } catch (_) {}
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 112),
              children: [
                _scopeHeader(context, scope, data),
                const SizedBox(height: 16),
                if (widget.tab == 0) ..._overviewContent(context, data),
                if (widget.tab == 1) ..._analyticsContent(context, data),
                if (widget.tab == 2) ..._taxContent(context, scope),
                if (widget.tab == 3) ..._moversContent(context, data),
                const SizedBox(height: 10),
                Center(
                  child: Text(
                    'Cached portfolio snapshot • Pull down to refresh',
                    style: GoogleFonts.poppins(
                      fontSize: 10,
                      color: AppColor.textSecondary,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _scopeHeader(
    BuildContext context,
    ClientSwitchProvider scope,
    Map<String, dynamic> data,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF082E59), Color(0xFF1155C3)],
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.groups_rounded, color: Colors.white, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  (data['heading'] ?? scope.allClientsLabel).toString(),
                  style: GoogleFonts.poppins(
                    color: Colors.white,
                    fontSize: 17,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => _selectClient(context),
                icon: const Icon(Icons.swap_horiz_rounded, size: 18),
                label: const Text('Change'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            scope.isPartner
                ? 'Only clients linked to your Partner account'
                : 'All Client accounts across the firm',
            style: GoogleFonts.poppins(
              color: Colors.white.withValues(alpha: .85),
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _selectClient(BuildContext context) async {
    final scope = context.read<ClientSwitchProvider>();
    final switched = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => const ClientSelectionBottomSheet(),
    );
    if (switched == true && !scope.isAllClientsMode) {
      // The parent navigation returns to Home and reloads the selected client.
      // No extra API call from this group screen.
    }
  }

  List<Widget> _overviewContent(BuildContext context, Map<String, dynamic> d) {
    return [
      _section('Combined Portfolio'),
      _moneyCard(
        'Total AUM',
        _rupees(d['aum']),
        Icons.account_balance_wallet_rounded,
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _statCard(
              'Equity',
              _rupees(d['equity']),
              Icons.stacked_line_chart_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statCard(
              'Cash',
              _rupees(d['cash']),
              Icons.account_balance_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _statCard(
              'Clients',
              '${d['clients_count'] ?? 0}',
              Icons.people_alt_rounded,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _statCard(
              'Active Portfolios',
              '${d['active_portfolios'] ?? 0}',
              Icons.pie_chart_rounded,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      _moneyCard(
        'Today’s Gain / Loss',
        _signedRupees(d['todays_gain']),
        Icons.show_chart_rounded,
        valueColor: _num(d['todays_gain']) >= 0
            ? const Color(0xFF087C5C)
            : AppColor.danger,
      ),
      const SizedBox(height: 12),
      _linkCard(
        context,
        'All Client Portfolios',
        'View every client with 10 records per page',
        Icons.groups_rounded,
        'clients',
      ),
      const SizedBox(height: 10),
      _linkCard(
        context,
        'All Holdings',
        'Company-wise holdings across selected clients',
        Icons.list_alt_rounded,
        'holdings',
      ),
      const SizedBox(height: 10),
      _linkCard(
        context,
        'All Transactions',
        'Recent trades with client names • 10 per page',
        Icons.receipt_long_rounded,
        'transactions',
      ),
      const SizedBox(height: 16),
      _section('Largest Holdings'),
      _positions(d['top_holdings'], showDay: false),
      const SizedBox(height: 9),
      if (_num(d['unpriced_holdings_count']) > 0)
        _notice(
          '${d['unpriced_holdings_count']} holdings have no current price. '
          'Their market value could be understated.',
        ),
    ];
  }

  List<Widget> _analyticsContent(BuildContext context, Map<String, dynamic> d) {
    final equity = _num(d['equity']);
    final cash = _num(d['cash']);
    final total = equity + cash;
    final equityRatio = total > 0
        ? (equity / total).clamp(0.0, 1.0).toDouble()
        : 0.0;
    return [
      _section('Where Is the Portfolio Invested?'),
      _whiteCard(
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Portfolio Mix',
              style: GoogleFonts.poppins(
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 15),
            ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: total <= 0
                  ? Container(height: 17, color: const Color(0xFFE4E9F1))
                  : Row(
                      children: [
                        Expanded(
                          flex: (equityRatio * 1000)
                              .round()
                              .clamp(1, 999)
                              .toInt(),
                          child: Container(
                            height: 17,
                            color: const Color(0xFF1456C0),
                          ),
                        ),
                        Expanded(
                          flex: ((1 - equityRatio) * 1000)
                              .round()
                              .clamp(1, 999)
                              .toInt(),
                          child: Container(
                            height: 17,
                            color: const Color(0xFF11A38B),
                          ),
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: 14),
            _legend('Equity', _rupees(equity), const Color(0xFF1456C0)),
            const SizedBox(height: 10),
            _legend('Cash & Ledger', _rupees(cash), const Color(0xFF11A38B)),
            const SizedBox(height: 12),
            Text(
              'This is portfolio allocation, not a historical return chart.',
              style: GoogleFonts.poppins(
                fontSize: 10,
                color: AppColor.textSecondary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _section('Top 10 Holdings by Value'),
      _positions(d['top_holdings'], showDay: false),
      const SizedBox(height: 12),
      _linkCard(
        context,
        'View All Holdings',
        '${d['holdings_count'] ?? 0} distinct holdings',
        Icons.table_rows_rounded,
        'holdings',
      ),
    ];
  }

  List<Widget> _taxContent(BuildContext context, ClientSwitchProvider scope) {
    return [
      _whiteCard(
        Column(
          children: [
            const Icon(
              Icons.verified_user_outlined,
              size: 46,
              color: AppColor.primary,
            ),
            const SizedBox(height: 12),
            Text(
              'Tax is calculated per investor',
              style: GoogleFonts.poppins(
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 12),
            Text(
              'Capital gains, exemptions, losses and tax set-offs cannot be '
              'combined into one accurate tax bill for different clients. '
              'Choose an individual client to see their complete Taxometer.',
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 12,
                height: 1.5,
                color: AppColor.textSecondary,
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: () => _selectClient(context),
              icon: const Icon(Icons.person_search_rounded),
              label: const Text('Select Client'),
            ),
          ],
        ),
      ),
    ];
  }

  List<Widget> _moversContent(BuildContext context, Map<String, dynamic> d) {
    final movers = d['movers'];
    final items = movers is Map ? movers : <String, dynamic>{};
    return [
      _moneyCard(
        'Combined Today’s P&L',
        _signedRupees(d['todays_gain']),
        Icons.trending_up_rounded,
        valueColor: _num(d['todays_gain']) >= 0
            ? const Color(0xFF087C5C)
            : AppColor.danger,
      ),
      const SizedBox(height: 14),
      _section('Top Gainers'),
      _positions(items['gainers'], showDay: true),
      const SizedBox(height: 16),
      _section('Top Losers'),
      _positions(items['losers'], showDay: true),
      const SizedBox(height: 10),
      _notice(
        'Today’s P&L uses available live or closing prices. '
        'For investor-wise realised and total gains, select that client.',
      ),
    ];
  }

  Widget _linkCard(
    BuildContext context,
    String title,
    String subtitle,
    IconData icon,
    String section,
  ) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: ListTile(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFE7F0FF),
          child: Icon(icon, color: AppColor.primary, size: 20),
        ),
        title: Text(
          title,
          style: GoogleFonts.poppins(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          subtitle,
          style: GoogleFonts.poppins(
            fontSize: 10,
            color: AppColor.textSecondary,
          ),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ClientAggregateListScreen(section: section),
          ),
        ),
      ),
    );
  }
}

class ClientAggregateListScreen extends StatefulWidget {
  final String section;
  const ClientAggregateListScreen({super.key, required this.section});

  @override
  State<ClientAggregateListScreen> createState() =>
      _ClientAggregateListScreenState();
}

class _ClientAggregateListScreenState extends State<ClientAggregateListScreen> {
  int _page = 1;
  late Future<Map<String, dynamic>> _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _data = ClientAggregateService.page(widget.section, _page);
  }

  void _turn(int delta) {
    setState(() {
      _page += delta;
      _load();
    });
  }

  @override
  Widget build(BuildContext context) {
    final label = widget.section == 'clients'
        ? 'Client Portfolios'
        : widget.section == 'holdings'
        ? 'Combined Holdings'
        : 'Combined Transactions';
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: Text(
          label,
          style: GoogleFonts.poppins(fontSize: 16, fontWeight: FontWeight.w700),
        ),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _data,
        builder: (context, snap) {
          if (!snap.hasData) {
            if (snap.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('${snap.error}', textAlign: TextAlign.center),
                    TextButton(
                      onPressed: () => setState(_load),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              );
            }
            return const Center(child: CircularProgressIndicator());
          }
          final d = snap.data!;
          final items = _asRows(d['items']);
          final maxPage = _num(d['last_page']).round().clamp(1, 100000);
          final hasNext = widget.section == 'transactions'
              ? d['has_next'] == true
              : _page < maxPage;
          return Column(
            children: [
              Expanded(
                child: items.isEmpty
                    ? const Center(child: Text('No records found.'))
                    : ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: items.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final row = items[index];
                          if (widget.section == 'clients') {
                            return _whiteCard(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${row['name'] ?? 'Client'}',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  Text(
                                    '${row['ccode'] ?? ''}',
                                    style: GoogleFonts.poppins(
                                      fontSize: 10,
                                      color: AppColor.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _rowText('AUM', _rupees(row['aum'])),
                                  _rowText('Equity', _rupees(row['equity'])),
                                  _rowText('Cash', _rupees(row['cash'])),
                                ],
                              ),
                            );
                          }
                          if (widget.section == 'holdings') {
                            return _whiteCard(
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${row['name'] ?? row['isin'] ?? 'Holding'}',
                                    style: GoogleFonts.poppins(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  _rowText(
                                    'Quantity',
                                    '${row['quantity'] ?? '—'}',
                                  ),
                                  _rowText(
                                    'Market Value',
                                    _rupees(row['current_value']),
                                  ),
                                  _rowText(
                                    'Today',
                                    _signedRupees(row['today_gain']),
                                  ),
                                ],
                              ),
                            );
                          }
                          return _whiteCard(
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${row['client_name'] ?? 'Client'}',
                                  style: GoogleFonts.poppins(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  '${row['security'] ?? 'Security'} • ${row['action'] ?? ''}',
                                  style: GoogleFonts.poppins(fontSize: 12),
                                ),
                                _rowText('Date', '${row['trade_date'] ?? '—'}'),
                                _rowText(
                                  'Quantity',
                                  '${row['quantity'] ?? '—'}',
                                ),
                                _rowText(
                                  'Net Total',
                                  _rupees(row['net_total']),
                                ),
                              ],
                            ),
                          );
                        },
                      ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  color: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      OutlinedButton.icon(
                        onPressed: _page > 1 ? () => _turn(-1) : null,
                        icon: const Icon(Icons.chevron_left),
                        label: const Text('Previous'),
                      ),
                      Text(
                        'Page $_page${widget.section == 'transactions' ? '' : ' / $maxPage'}',
                        style: GoogleFonts.poppins(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: hasNext ? () => _turn(1) : null,
                        icon: const Icon(Icons.chevron_right),
                        label: const Text('Next'),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

List<Map<String, dynamic>> _asRows(dynamic raw) {
  if (raw is! List) return [];
  return raw.whereType<Map>().map((r) => Map<String, dynamic>.from(r)).toList();
}

double _num(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse('$value') ?? 0;

String _rupees(dynamic value) => NumberFormat.currency(
  locale: 'en_IN',
  symbol: '₹',
  decimalDigits: 2,
).format(_num(value));

String _signedRupees(dynamic value) =>
    '${_num(value) > 0 ? '+' : ''}${_rupees(value)}';

Widget _section(String title) => Padding(
  padding: const EdgeInsets.only(bottom: 10),
  child: Text(
    title,
    style: GoogleFonts.poppins(
      fontSize: 15,
      fontWeight: FontWeight.w700,
      color: AppColor.textPrimary,
    ),
  ),
);

Widget _whiteCard(Widget child) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(16),
  decoration: BoxDecoration(
    color: Colors.white,
    border: Border.all(color: const Color(0xFFE9EDF4)),
    borderRadius: BorderRadius.circular(16),
  ),
  child: child,
);

Widget _moneyCard(
  String label,
  String value,
  IconData icon, {
  Color? valueColor,
}) => _whiteCard(
  Row(
    children: [
      CircleAvatar(
        backgroundColor: const Color(0xFFE5F0FF),
        child: Icon(icon, color: AppColor.primary),
      ),
      const SizedBox(width: 14),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: GoogleFonts.poppins(
                fontSize: 11,
                color: AppColor.textSecondary,
              ),
            ),
            const SizedBox(height: 4),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: GoogleFonts.poppins(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  color: valueColor ?? AppColor.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  ),
);

Widget _statCard(String title, String value, IconData icon) => _whiteCard(
  Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Icon(icon, color: AppColor.primary, size: 21),
      const SizedBox(height: 7),
      Text(
        title,
        style: GoogleFonts.poppins(fontSize: 10, color: AppColor.textSecondary),
      ),
      const SizedBox(height: 5),
      FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(
          value,
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700),
        ),
      ),
    ],
  ),
);

Widget _positions(dynamic values, {required bool showDay}) {
  final rows = _asRows(values);
  if (rows.isEmpty) return _whiteCard(const Text('No holdings to display.'));
  return _whiteCard(
    Column(
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const Divider(height: 19),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${rows[i]['name'] ?? rows[i]['isin'] ?? 'Stock'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Qty ${_num(rows[i]['quantity']).toStringAsFixed(2)}',
                      style: GoogleFonts.poppins(
                        fontSize: 10,
                        color: AppColor.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                showDay
                    ? _signedRupees(rows[i]['today_gain'])
                    : _rupees(rows[i]['current_value']),
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: showDay && _num(rows[i]['today_gain']) < 0
                      ? AppColor.danger
                      : AppColor.textPrimary,
                ),
              ),
            ],
          ),
        ],
      ],
    ),
  );
}

Widget _legend(String label, String value, Color color) => Row(
  children: [
    Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    ),
    const SizedBox(width: 8),
    Expanded(child: Text(label, style: GoogleFonts.poppins(fontSize: 12))),
    Text(
      value,
      style: GoogleFonts.poppins(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  ],
);

Widget _rowText(String label, String value) => Padding(
  padding: const EdgeInsets.only(top: 5),
  child: Row(
    mainAxisAlignment: MainAxisAlignment.spaceBetween,
    children: [
      Text(
        label,
        style: GoogleFonts.poppins(fontSize: 11, color: AppColor.textSecondary),
      ),
      Text(
        value,
        style: GoogleFonts.poppins(fontSize: 11, fontWeight: FontWeight.w600),
      ),
    ],
  ),
);

Widget _notice(String message) => Container(
  padding: const EdgeInsets.all(13),
  decoration: BoxDecoration(
    color: const Color(0xFFFFF8E7),
    borderRadius: BorderRadius.circular(12),
  ),
  child: Row(
    children: [
      const Icon(
        Icons.info_outline_rounded,
        color: Color(0xFFB87917),
        size: 19,
      ),
      const SizedBox(width: 8),
      Expanded(
        child: Text(
          message,
          style: GoogleFonts.poppins(
            fontSize: 11,
            height: 1.45,
            color: const Color(0xFF835B23),
          ),
        ),
      ),
    ],
  ),
);
