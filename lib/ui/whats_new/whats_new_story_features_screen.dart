import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:profit_from_it_investors/model/whats_new_story_feature.dart';
import 'package:profit_from_it_investors/network/app_activity_service.dart';
import 'package:profit_from_it_investors/ui/analytics_screen/analytics_screen.dart';
import 'package:profit_from_it_investors/ui/authentication/profile_screen/profile_screen.dart';
import 'package:profit_from_it_investors/ui/dashboard_screen/dashboard_screen.dart';
import 'package:profit_from_it_investors/ui/dividend/dividend_screen.dart';
import 'package:profit_from_it_investors/ui/holdings_screen/holdings_screen.dart';
import 'package:profit_from_it_investors/ui/net_contribution/net_contribution_screen.dart';
import 'package:profit_from_it_investors/ui/notifications/notifications_screen.dart';
import 'package:profit_from_it_investors/ui/support_messages/support_messages_screen.dart';
import 'package:profit_from_it_investors/ui/taxometer_screen/taxometer_screen.dart';
import 'package:profit_from_it_investors/ui/todays_gain_loss/todays_gain_loss_screen.dart';
import 'package:profit_from_it_investors/ui/transaction_screen/transaction_screen.dart';
import 'package:profit_from_it_investors/ui/watchlist_screen/watchlist_screen.dart';
import 'package:profit_from_it_investors/utility/app_activity_route_aware.dart';
import 'package:profit_from_it_investors/utility/app_color.dart';
import 'package:video_player/video_player.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// Admin-managed What's New feature cards linked to the announcement video.
/// Opens from Know More after an update, or manually from the sidebar.
class WhatsNewStoryFeaturesScreen extends StatefulWidget {
  const WhatsNewStoryFeaturesScreen({
    super.key,
    required this.bundle,
    required this.openedFromStory,
  });

  final WhatsNewStoryFeatureBundle bundle;
  final bool openedFromStory;

  @override
  State<WhatsNewStoryFeaturesScreen> createState() =>
      _WhatsNewStoryFeaturesScreenState();
}

class _WhatsNewStoryFeaturesScreenState
    extends State<WhatsNewStoryFeaturesScreen>
    with AppActivityRouteAware<WhatsNewStoryFeaturesScreen> {
  @override
  String get activityScreenKey => 'whats_new_features';

  int? _expandedId;
  bool _leaving = false;

  void _close() {
    if (!mounted || _leaving) return;
    _leaving = true;
    if (widget.openedFromStory) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const DashboardScreen()),
        (_) => false,
      );
    } else {
      Navigator.of(context).pop();
    }
  }

  static IconData _icon(String path) {
    switch (path) {
      case 'holdings':
        return Icons.pie_chart_outline_rounded;
      case 'analytics':
        return Icons.insights_rounded;
      case 'taxometer':
        return Icons.speed_rounded;
      case 'movers':
        return Icons.trending_up_rounded;
      case 'todays_gain_loss':
        return Icons.currency_rupee_rounded;
      case 'profile':
        return Icons.person_outline_rounded;
      case 'dividend':
        return Icons.payments_outlined;
      case 'transactions':
        return Icons.swap_horiz_rounded;
      case 'net_contribution':
        return Icons.account_balance_wallet_outlined;
      case 'support_messages':
        return Icons.support_agent_rounded;
      case 'notifications':
        return Icons.notifications_active_outlined;
      default:
        return Icons.auto_awesome_rounded;
    }
  }

  Future<void> _openDestination(String path) async {
    // These values are deliberately mapped to known screens. Never navigate
    // using an untrusted backend string as an arbitrary named route or URL.
    Widget? destination;
    String? trackedScreen;
    switch (path) {
      case 'home':
        destination = const DashboardScreen();
        break;
      case 'holdings':
        destination = const HoldingsScreen();
        break;
      case 'analytics':
        destination = AnalyticsScreen(
          onOpenMenu: () => Navigator.of(context).pop(),
        );
        trackedScreen = 'analytics';
        break;
      case 'taxometer':
        destination = TaxometerScreen(
          onOpenMenu: () => Navigator.of(context).pop(),
        );
        trackedScreen = 'taxometer';
        break;
      case 'movers':
        destination = WatchlistScreen(
          onOpenMenu: () => Navigator.of(context).pop(),
        );
        trackedScreen = 'top_movers';
        break;
      case 'todays_gain_loss':
        destination = const TodaysGainLossScreen();
        break;
      case 'profile':
        destination = const ProfileScreen();
        break;
      case 'dividend':
        destination = const DividendScreen();
        break;
      case 'transactions':
        destination = const TransactionScreen();
        break;
      case 'net_contribution':
        destination = const NetContributionScreen();
        break;
      case 'support_messages':
        destination = const SupportMessagesScreen();
        break;
      case 'notifications':
        destination = const NotificationsScreen();
        break;
    }

    if (!mounted) return;
    if (destination == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('This feature is not available in this app version.'),
        ),
      );
      return;
    }
    if (trackedScreen != null) {
      AppActivityService.instance.reportScreen(trackedScreen);
    }
    if (path == 'home' && widget.openedFromStory) {
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => destination!),
        (_) => false,
      );
    } else {
      await Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => destination!));
    }
  }

  @override
  Widget build(BuildContext context) {
    const navy = Color(0xFF112342);
    const blue = Color(0xFF0D3CCF);
    final items = widget.bundle.items;
    return PopScope(
      canPop: !widget.openedFromStory,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && widget.openedFromStory) _close();
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF4F7FC),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF4F7FC),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            onPressed: _close,
            icon: const Icon(Icons.arrow_back_rounded, color: navy),
            tooltip: 'Back to app',
          ),
          title: Text(
            'What’s New',
            style: GoogleFonts.poppins(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: navy,
            ),
          ),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 17),
              child: Center(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE6EDFF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${items.length} FEATURES',
                    style: GoogleFonts.poppins(
                      fontSize: 9,
                      letterSpacing: .4,
                      fontWeight: FontWeight.w800,
                      color: blue,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              Expanded(
                child: ListView.builder(
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(17, 7, 17, 30),
                  itemCount: items.length + 2,
                  itemBuilder: (context, index) {
                    if (index == 0) return _hero(navy);
                    if (index == 1) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 25, bottom: 15),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Explore this update',
                              style: GoogleFonts.poppins(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: navy,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Select a feature to read the details, watch a demo or try it now.',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                height: 1.55,
                                color: const Color(0xFF718199),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    final item = items[index - 2];
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 13),
                      child: _featureCard(item, index - 1),
                    );
                  },
                ),
              ),
              Container(
                padding: EdgeInsets.fromLTRB(
                  18,
                  12,
                  18,
                  12 + MediaQuery.paddingOf(context).bottom,
                ),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Color(0xFFE4EBF5))),
                ),
                child: SizedBox(
                  width: double.infinity,
                  height: 47,
                  child: FilledButton.icon(
                    onPressed: _close,
                    icon: const Icon(Icons.arrow_forward_rounded, size: 18),
                    label: Text(
                      'Continue to App',
                      style: GoogleFonts.poppins(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: blue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(13),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _hero(Color navy) {
    return Container(
      padding: const EdgeInsets.fromLTRB(23, 24, 23, 23),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0A237D), Color(0xFF0D3CCF), Color(0xFF3876FA)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1744AE).withValues(alpha: .2),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: .15),
              borderRadius: BorderRadius.circular(30),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.auto_awesome_rounded,
                  color: Colors.white,
                  size: 14,
                ),
                const SizedBox(width: 7),
                Text(
                  'LATEST IMPROVEMENTS',
                  style: GoogleFonts.poppins(
                    fontSize: 9,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .7,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            widget.bundle.title,
            style: GoogleFonts.poppins(
              fontSize: 23,
              fontWeight: FontWeight.w800,
              height: 1.2,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 9),
          Text(
            widget.bundle.description?.trim().isNotEmpty == true
                ? widget.bundle.description!
                : 'Discover the latest improvements designed to make your investment journey easier.',
            maxLines: 4,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.poppins(
              color: Colors.white.withValues(alpha: .84),
              fontSize: 11.2,
              height: 1.6,
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              const Icon(
                Icons.check_circle_outline_rounded,
                color: Color(0xFFBBD7FF),
                size: 16,
              ),
              const SizedBox(width: 7),
              Text(
                '${widget.bundle.items.length} improvements to discover',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _featureCard(WhatsNewStoryFeature item, int order) {
    const navy = Color(0xFF152846);
    const blue = Color(0xFF0D3CCF);
    final expanded = _expandedId == item.id;
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: expanded ? const Color(0xFFB9CEFB) : const Color(0xFFE5EBF4),
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF1A3553).withValues(alpha: .045),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(19),
            onTap: () =>
                setState(() => _expandedId = expanded ? null : item.id),
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(13),
                    child: SizedBox(
                      width: 78,
                      height: 92,
                      child: item.coverUrl != null
                          ? Image.network(
                              item.coverUrl!,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) =>
                                  _iconTile(item.destination),
                            )
                          : _iconTile(item.destination),
                    ),
                  ),
                  const SizedBox(width: 13),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FEATURE ${order.toString().padLeft(2, '0')}',
                          style: GoogleFonts.poppins(
                            fontSize: 9,
                            letterSpacing: .7,
                            fontWeight: FontWeight.w800,
                            color: blue,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.title,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            height: 1.35,
                            color: navy,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          item.description,
                          maxLines: expanded ? 3 : 2,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.poppins(
                            fontSize: 10.5,
                            height: 1.55,
                            color: const Color(0xFF74849B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Text(
                              expanded ? 'Show less' : 'Read details',
                              style: GoogleFonts.poppins(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: blue,
                              ),
                            ),
                            const SizedBox(width: 3),
                            Icon(
                              expanded
                                  ? Icons.keyboard_arrow_up_rounded
                                  : Icons.keyboard_arrow_down_rounded,
                              color: blue,
                              size: 17,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 230),
            curve: Curves.easeInOutCubic,
            alignment: Alignment.topCenter,
            child: expanded
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(18, 0, 18, 17),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Divider(height: 18, color: Color(0xFFE7EDF6)),
                        Text(
                          'ABOUT THIS FEATURE',
                          style: GoogleFonts.poppins(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: .8,
                            color: blue,
                          ),
                        ),
                        const SizedBox(height: 8),
                        SelectableText(
                          item.description,
                          style: GoogleFonts.poppins(
                            fontSize: 11.5,
                            height: 1.75,
                            color: const Color(0xFF465974),
                          ),
                        ),
                        if (item.hasVideo) ...[
                          const SizedBox(height: 16),
                          OutlinedButton.icon(
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    _WhatsNewDemoPlayer(feature: item),
                              ),
                            ),
                            icon: const Icon(
                              Icons.play_circle_outline_rounded,
                              size: 19,
                            ),
                            label: Text(
                              'Watch Feature Demo',
                              style: GoogleFonts.poppins(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: blue,
                              side: const BorderSide(color: Color(0xFFCADBFA)),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(11),
                              ),
                            ),
                          ),
                        ],
                        if (item.hasDestination) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            height: 44,
                            child: FilledButton.icon(
                              onPressed: () =>
                                  _openDestination(item.destination),
                              icon: const Icon(
                                Icons.arrow_outward_rounded,
                                size: 17,
                              ),
                              label: Text(
                                item.buttonLabel.isNotEmpty
                                    ? item.buttonLabel
                                    : 'Explore Feature',
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              style: FilledButton.styleFrom(
                                backgroundColor: blue,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _iconTile(String path) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFE5EDFF), Color(0xFFCBDDFD)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: Icon(_icon(path), color: const Color(0xFF2257BF), size: 30),
    );
  }
}

class _WhatsNewDemoPlayer extends StatefulWidget {
  const _WhatsNewDemoPlayer({required this.feature});
  final WhatsNewStoryFeature feature;

  @override
  State<_WhatsNewDemoPlayer> createState() => _WhatsNewDemoPlayerState();
}

class _WhatsNewDemoPlayerState extends State<_WhatsNewDemoPlayer> {
  VideoPlayerController? _video;
  WebViewController? _web;
  bool _ready = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    final feature = widget.feature;
    if (feature.videoSource == 'vimeo') {
      final uri = Uri.tryParse(feature.videoEmbedUrl ?? '');
      final valid =
          uri != null &&
          uri.scheme == 'https' &&
          uri.host.toLowerCase() == 'player.vimeo.com' &&
          uri.userInfo.isEmpty &&
          !uri.hasPort &&
          RegExp(r'^/video/[1-9]\d*/?$').hasMatch(uri.path) &&
          (uri.queryParameters['h'] == null ||
              RegExp(r'^[a-fA-F0-9]{6,}$').hasMatch(uri.queryParameters['h']!));
      if (!valid) {
        setState(() => _error = 'This video link is not supported.');
        return;
      }
      final controller = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        ..setBackgroundColor(Colors.black)
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (_) {
              if (mounted) setState(() => _ready = true);
            },
            onWebResourceError: (error) {
              if (error.isForMainFrame == true && mounted) {
                setState(() => _error = 'Unable to load this demo video.');
              }
            },
          ),
        )
        ..loadRequest(uri);
      if (mounted) setState(() => _web = controller);
      return;
    }
    final uri = Uri.tryParse(feature.videoUrl ?? '');
    if (uri == null || uri.scheme != 'https') {
      setState(() => _error = 'This demo video URL is not secure.');
      return;
    }
    final controller = VideoPlayerController.networkUrl(uri);
    _video = controller;
    try {
      await controller.initialize();
      if (!mounted) return;
      await controller.play();
      if (mounted) setState(() => _ready = true);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to play this demo video.');
    }
  }

  @override
  void dispose() {
    _video?.dispose();
    // WebView is disposed when its route is removed.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0B1831),
      appBar: AppBar(
        title: Text(
          widget.feature.title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.poppins(fontSize: 15, fontWeight: FontWeight.w700),
        ),
        foregroundColor: Colors.white,
        backgroundColor: const Color(0xFF0B1831),
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(25),
                child: Text(
                  _error!,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              )
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (!_ready)
                    const CircularProgressIndicator(color: Colors.white),
                  if (_web != null)
                    SizedBox(
                      height: MediaQuery.sizeOf(context).height * .53,
                      child: WebViewWidget(controller: _web!),
                    ),
                  if (_ready && _video != null) ...[
                    AspectRatio(
                      aspectRatio: _video!.value.aspectRatio,
                      child: VideoPlayer(_video!),
                    ),
                    const SizedBox(height: 18),
                    IconButton.filledTonal(
                      onPressed: () {
                        if (_video!.value.isPlaying) {
                          _video!.pause();
                        } else {
                          _video!.play();
                        }
                        setState(() {});
                      },
                      icon: Icon(
                        _video!.value.isPlaying
                            ? Icons.pause_rounded
                            : Icons.play_arrow_rounded,
                      ),
                      tooltip: 'Play or pause',
                    ),
                  ],
                ],
              ),
      ),
    );
  }
}
