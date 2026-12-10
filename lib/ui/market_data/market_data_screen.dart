import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:profit_from_it_investors/network/market_data_service.dart';
import 'package:profit_from_it_investors/utility/app_activity_route_aware.dart';

/// Dedicated investor-facing market experience (not an embedded website).
/// One-second requests read ONLY pre-generated cached snapshots. Price research
/// uses existing, rate-limited API endpoints on explicit investor interaction.
class MarketDataScreen extends StatefulWidget {
  const MarketDataScreen({super.key});

  @override
  State<MarketDataScreen> createState() => _MarketDataScreenState();
}

class _MarketDataScreenState extends State<MarketDataScreen>
    with WidgetsBindingObserver, AppActivityRouteAware<MarketDataScreen> {
  static const _ink = Color(0xFF10213C);
  static const _muted = Color(0xFF74829B);
  static const _brand = Color(0xFF244DD5);
  static const _teal = Color(0xFF11B5A1);
  static const _green = Color(0xFF078A64);
  static const _red = Color(0xFFD34F62);
  static const _paper = Color(0xFFF4F7FC);
  static const _stroke = Color(0xFFE6EBF4);

  static final _number = NumberFormat('#,##,##0.00', 'en_IN');
  static final _integer = NumberFormat('#,##,##0', 'en_IN');

  final _service = const MarketDataService();
  final _symbolField = TextEditingController(text: 'RELIANCE');
  final _compareField = TextEditingController(text: 'RELIANCE,TCS,INFY');
  final _pivotField = TextEditingController();
  Timer? _pollTimer;
  Timer? _searchTimer;
  bool _polling = false;
  int _pollFailures = 0;
  DateTime? _nextPollAllowed;
  DateTime? _lastResearchRefresh;
  bool _researchRequestInFlight = false;
  bool _inForeground = true;
  bool _routeVisible = true;
  bool _loaded = false;
  bool _loadingStock = false;
  bool _loadingCompare = false;
  bool _loadingPivot = false;
  String? _pollError;
  String? _etag;
  DateTime? _lastChecked;
  Map<String, dynamic> _snapshots = {};
  int _selectedTab = 0;
  String _symbol = '';
  String? _stockError;
  Map<String, dynamic> _stock = {};
  List<dynamic> _suggestions = [];
  bool _searching = false;
  String? _compareError;
  Map<String, dynamic>? _comparison;
  String? _pivotError;
  Map<String, dynamic>? _pivots;
  String _pivotTarget = 'NIFTY';
  int _compareMonths = 3;
  String _actionFilter = 'All';
  int _actionsShown = 12;

  @override
  String get activityScreenKey => 'market_data';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _pollTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      _poll();
      // Match the website's on-demand stock refresh cadence without calling
      // rate-limited NSE/provider endpoints on every 1-second screen check.
      if (_routeVisible &&
          _inForeground &&
          _selectedTab == 1 &&
          _symbol.isNotEmpty &&
          !_researchRequestInFlight &&
          (_lastResearchRefresh == null ||
              DateTime.now().difference(_lastResearchRefresh!).inSeconds >=
                  60)) {
        _loadStock(_symbol, true);
      }
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _poll();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _inForeground = state == AppLifecycleState.resumed;
    if (_inForeground) _poll();
  }

  @override
  void didPushNext() {
    _routeVisible = false;
    super.didPushNext();
  }

  @override
  void didPopNext() {
    _routeVisible = true;
    super.didPopNext();
    _poll();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _pollTimer?.cancel();
    _searchTimer?.cancel();
    _symbolField.dispose();
    _compareField.dispose();
    _pivotField.dispose();
    super.dispose();
  }

  Future<void> _poll() async {
    if (!_inForeground || !_routeVisible || _polling || !mounted) return;
    if (_nextPollAllowed != null &&
        DateTime.now().isBefore(_nextPollAllowed!)) {
      return;
    }
    _polling = true;
    try {
      final result = await _service.overview(_etag);
      if (!mounted) return;
      if (result.notModified) {
        _lastChecked = DateTime.now();
      } else if (result.data != null) {
        _etag = result.etag;
        setState(() {
          // Keep the previous snapshot if a section is temporarily unavailable.
          final next = Map<String, dynamic>.from(result.data!);
          for (final entry in _snapshots.entries) {
            if (_map(next[entry.key])['data_status'] == 'unavailable' &&
                _items(_map(entry.value), 'items').isNotEmpty) {
              next[entry.key] = entry.value;
            }
          }
          _snapshots = next;
          _lastChecked = DateTime.now();
          _pollError = null;
          _loaded = true;
        });
      }
      _pollFailures = 0;
      _nextPollAllowed = null;
      if (_pollError != null && mounted) setState(() => _pollError = null);
    } catch (e) {
      _pollFailures = math.min(_pollFailures + 1, 5);
      _nextPollAllowed = DateTime.now().add(
        Duration(seconds: math.min(30, 1 << _pollFailures)),
      );
      if (mounted && _pollError != e.toString()) {
        setState(() => _pollError = e.toString());
      }
    } finally {
      _polling = false;
    }
  }

  Map<String, dynamic> _section(String name) => _map(_snapshots[name]);
  static Map<String, dynamic> _map(dynamic value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};
  static List<dynamic> _items(Map<String, dynamic> v, String key) =>
      v[key] is List ? v[key] as List : <dynamic>[];
  static double? _num(dynamic v) =>
      v is num ? v.toDouble() : double.tryParse('${v ?? ''}');

  static String _fmt(dynamic v, {String prefix = '', int decimals = 2}) {
    final n = _num(v);
    if (n == null || !n.isFinite) return '—';
    return '$prefix${decimals == 0 ? _integer.format(n) : _number.format(n)}';
  }

  static String _pct(dynamic v) {
    final n = _num(v);
    if (n == null) return '—';
    return '${n > 0 ? '+' : ''}${n.toStringAsFixed(2)}%';
  }

  static Color _colorFor(dynamic v) {
    final n = _num(v);
    if (n == null) return _muted;
    return n < 0 ? _red : _green;
  }

  static String _compactVolume(dynamic raw) {
    final value = _num(raw);
    if (value == null) return '—';
    if (value.abs() >= 10000000) {
      return '${(value / 10000000).toStringAsFixed(2)} Cr';
    }
    if (value.abs() >= 100000) {
      return '${(value / 100000).toStringAsFixed(2)} L';
    }
    if (value.abs() >= 1000) return '${(value / 1000).toStringAsFixed(1)} K';
    return _fmt(value, decimals: 0);
  }

  String _updatedLabel(Map<String, dynamic> data) {
    final status = data['data_status']?.toString() ?? 'unavailable';
    if (status == 'unavailable') return 'Awaiting feed';
    final raw = data['updated_at']?.toString();
    if (raw == null) return _capitalize(status);
    final date = DateTime.tryParse(raw);
    final when = date == null
        ? raw
        : DateFormat('dd MMM, hh:mm a').format(date.toLocal());
    return '${_capitalize(status)} · $when';
  }

  static String _capitalize(String value) =>
      value.isEmpty ? value : '${value[0].toUpperCase()}${value.substring(1)}';

  TextStyle _text(
    double size, {
    Color color = _ink,
    FontWeight weight = FontWeight.w500,
    double? height,
  }) => GoogleFonts.poppins(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: height,
  );

  Widget _card({
    required Widget child,
    EdgeInsetsGeometry? padding,
    Color color = Colors.white,
  }) {
    return Container(
      width: double.infinity,
      padding: padding ?? const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _stroke),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060C2650),
            blurRadius: 24,
            offset: Offset(0, 10),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _tag(String label, {Color color = _brand, Color? surface}) =>
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: surface ?? color.withValues(alpha: .09),
          borderRadius: BorderRadius.circular(50),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _text(9.5, color: color, weight: FontWeight.w600),
        ),
      );

  Widget _sectionHeading(
    IconData icon,
    String title, {
    String? subtitle,
    Widget? trailing,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 37,
            height: 37,
            decoration: BoxDecoration(
              color: _brand.withValues(alpha: .08),
              borderRadius: BorderRadius.circular(13),
            ),
            child: Icon(icon, color: _brand, size: 19),
          ),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _text(15, weight: FontWeight.w700)),
                if (subtitle != null)
                  Text(subtitle, style: _text(10, color: _muted)),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }

  Widget _nseSymbolHint() => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: _brand.withValues(alpha: .08),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: _brand.withValues(alpha: .22)),
      ),
      child: Row(
        children: [
          const Icon(Icons.info_outline_rounded, color: _brand, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Use the NSE Symbol in the Search Bar',
              style: _text(11.5, color: _brand, weight: FontWeight.w600),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _empty(String subject, {String? detail}) => Container(
    width: double.infinity,
    padding: const EdgeInsets.symmetric(vertical: 23, horizontal: 12),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      children: [
        const Icon(
          Icons.hourglass_top_rounded,
          color: Color(0xFFA6B2C6),
          size: 24,
        ),
        const SizedBox(height: 8),
        Text(
          subject,
          textAlign: TextAlign.center,
          style: _text(11.5, weight: FontWeight.w600),
        ),
        if (detail != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              detail,
              textAlign: TextAlign.center,
              style: _text(10, color: _muted),
            ),
          ),
      ],
    ),
  );

  Widget _intervalPill() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
    decoration: BoxDecoration(
      color: _teal.withValues(alpha: .12),
      borderRadius: BorderRadius.circular(30),
      border: Border.all(color: _teal.withValues(alpha: .22)),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.sync_rounded, size: 13, color: _teal),
        const SizedBox(width: 5),
        Text(
          'Checks every 1s',
          style: _text(9.5, weight: FontWeight.w600, color: _teal),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _paper,
      body: SafeArea(
        child: Column(
          children: [
            _topBar(),
            Expanded(
              child: RefreshIndicator(
                color: _brand,
                onRefresh: _poll,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 7, 16, 28),
                  physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics(),
                  ),
                  children: [
                    _hero(),
                    const SizedBox(height: 16),
                    _tabSwitcher(),
                    const SizedBox(height: 18),
                    if (!_loaded)
                      _card(
                        child: _empty(
                          _pollError == null
                              ? 'Connecting to market feed…'
                              : 'Market data could not be loaded',
                          detail:
                              _pollError ??
                              'Checking the cached market data API.',
                        ),
                      ),
                    if (_loaded && _selectedTab == 0) _overview(),
                    if (_loaded && _selectedTab == 1) _explorer(),
                    if (_loaded && _selectedTab == 2) _insights(),
                    const SizedBox(height: 16),
                    Text(
                      'Market figures are indicative and may be delayed. Information only; not investment advice.',
                      textAlign: TextAlign.center,
                      style: _text(9.5, color: _muted, height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _topBar() => Padding(
    padding: const EdgeInsets.fromLTRB(15, 8, 15, 11),
    child: Row(
      children: [
        InkWell(
          onTap: () => Navigator.of(context).pop(),
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _stroke),
            ),
            child: const Icon(
              Icons.arrow_back_ios_new_rounded,
              size: 17,
              color: _ink,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Market Data', style: _text(17, weight: FontWeight.w700)),
              Text(
                'Discover · Track · Research',
                style: _text(10, color: _muted),
              ),
            ],
          ),
        ),
        InkWell(
          onTap: _poll,
          borderRadius: BorderRadius.circular(14),
          child: Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: _stroke),
            ),
            child: const Icon(Icons.refresh_rounded, size: 20, color: _brand),
          ),
        ),
      ],
    ),
  );

  Widget _hero() {
    final active = _loaded && _pollError == null;
    final summary = _section('indexohlc');
    final allIndices = _items(summary, 'items');
    final first = allIndices.isNotEmpty
        ? _map(allIndices.first)
        : <String, dynamic>{};
    final marketStatus = _updatedLabel(summary);
    final checkTime = _lastChecked == null
        ? ''
        : ' · Checked ${DateFormat('HH:mm:ss').format(_lastChecked!)}';
    return Container(
      padding: const EdgeInsets.fromLTRB(21, 22, 20, 19),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF061E3F), Color(0xFF0C3A62), Color(0xFF075864)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: const [
          BoxShadow(
            color: Color(0x29102A50),
            blurRadius: 22,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: .12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'THE MARKET PULSE',
                  style: _text(
                    10,
                    color: const Color(0xFF8CEBE5),
                    weight: FontWeight.w700,
                  ),
                ),
              ),
              _tag(
                active ? 'Connected' : 'Feed status',
                color: active
                    ? const Color(0xFF7EF1D9)
                    : const Color(0xFFFFE0A6),
                surface: Colors.white.withValues(alpha: .12),
              ),
            ],
          ),
          const SizedBox(height: 15),
          Text(
            'Markets, at your fingertips.',
            style: _text(
              21,
              color: Colors.white,
              weight: FontWeight.w700,
              height: 1.3,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'A curated view of indices, global trends and stock research.',
            style: _text(10.5, color: const Color(0xFFB4CEDC), height: 1.6),
          ),
          const SizedBox(height: 17),
          Container(height: 1, color: Colors.white.withValues(alpha: .13)),
          const SizedBox(height: 13),
          Row(
            children: [
              const Icon(
                Icons.schedule_rounded,
                color: Color(0xFFB4CEDC),
                size: 14,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  first.isEmpty
                      ? marketStatus
                      : 'Index snapshot · $marketStatus$checkTime',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _text(9.5, color: const Color(0xFFD2E4EA)),
                ),
              ),
              _intervalPill(),
            ],
          ),
        ],
      ),
    );
  }

  Widget _tabSwitcher() {
    const tabs = [
      (Icons.dashboard_customize_outlined, 'Overview'),
      (Icons.search_rounded, 'Explorer'),
      (Icons.auto_graph_rounded, 'Insights'),
    ];
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _stroke),
      ),
      child: Row(
        children: List.generate(tabs.length, (index) {
          final on = index == _selectedTab;
          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => setState(() => _selectedTab = index),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                padding: const EdgeInsets.symmetric(
                  vertical: 12,
                  horizontal: 2,
                ),
                decoration: BoxDecoration(
                  gradient: on
                      ? const LinearGradient(
                          colors: [Color(0xFF244DD5), Color(0xFF376BEF)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      tabs[index].$1,
                      size: 16,
                      color: on ? Colors.white : _muted,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      tabs[index].$2,
                      style: _text(
                        10.2,
                        color: on ? Colors.white : _muted,
                        weight: on ? FontWeight.w700 : FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  Widget _overview() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _indexPanel(),
      const SizedBox(height: 16),
      _globalPanel(),
      const SizedBox(height: 16),
      _miniMarketPanel(
        'forex',
        Icons.currency_exchange_rounded,
        'Currency watch',
        'Key foreign exchange pairs',
        currency: '',
      ),
      const SizedBox(height: 16),
      _miniMarketPanel(
        'commodities',
        Icons.diamond_outlined,
        'Commodity desk',
        'International commodity references',
        currency: '\$',
      ),
      const SizedBox(height: 16),
      _sectorPanel(),
      const SizedBox(height: 16),
      _moversPanel(),
      const SizedBox(height: 16),
      _volumePanel(),
      const SizedBox(height: 16),
      _breadthPanel(),
    ],
  );

  Widget _indexPanel() {
    final data = _section('indexohlc');
    final items = _items(data, 'items');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.candlestick_chart_rounded,
            'Indian indices',
            subtitle: 'Latest available previous-session OHLC',
            trailing: _tag('NSE / BSE'),
          ),
          if (items.isEmpty)
            _empty('Index snapshots are not yet available')
          else
            Column(
              children: items.map((row) {
                final d = _map(row);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      color: _paper,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${d['name'] ?? d['key'] ?? 'Index'}',
                                style: _text(12.5, weight: FontWeight.w700),
                              ),
                            ),
                            Text(
                              _fmt(d['close']),
                              style: _text(
                                15,
                                weight: FontWeight.w700,
                                color: _brand,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                'High ${_fmt(d['high'])}',
                                style: _text(10, color: _muted),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                'Low ${_fmt(d['low'])}',
                                textAlign: TextAlign.center,
                                style: _text(10, color: _muted),
                              ),
                            ),
                            Expanded(
                              child: Text(
                                '${d['date'] ?? '—'}',
                                textAlign: TextAlign.right,
                                style: _text(9.5, color: _muted),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _globalPanel() {
    final data = _section('global');
    final list = _items(data, 'items');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.public_rounded,
            'Global markets',
            subtitle: _updatedLabel(data),
          ),
          if (list.isEmpty)
            _empty(
              'Global index feed unavailable',
              detail: 'Snapshots are supplied by the market data scheduler.',
            )
          else
            Column(
              children: list.map((raw) {
                final d = _map(raw);
                final chart = _items(
                  d,
                  'spark',
                ).map(_num).whereType<double>().toList();
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      border: Border.all(color: _stroke),
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 7,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${d['name'] ?? '—'}',
                                style: _text(11.5, weight: FontWeight.w700),
                              ),
                              Text(
                                '${d['region'] ?? ''}',
                                style: _text(9.5, color: _muted),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          flex: 4,
                          child: chart.length > 1
                              ? SizedBox(
                                  height: 30,
                                  child: CustomPaint(
                                    painter: _MiniTrendPainter(
                                      chart,
                                      _colorFor(d['changePct']),
                                    ),
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          flex: 5,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                _fmt(d['price']),
                                style: _text(12, weight: FontWeight.w700),
                              ),
                              Text(
                                _pct(d['changePct']),
                                style: _text(
                                  10.5,
                                  color: _colorFor(d['changePct']),
                                  weight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _miniMarketPanel(
    String section,
    IconData icon,
    String label,
    String subtitle, {
    String currency = '',
  }) {
    final data = _section(section);
    final items = _items(data, 'items');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(icon, label, subtitle: subtitle),
          if (items.isEmpty)
            _empty('$label data pending')
          else
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 10) / 2;
                return Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: items.map((raw) {
                    final d = _map(raw);
                    return SizedBox(
                      width: width,
                      child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                          color: _paper,
                          borderRadius: BorderRadius.circular(15),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${d['name'] ?? '—'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text(11.5, weight: FontWeight.w700),
                            ),
                            const SizedBox(height: 7),
                            Text(
                              _fmt(d['price'], prefix: currency),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: _text(14, weight: FontWeight.w700),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _pct(d['changePct']),
                              style: _text(
                                10.5,
                                color: _colorFor(d['changePct']),
                                weight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          const SizedBox(height: 10),
          Text(_updatedLabel(data), style: _text(9, color: _muted)),
        ],
      ),
    );
  }

  Widget _sectorPanel() {
    final data = _section('sectors');
    final list = _items(data, 'items');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.grid_view_rounded,
            'Industry radar',
            subtitle: 'Performance of key NSE sectors',
          ),
          if (list.isEmpty)
            _empty('Sector snapshot pending')
          else
            ...list.map((raw) {
              final d = _map(raw);
              final pct = _num(d['changePct']);
              final scale = pct == null
                  ? 0.0
                  : (pct.abs() / 5).clamp(0, 1).toDouble();
              final color = _colorFor(pct);
              return Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${d['name'] ?? 'Sector'}',
                            style: _text(11.5, weight: FontWeight.w600),
                          ),
                        ),
                        Text(
                          _pct(pct),
                          style: _text(
                            11.5,
                            color: color,
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: LinearProgressIndicator(
                        value: scale,
                        minHeight: 5,
                        color: color,
                        backgroundColor: color.withValues(alpha: .1),
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _moversPanel() {
    final d = _section('movers');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.swap_vert_circle_outlined,
            'Market movers',
            subtitle: 'Gainers and losers from the available NSE feed',
            trailing: _tag(
              d['source'] == 'last_close' ? 'Last close' : 'Delayed',
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: _moverColumn(
                  'Top gainers',
                  _items(d, 'gainers'),
                  _green,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _moverColumn('Top losers', _items(d, 'losers'), _red),
              ),
            ],
          ),
          if (d['date'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 9),
              child: Text(
                'Session: ${d['date']}',
                style: _text(9.5, color: _muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _moverColumn(String name, List<dynamic> list, Color color) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: color.withValues(alpha: .045),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: color.withValues(alpha: .12)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            name,
            style: _text(10.5, color: color, weight: FontWeight.w700),
          ),
          const SizedBox(height: 9),
          if (list.isEmpty) Text('No data', style: _text(10, color: _muted)),
          ...list.take(6).map((raw) {
            final d = _map(raw);
            return Padding(
              padding: const EdgeInsets.only(bottom: 11),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${d['symbol'] ?? '—'}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(11, weight: FontWeight.w700),
                  ),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          _fmt(d['ltp'], prefix: '₹'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text(9.5, color: _muted),
                        ),
                      ),
                      Text(
                        _pct(d['perChange']),
                        style: _text(
                          9.5,
                          color: color,
                          weight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _volumePanel() {
    final data = _section('volume');
    final rows = _items(data, 'stocks');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.equalizer_rounded,
            'Most active by volume',
            subtitle:
                'Selected NSE stocks · ${data['date'] ?? 'latest available'}',
          ),
          if (rows.isEmpty)
            _empty('Volume leaderboard pending')
          else
            ...rows.take(10).map((raw) {
              final d = _map(raw);
              return Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  children: [
                    Expanded(
                      flex: 5,
                      child: Text(
                        '${d['symbol'] ?? '—'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: _text(11.5, weight: FontWeight.w700),
                      ),
                    ),
                    Expanded(
                      flex: 4,
                      child: Text(
                        _compactVolume(d['volume']),
                        textAlign: TextAlign.right,
                        style: _text(10.5, color: _muted),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 4,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            _fmt(d['close'], prefix: '₹'),
                            style: _text(11.5, weight: FontWeight.w600),
                          ),
                          Text(
                            _pct(d['pct_change']),
                            style: _text(
                              9.5,
                              color: _colorFor(d['pct_change']),
                              weight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _breadthPanel() {
    final d = _section('breadth');
    final advances = _num(d['advances']);
    final declines = _num(d['declines']);
    final unchanged = _num(d['unchanged']) ?? 0;
    final total = (advances ?? 0) + (declines ?? 0) + unchanged;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.donut_large_rounded,
            'Market breadth',
            subtitle: 'Advancing vs declining stocks',
          ),
          if (advances == null && declines == null)
            _empty('Breadth snapshot pending')
          else ...[
            Row(
              children: [
                Expanded(child: _breadthMetric('Advances', advances, _green)),
                Expanded(child: _breadthMetric('Declines', declines, _red)),
                Expanded(child: _breadthMetric('Unchanged', unchanged, _muted)),
              ],
            ),
            const SizedBox(height: 13),
            ClipRRect(
              borderRadius: BorderRadius.circular(20),
              child: Row(
                children: [
                  if (total > 0 && (advances ?? 0) > 0)
                    Expanded(
                      flex: math.max(1, advances!.round()),
                      child: Container(height: 10, color: _green),
                    ),
                  if (total > 0 && (declines ?? 0) > 0)
                    Expanded(
                      flex: math.max(1, declines!.round()),
                      child: Container(height: 10, color: _red),
                    ),
                  if (total > 0 && unchanged > 0)
                    Expanded(
                      flex: math.max(1, unchanged.round()),
                      child: Container(height: 10, color: _muted),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _breadthMetric(String label, dynamic value, Color color) => Column(
    children: [
      Text(
        _fmt(value, decimals: 0),
        style: _text(18, color: color, weight: FontWeight.w700),
      ),
      Text(label, style: _text(9.5, color: _muted)),
    ],
  );

  Widget _input(
    TextEditingController controller,
    String hint, {
    ValueChanged<String>? onChanged,
    ValueChanged<String>? onSubmitted,
    Widget? suffix,
  }) => TextField(
    controller: controller,
    style: _text(12, weight: FontWeight.w600),
    autocorrect: false,
    textCapitalization: TextCapitalization.characters,
    onChanged: onChanged,
    onSubmitted: onSubmitted,
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: _text(11, color: _muted),
      filled: true,
      fillColor: _paper,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      enabledBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: _stroke),
        borderRadius: BorderRadius.circular(14),
      ),
      focusedBorder: OutlineInputBorder(
        borderSide: const BorderSide(color: _brand, width: 1.3),
        borderRadius: BorderRadius.circular(14),
      ),
      suffixIcon: suffix,
      isDense: true,
    ),
  );

  Widget _button(
    String label,
    VoidCallback? onTap, {
    IconData icon = Icons.arrow_forward_rounded,
  }) => InkWell(
    borderRadius: BorderRadius.circular(14),
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        gradient: onTap != null
            ? const LinearGradient(
                colors: [Color(0xFF244DD5), Color(0xFF376BEF)],
              )
            : null,
        color: onTap == null ? const Color(0xFFD4DBE8) : null,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, size: 16, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            label,
            style: _text(10.5, color: Colors.white, weight: FontWeight.w700),
          ),
        ],
      ),
    ),
  );

  void _onSearchChanged(String value) {
    _searchTimer?.cancel();
    final query = _sanitize(value);
    if (query.length < 2) {
      setState(() {
        _suggestions = [];
        _searching = false;
      });
      return;
    }
    _searchTimer = Timer(const Duration(milliseconds: 500), () async {
      if (!mounted) return;
      setState(() => _searching = true);
      try {
        final response = await _service.request(
          'search/${Uri.encodeComponent(query)}',
        );
        if (!mounted || _sanitize(_symbolField.text) != query) return;
        setState(() {
          _suggestions = _items(response, 'results').take(8).toList();
          _searching = false;
        });
      } catch (_) {
        if (mounted) {
          setState(() {
            _searching = false;
            _suggestions = [];
          });
        }
      }
    });
  }

  static String _sanitize(String raw) =>
      raw.trim().toUpperCase().replaceAll(RegExp('[^A-Z0-9&-]'), '');

  Future<void> _loadStock([String? requested, bool silent = false]) async {
    final value = _sanitize(requested ?? _symbolField.text);
    if (value.isEmpty || _researchRequestInFlight) return;
    _researchRequestInFlight = true;
    _lastResearchRefresh = DateTime.now();
    _searchTimer?.cancel();
    _symbolField.text = value;
    if (!silent) {
      setState(() {
        _selectedTab = 1;
        _loadingStock = true;
        _stockError = null;
        _symbol = value;
        _suggestions = [];
        _stock = {};
      });
    }

    const endpoints = [
      'quote',
      '52-week',
      'history',
      'volume-analysis',
      'actions',
    ];
    final result = <String, dynamic>{};
    // A failed provider does not prevent displaying other successful panels.
    await Future.wait(
      endpoints.map((path) async {
        try {
          result[path] = await _service.request('$path/$value');
        } catch (e) {
          result[path] = {'_error': e.toString()};
        }
      }),
    );
    _researchRequestInFlight = false;
    if (!mounted || _symbol != value) return;
    final allFailed = result.values.every((v) => _map(v).containsKey('_error'));
    setState(() {
      _loadingStock = false;
      if (!allFailed || !silent) _stock = result;
      if (allFailed && !silent) {
        _stockError =
            'Stock data is temporarily unavailable. Please try again.';
      }
    });
  }

  Map<String, dynamic> _stockSection(String name) => _map(_stock[name]);

  Widget _explorer() {
    final quote = _stockSection('quote');
    final q = _map(quote['stock']);
    final historical = _stockSection('history');
    final range = _stockSection('52-week');
    final volume = _stockSection('volume-analysis');
    final actions = _stockSection('actions');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sectionHeading(
                Icons.travel_explore_rounded,
                'Stock Explorer',
                subtitle: 'Search an NSE symbol to view company research',
              ),
              _nseSymbolHint(),
              _input(
                _symbolField,
                'e.g. RELIANCE, TCS, HDFCBANK',
                onChanged: _onSearchChanged,
                onSubmitted: (_) => _loadStock(),
                suffix: _searching
                    ? const Padding(
                        padding: EdgeInsets.all(13),
                        child: SizedBox(
                          width: 15,
                          height: 15,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                      )
                    : const Icon(Icons.search_rounded, color: _brand),
              ),
              if (_suggestions.isNotEmpty) ...[
                const SizedBox(height: 7),
                Container(
                  constraints: const BoxConstraints(maxHeight: 205),
                  decoration: BoxDecoration(
                    border: Border.all(color: _stroke),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: _suggestions.map((raw) {
                      final item = _map(raw);
                      final symbol = '${item['symbol'] ?? ''}';
                      return ListTile(
                        dense: true,
                        title: Text(
                          symbol,
                          style: _text(11.5, weight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          '${item['company_name'] ?? item['name'] ?? ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _text(9.5, color: _muted),
                        ),
                        onTap: () => _loadStock(symbol),
                      );
                    }).toList(),
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Quotes may be delayed or show last close.',
                      style: _text(9.5, color: _muted),
                    ),
                  ),
                  _button('Analyze', _loadingStock ? null : _loadStock),
                ],
              ),
            ],
          ),
        ),
        if (_loadingStock)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 25),
            child: Column(
              children: [
                const Center(child: CircularProgressIndicator(color: _brand)),
                const SizedBox(height: 11),
                Text('Analyzing $_symbol…', style: _text(11, color: _muted)),
              ],
            ),
          ),
        if (_stockError != null)
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: _card(child: _empty(_stockError!)),
          ),
        if (!_loadingStock && _symbol.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: _card(
              child: _empty(
                'Search a stock to begin',
                detail:
                    'Price, trend, RSI, volume, 52-week range and corporate actions will appear here.',
              ),
            ),
          ),
        if (!_loadingStock && _symbol.isNotEmpty && _stockError == null) ...[
          const SizedBox(height: 16),
          _quotePanel(quote, q),
          const SizedBox(height: 16),
          _pricePanel(historical),
          const SizedBox(height: 16),
          _rangePanel(range),
          const SizedBox(height: 16),
          _volumeAnalysisPanel(volume),
          const SizedBox(height: 16),
          _stockActionsPanel(actions),
        ],
      ],
    );
  }

  Widget _quotePanel(Map<String, dynamic> source, Map<String, dynamic> quote) {
    final valid = _num(quote['lastTradedPrice']) != null;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(_symbol, style: _text(19, weight: FontWeight.w700)),
              ),
              _tag(
                source['source'] == 'last_close'
                    ? 'Last close'
                    : 'Delayed quote',
              ),
            ],
          ),
          if (valid) ...[
            const SizedBox(height: 7),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Flexible(
                  child: Text(
                    _fmt(quote['lastTradedPrice'], prefix: '₹'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _text(27, weight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 9),
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(
                    _pct(quote['perChange']),
                    style: _text(
                      12,
                      color: _colorFor(quote['perChange']),
                      weight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 15),
            LayoutBuilder(
              builder: (context, constraints) {
                final width = (constraints.maxWidth - 8) / 2;
                final metrics = <(String, dynamic)>[
                  ('Open', quote['openPrice']),
                  ('High', quote['highPrice']),
                  ('Low', quote['lowPrice']),
                  ('Volume', quote['volume']),
                  ('52-week high', quote['fiftyTwoWeekHigh']),
                  ('52-week low', quote['fiftyTwoWeekLow']),
                ];
                return Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: metrics
                      .map(
                        (e) => SizedBox(
                          width: width,
                          child: Container(
                            padding: const EdgeInsets.all(11),
                            decoration: BoxDecoration(
                              color: _paper,
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(e.$1, style: _text(9.5, color: _muted)),
                                Text(
                                  e.$1 == 'Volume'
                                      ? _compactVolume(e.$2)
                                      : _fmt(e.$2, prefix: '₹'),
                                  style: _text(12.5, weight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        ),
                      )
                      .toList(),
                );
              },
            ),
            const SizedBox(height: 9),
            Text(
              source['source'] == 'last_close'
                  ? 'Last closing session: ${source['date'] ?? '—'}'
                  : 'Price source: latest available market quote (delayed)',
              style: _text(9.5, color: _muted),
            ),
          ] else
            _empty('No quotation found for $_symbol'),
        ],
      ),
    );
  }

  Widget _pricePanel(Map<String, dynamic> d) {
    final rawCloses = _items(d, 'closes');
    final closes = rawCloses.map(_num).whereType<double>().toList();
    final ma20 = _items(d, 'ma20').map(_num).toList();
    final ma50 = _items(d, 'ma50').map(_num).toList();
    final rsi = _items(d, 'rsi14').map(_num).whereType<double>().toList();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.show_chart_rounded,
            'Price performance',
            subtitle: 'Historical closing prices · moving averages',
          ),
          if (closes.length < 2)
            _empty('Historical chart not available')
          else ...[
            Row(
              children: [
                _tag('3 months · OHLCV'),
                const Spacer(),
                Text(
                  'Latest ${_fmt(closes.last, prefix: '₹')}',
                  style: _text(10, color: _brand, weight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 13),
            SizedBox(
              height: 172,
              width: double.infinity,
              child: CustomPaint(
                painter: _PriceChartPainter(closes, ma20, ma50),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '${_items(d, 'dates').isNotEmpty ? _items(d, 'dates').first : 'Start'}',
                  style: _text(9, color: _muted),
                ),
                Text(
                  '${_items(d, 'dates').isNotEmpty ? _items(d, 'dates').last : 'Latest'}',
                  style: _text(9, color: _muted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _legend('Close', _brand),
                _legend('MA 20', _teal),
                _legend('MA 50', const Color(0xFFF3A54D)),
              ],
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Relative Strength Index (RSI 14)',
                  style: _text(11.5, weight: FontWeight.w700),
                ),
              ),
              _tag(
                rsi.isEmpty ? '—' : rsi.last.toStringAsFixed(1),
                color: _teal,
              ),
            ],
          ),
          const SizedBox(height: 11),
          if (rsi.length < 2)
            _empty('RSI not available')
          else
            SizedBox(
              height: 82,
              width: double.infinity,
              child: CustomPaint(
                painter: _MiniTrendPainter(
                  rsi,
                  _teal,
                  grid: true,
                  fixedMin: 0,
                  fixedMax: 100,
                ),
              ),
            ),
          const SizedBox(height: 7),
          Text(
            'RSI measures historical price momentum. Levels are indicators, not trade recommendations.',
            style: _text(9.5, color: _muted, height: 1.5),
          ),
        ],
      ),
    );
  }

  Widget _legend(String title, Color color) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 3,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 5),
      Text(title, style: _text(9.5, color: _muted)),
    ],
  );

  Widget _rangePanel(Map<String, dynamic> d) {
    final low = _num(d['52w_low']);
    final high = _num(d['52w_high']);
    final pos = ((_num(d['position_in_range_pct']) ?? 0) / 100)
        .clamp(0, 1)
        .toDouble();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(Icons.linear_scale_rounded, '52-week price range'),
          if (low == null || high == null)
            _empty('52-week data not available')
          else ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    _fmt(low, prefix: '₹'),
                    style: _text(15, weight: FontWeight.w700),
                  ),
                ),
                Text(
                  _fmt(high, prefix: '₹'),
                  style: _text(15, weight: FontWeight.w700),
                ),
              ],
            ),
            const SizedBox(height: 9),
            SizedBox(
              height: 15,
              child: LayoutBuilder(
                builder: (context, constraints) => Stack(
                  children: [
                    Positioned.fill(
                      top: 2,
                      bottom: 2,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [_red, Color(0xFFF4C96C), _green],
                          ),
                          borderRadius: BorderRadius.circular(30),
                        ),
                      ),
                    ),
                    Positioned(
                      left: math.max(0, (constraints.maxWidth - 15) * pos),
                      top: 0,
                      child: Container(
                        width: 15,
                        height: 15,
                        decoration: BoxDecoration(
                          color: _ink,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'From high: ${_pct(d['from_52w_high_pct'])}',
                    style: _text(10, color: _red),
                  ),
                ),
                Expanded(
                  child: Text(
                    'From low: ${_pct(d['from_52w_low_pct'])}',
                    textAlign: TextAlign.end,
                    style: _text(10, color: _green),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _volumeAnalysisPanel(Map<String, dynamic> d) {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.stacked_bar_chart_rounded,
            'Trading activity',
            subtitle: '30-day volume analysis',
          ),
          if (_num(d['avg_volume']) == null)
            _empty('Volume analysis unavailable')
          else ...[
            Row(
              children: [
                Expanded(
                  child: _metricBox(
                    'Average volume',
                    _compactVolume(d['avg_volume']),
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _metricBox(
                    'Latest volume',
                    _compactVolume(d['last_volume']),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 9),
            Row(
              children: [
                Expanded(
                  child: _metricBox(
                    'Spike days (>2x)',
                    '${d['volume_spike_days'] ?? '—'}',
                  ),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: _metricBox('Vs. average', _pct(d['last_vs_avg_pct'])),
                ),
              ],
            ),
            const SizedBox(height: 12),
            ..._items(d, 'recent_5_days').map((raw) {
              final item = _map(raw);
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '${item['date'] ?? '—'}',
                        style: _text(10.5, color: _muted),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _compactVolume(item['volume']),
                        textAlign: TextAlign.center,
                        style: _text(10.5, weight: FontWeight.w600),
                      ),
                    ),
                    Expanded(
                      child: Text(
                        _pct(item['vs_avg_pct']),
                        textAlign: TextAlign.end,
                        style: _text(
                          10.5,
                          color: _colorFor(item['vs_avg_pct']),
                          weight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }),
          ],
        ],
      ),
    );
  }

  Widget _metricBox(String label, String value) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: _paper,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: _text(9.5, color: _muted)),
        const SizedBox(height: 4),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: _text(15, weight: FontWeight.w700),
        ),
      ],
    ),
  );

  Widget _stockActionsPanel(Map<String, dynamic> d) {
    final actions = _items(d, 'actions');
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.event_note_rounded,
            'Company actions',
            subtitle: 'Recorded corporate actions over 12 months',
          ),
          if (actions.isEmpty)
            _empty('No corporate actions found for $_symbol')
          else
            ...actions
                .take(12)
                .map((raw) => _actionRow(_map(raw), openStock: false)),
        ],
      ),
    );
  }

  Widget _insights() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _comparePanel(),
      const SizedBox(height: 16),
      _pivotPanel(),
      const SizedBox(height: 16),
      _corporateActionsPanel(),
    ],
  );

  Future<void> _compare() async {
    if (_loadingCompare) return;
    final symbols = _compareField.text
        .toUpperCase()
        .split(',')
        .map(_sanitize)
        .where((v) => v.isNotEmpty)
        .toSet()
        .take(5)
        .toList();
    if (symbols.length < 2) {
      setState(
        () => _compareError = 'Enter at least two different NSE symbols.',
      );
      return;
    }
    setState(() {
      _loadingCompare = true;
      _compareError = null;
      _comparison = null;
    });
    try {
      final res = await _service.request('compare', {
        'symbols': symbols.join(','),
        'months': '$_compareMonths',
      });
      if (!mounted) return;
      setState(() {
        _comparison = res;
        _compareError = res['error']?.toString();
      });
    } catch (e) {
      if (mounted) setState(() => _compareError = 'Comparison unavailable: $e');
    } finally {
      if (mounted) setState(() => _loadingCompare = false);
    }
  }

  Widget _comparePanel() {
    final results = _comparison == null
        ? <dynamic>[]
        : _items(_comparison!, 'stocks');
    final maxValue = results.fold<double>(
      1,
      (n, row) => math.max(n, (_num(_map(row)['return_pct']) ?? 0).abs()),
    );
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.compare_arrows_rounded,
            'Compare stocks',
            subtitle: 'Relative historical returns · up to five symbols',
          ),
          _nseSymbolHint(),
          _input(
            _compareField,
            'RELIANCE,TCS,INFY',
            onSubmitted: (_) => _compare(),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [1, 3, 6, 12, 24].map((months) {
                      final selected = _compareMonths == months;
                      return Padding(
                        padding: const EdgeInsets.only(right: 5),
                        child: ChoiceChip(
                          label: Text(
                            '${months}M',
                            style: _text(
                              9.5,
                              color: selected ? Colors.white : _muted,
                              weight: FontWeight.w600,
                            ),
                          ),
                          selected: selected,
                          selectedColor: _brand,
                          backgroundColor: _paper,
                          side: const BorderSide(color: _stroke),
                          visualDensity: VisualDensity.compact,
                          showCheckmark: false,
                          onSelected: (_) =>
                              setState(() => _compareMonths = months),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(width: 7),
              _button('Compare', _loadingCompare ? null : _compare),
            ],
          ),
          if (_loadingCompare)
            const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: CircularProgressIndicator(color: _brand)),
            ),
          if (_compareError != null)
            Padding(
              padding: const EdgeInsets.only(top: 11),
              child: Text(_compareError!, style: _text(10.5, color: _red)),
            ),
          if (results.isNotEmpty) ...[
            const SizedBox(height: 13),
            ...results.map((raw) {
              final d = _map(raw);
              final ret = _num(d['return_pct']) ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 14),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${d['symbol'] ?? '—'}',
                            style: _text(11.5, weight: FontWeight.w700),
                          ),
                        ),
                        Text(
                          _pct(ret),
                          style: _text(
                            12,
                            color: _colorFor(ret),
                            weight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        minHeight: 7,
                        value: (ret.abs() / maxValue).clamp(0, 1).toDouble(),
                        color: _colorFor(ret),
                        backgroundColor: _paper,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '${_fmt(d['start_price'], prefix: '₹')} → ${_fmt(d['end_price'], prefix: '₹')}   ·   Max drawdown ${_pct(d['max_drawdown'])}',
                        style: _text(9.5, color: _muted),
                      ),
                    ),
                  ],
                ),
              );
            }),
            Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: _paper,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Best: ${_comparison?['best_performer'] ?? '—'}',
                      style: _text(
                        10.5,
                        color: _green,
                        weight: FontWeight.w700,
                      ),
                    ),
                  ),
                  Expanded(
                    child: Text(
                      'Worst: ${_comparison?['worst_performer'] ?? '—'}',
                      textAlign: TextAlign.end,
                      style: _text(10.5, color: _red, weight: FontWeight.w700),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _getPivot([String? target]) async {
    final symbol = _sanitize(target ?? _pivotField.text);
    if (symbol.isEmpty || _loadingPivot) return;
    setState(() {
      _loadingPivot = true;
      _pivotError = null;
      _pivots = null;
      _pivotTarget = symbol;
    });
    try {
      final res = await _service.request('pivot/$symbol');
      if (!mounted) return;
      setState(() {
        _pivots = res;
        if (res['pending'] == true) {
          _pivotError = 'Previous-session OHLC is not yet available.';
        }
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => _pivotError =
              'Pivot data unavailable. Previous-session candles may be pending.',
        );
      }
    } finally {
      if (mounted) setState(() => _loadingPivot = false);
    }
  }

  Widget _pivotPanel() {
    final bar = _map(_pivots?['bar']);
    final levels = _map(_pivots?['levels']);
    const columns = ['S3', 'S2', 'S1', 'P', 'R1', 'R2', 'R3'];
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.tune_rounded,
            'Pivot levels',
            subtitle: 'Classic, Fibonacci and Camarilla reference levels',
          ),
          _nseSymbolHint(),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final symbol in ['NIFTY', 'BANKNIFTY', 'SENSEX'])
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ActionChip(
                      onPressed: _loadingPivot ? null : () => _getPivot(symbol),
                      backgroundColor: _pivotTarget == symbol
                          ? _brand.withValues(alpha: .1)
                          : _paper,
                      side: BorderSide(
                        color: _pivotTarget == symbol ? _brand : _stroke,
                      ),
                      label: Text(
                        symbol,
                        style: _text(
                          10,
                          color: _pivotTarget == symbol ? _brand : _muted,
                          weight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _input(
                  _pivotField,
                  'Or NSE symbol',
                  onSubmitted: (_) => _getPivot(),
                ),
              ),
              const SizedBox(width: 9),
              _button('Levels', _loadingPivot ? null : _getPivot),
            ],
          ),
          if (_loadingPivot)
            const Padding(
              padding: EdgeInsets.all(18),
              child: Center(child: CircularProgressIndicator(color: _brand)),
            ),
          if (_pivotError != null)
            Padding(
              padding: const EdgeInsets.only(top: 11),
              child: Text(_pivotError!, style: _text(10.5, color: _red)),
            ),
          if (levels.isNotEmpty) ...[
            const SizedBox(height: 14),
            _tag(
              '${bar['name'] ?? _pivotTarget} · Session ${bar['date'] ?? '—'}',
            ),
            const SizedBox(height: 9),
            Text(
              'High ${_fmt(bar['high'])}   ·   Low ${_fmt(bar['low'])}   ·   Close ${_fmt(bar['close'])}',
              style: _text(9.5, color: _muted),
            ),
            const SizedBox(height: 12),
            ...levels.entries.map((entry) {
              final row = _map(entry.value);
              return Padding(
                padding: const EdgeInsets.only(bottom: 11),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      entry.key,
                      style: _text(11.5, weight: FontWeight.w700),
                    ),
                    const SizedBox(height: 7),
                    LayoutBuilder(
                      builder: (context, box) {
                        final width = (box.maxWidth - 12) / 4;
                        return Wrap(
                          spacing: 4,
                          runSpacing: 5,
                          children: columns.map((key) {
                            final color = key == 'P'
                                ? _brand
                                : key.startsWith('R')
                                ? _red
                                : _green;
                            return SizedBox(
                              width: width,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 4,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: .07),
                                  borderRadius: BorderRadius.circular(9),
                                ),
                                child: Column(
                                  children: [
                                    Text(
                                      key == 'P' ? 'Pivot' : key,
                                      style: _text(
                                        9,
                                        color: color,
                                        weight: FontWeight.w700,
                                      ),
                                    ),
                                    Text(
                                      _fmt(row[key]),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: _text(9, weight: FontWeight.w700),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        );
                      },
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 3),
            Text(
              'Technical levels are historical references, not predictions.',
              style: _text(9.5, color: _muted),
            ),
          ],
        ],
      ),
    );
  }

  Widget _corporateActionsPanel() {
    final d = _section('actions');
    final all = _items(d, 'items').map(_map).toList();
    final now = DateTime.now();
    final filtered = all.where((a) {
      if (_actionFilter == 'All') return true;
      if (_actionFilter == 'New 7d') {
        final date = DateTime.tryParse('${a['exDate'] ?? ''}');
        return date != null &&
            !date.isBefore(now.subtract(const Duration(days: 7))) &&
            !date.isAfter(now);
      }
      return '${a['actionType'] ?? ''}'.toUpperCase() ==
          _actionFilter.toUpperCase();
    }).toList();
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _sectionHeading(
            Icons.newspaper_rounded,
            'Corporate action calendar',
            subtitle: 'Dividends, bonuses and splits · selected NSE universe',
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ['All', 'New 7d', 'DIVIDEND', 'BONUS', 'SPLIT'].map((
                filter,
              ) {
                final on = _actionFilter == filter;
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: ChoiceChip(
                    selected: on,
                    onSelected: (_) => setState(() {
                      _actionFilter = filter;
                      _actionsShown = 12;
                    }),
                    selectedColor: _brand,
                    backgroundColor: _paper,
                    showCheckmark: false,
                    side: const BorderSide(color: _stroke),
                    label: Text(
                      filter,
                      style: _text(
                        9.5,
                        color: on ? Colors.white : _muted,
                        weight: FontWeight.w600,
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          if (filtered.isEmpty)
            _empty(
              all.isEmpty
                  ? 'Corporate action feed is being prepared.'
                  : 'No matching corporate actions.',
            )
          else
            ...filtered.take(_actionsShown).map((a) => _actionRow(a)),
          if (filtered.length > _actionsShown)
            Align(
              alignment: Alignment.center,
              child: TextButton(
                onPressed: () => setState(() => _actionsShown += 12),
                child: Text(
                  'View more (${filtered.length - _actionsShown} remaining)',
                  style: _text(10.5, color: _brand, weight: FontWeight.w700),
                ),
              ),
            ),
          if (d['partial'] == true)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Partial coverage · some stock disclosures may not be included.',
                style: _text(9, color: _muted),
              ),
            ),
        ],
      ),
    );
  }

  Widget _actionRow(Map<String, dynamic> action, {bool openStock = true}) {
    final type = '${action['actionType'] ?? 'OTHER'}';
    final color = type == 'DIVIDEND'
        ? _green
        : type == 'BONUS'
        ? _brand
        : _muted;
    final symbol = '${action['symbol'] ?? _symbol}';
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(13),
        onTap: openStock && symbol.isNotEmpty ? () => _loadStock(symbol) : null,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _paper,
            borderRadius: BorderRadius.circular(13),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      symbol,
                      style: _text(11.5, weight: FontWeight.w700),
                    ),
                  ),
                  _tag(type, color: color),
                ],
              ),
              const SizedBox(height: 5),
              Text(
                '${action['purpose'] ?? 'Corporate action'}',
                style: _text(10.5, color: _ink, height: 1.5),
              ),
              const SizedBox(height: 3),
              Text(
                'Ex-date: ${action['exDate'] ?? '—'}${openStock ? '   ·   Tap to explore' : ''}',
                style: _text(9, color: _muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniTrendPainter extends CustomPainter {
  const _MiniTrendPainter(
    this.values,
    this.line, {
    this.grid = false,
    this.fixedMin,
    this.fixedMax,
  });
  final List<double> values;
  final Color line;
  final bool grid;
  final double? fixedMin;
  final double? fixedMax;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || values.length < 2) return;
    final low = fixedMin ?? values.reduce(math.min);
    final high = fixedMax ?? values.reduce(math.max);
    final span = math.max((high - low).abs(), .000001);
    if (grid) {
      for (var i = 1; i <= 3; i++) {
        final y = size.height * i / 4;
        canvas.drawLine(
          Offset(0, y),
          Offset(size.width, y),
          Paint()
            ..color = const Color(0xFFE5EDF3)
            ..strokeWidth = 1,
        );
      }
    }
    final path = Path();
    for (var i = 0; i < values.length; i++) {
      final x = i * size.width / (values.length - 1);
      final y =
          4 +
          (size.height - 8) * (1 - ((values[i] - low) / span).clamp(0.0, 1.0));
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(covariant _MiniTrendPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.line != line ||
      oldDelegate.fixedMin != fixedMin ||
      oldDelegate.fixedMax != fixedMax;
}

class _PriceChartPainter extends CustomPainter {
  const _PriceChartPainter(this.close, this.ma20, this.ma50);
  final List<double> close;
  final List<double?> ma20;
  final List<double?> ma50;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || close.length < 2) return;
    final all = <double>[
      ...close,
      ...ma20.whereType<double>(),
      ...ma50.whereType<double>(),
    ];
    final minValue = all.reduce(math.min);
    final maxValue = all.reduce(math.max);
    final margin = math.max(1.0, (maxValue - minValue) * .12);
    final low = minValue - margin;
    final span = math.max(1, maxValue - minValue + margin * 2);
    final height = size.height - 12;
    for (var i = 1; i <= 4; i++) {
      final y = height * i / 5;
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        Paint()
          ..color = const Color(0xFFE5EDF3)
          ..strokeWidth = 1,
      );
    }
    void draw(List<double?> points, Color color, double stroke) {
      final path = Path();
      var started = false;
      for (var i = 0; i < points.length; i++) {
        final value = points[i];
        if (value == null) {
          started = false;
          continue;
        }
        final x = i * size.width / (points.length - 1);
        final y = height - (value - low) / span * height;
        if (started) {
          path.lineTo(x, y);
        } else {
          path.moveTo(x, y);
          started = true;
        }
      }
      canvas.drawPath(
        path,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeJoin = StrokeJoin.round,
      );
    }

    draw(ma50, const Color(0xFFF3A54D), 1.5);
    draw(ma20, const Color(0xFF11B5A1), 1.5);
    draw(close, const Color(0xFF244DD5), 2.5);
  }

  @override
  bool shouldRepaint(covariant _PriceChartPainter old) =>
      old.close != close || old.ma20 != ma20 || old.ma50 != ma50;
}
