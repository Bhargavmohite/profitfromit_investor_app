import 'dart:convert';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';
import 'package:profit_from_it_investors/utility/app_activity_route_aware.dart';
import 'package:profit_from_it_investors/utility/session_manager.dart';

/// Native Flutter screen. Pass the existing authenticated API base URL (ending
/// in /api/), bearer token and currently selected client id. Never persist a
/// new token here or put one in the URL. Rebuild with a new key on account switch.
class MonthlyWealthScreen extends StatefulWidget {
  const MonthlyWealthScreen({super.key, required this.apiBaseUrl,
    required this.bearerToken, this.activeClientId});
  final String apiBaseUrl, bearerToken;
  final int? activeClientId;
  @override
  State<MonthlyWealthScreen> createState() => _MonthlyWealthScreenState();
}

class _MonthlyWealthScreenState extends State<MonthlyWealthScreen>
    with AppActivityRouteAware<MonthlyWealthScreen> {
  @override
  String get activityScreenKey => 'monthly_reviews';
  final _http = http.Client();
  final _pager = PageController(keepPage:false);
  final _money = NumberFormat.currency(locale: 'en_IN', symbol: '₹', decimalDigits: 2);
  List<Map<String, dynamic>> _reports = [];
  Map<String, dynamic>? _report;
  String? _error;
  bool _loading = true, _completing = false, _completed = false;
  int _page = 0, _requestId = 0;
  final Set<int> _seen = {};
  static const _titles = ['Your Month in Numbers','Where Your Wealth Lives',
    'Your Portfolio Stars','The Other Side of the Market','The Balance of Your Wealth',
    'Income Beyond Returns'];
  static const _colors = [Color(0xff102b52), Color(0xff35266b), Color(0xff342a1b),
    Color(0xff512c39), Color(0xff183e53), Color(0xff124c3e)];
  static const _palette = [Color(0xffc9afff), Color(0xff62d2c2), Color(0xfff7bc6e),
    Color(0xff70a7ee), Color(0xffef8ea9), Color(0xffb8d28d), Color(0xffb0bacf)];
  @override
  void initState() { super.initState(); _loadArchive(); }
  @override
  void didUpdateWidget(covariant MonthlyWealthScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeClientId != widget.activeClientId || oldWidget.bearerToken != widget.bearerToken || oldWidget.apiBaseUrl != widget.apiBaseUrl) {
      _report = null; _reports = []; _loadArchive();
    }
  }
  @override
  void dispose() { _http.close(); _pager.dispose(); super.dispose(); }
  Future<Map<String, dynamic>> _api(String path, {bool post = false}) async {
    final base = widget.apiBaseUrl.endsWith('/')
        ? widget.apiBaseUrl : '${widget.apiBaseUrl}/';
    final uri = Uri.parse(base).resolve('monthly-wealth$path');
    if (uri.scheme != 'https') {
      throw Exception('A secure API connection is required.');
    }
    if (widget.activeClientId == null ||
        int.tryParse(SessionManager.userId) != widget.activeClientId) {
      throw Exception('Selected account changed. Close this review and reopen it.');
    }
    final request = http.Request(post ? 'POST' : 'GET', uri)
      ..headers.addAll({
        'Accept': 'application/json',
        'Authorization': 'Bearer ${widget.bearerToken}',
        'user-id': '${widget.activeClientId}',
      })
      ..followRedirects = false;
    final response = await _http.send(request)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 30));
    if (int.tryParse(SessionManager.userId) != widget.activeClientId) {
      throw Exception('Selected account changed. Close this review and reopen it.');
    }
    Map<String, dynamic>? result;
    try {
      final decoded = jsonDecode(response.body);
      if (decoded is Map<String, dynamic>) result = decoded;
    } catch (_) {
      // A proxy or error page may return HTML. Never display raw response bodies.
    }
    final code = result?['code'];
    final status = response.statusCode;
    if (status != 200) {
      debugPrint('[Monthly Reviews] API HTTP $status');
      if (status == 401 || code == 'OTP_REQUIRED') {
        throw Exception('Please sign out from Profile and sign in again using OTP. Then reopen Monthly Reports.');
      }
      if (code == 'ACCOUNT_FORBIDDEN') {
        throw Exception('You are not authorised to view this selected client review.');
      }
      if (code == 'ACCOUNT_INACTIVE') {
        throw Exception('Your account is inactive. Please contact support.');
      }
      if (code == 'ACCOUNT_UNAVAILABLE' || code == 'INVALID_ACCOUNT') {
        throw Exception('Select an active investor account using Family or Switch User on Home.');
      }
      if (code == 'REPORT_NOT_PUBLISHED') {
        throw Exception('This report is not published for the selected account. Refresh to check available reports.');
      }
      if (code == 'INCOMPLETE_REPORT') {
        throw Exception('The published report is incomplete. Please contact support.');
      }
      if (status == 403) {
        throw Exception('Access denied (403). Sign in again using OTP and check that the selected client is authorised.');
      }
      if (status == 404) {
        throw Exception('Monthly Reviews endpoint or report not found (404). Please contact support.');
      }
      if (status == 503) throw Exception('Monthly Reviews are not enabled yet (503).');
      if (status == 429) throw Exception('Too many requests. Please try again shortly.');
      if (status >= 300 && status < 400) {
        throw Exception('Unexpected API redirect ($status). Please contact support.');
      }
      throw Exception('Monthly review is currently unavailable (HTTP $status). Please contact support.');
    }
    if (result == null || result['status'].toString() != '200') {
      throw Exception('Monthly Reviews returned an invalid API response.');
    }
    final data = result['data'];
    // Older completion endpoints return only a success status.
    if (post && data == null) return {};
    if (data is! Map<String, dynamic>) {
      throw Exception('Monthly Reviews returned an invalid data format.');
    }
    if (data['client_id'] != null &&
        int.tryParse(data['client_id'].toString()) != widget.activeClientId) {
      throw Exception('The report account does not match your selection. Reopen Monthly Reports.');
    }
    return data;
  }

  Future<void> _loadArchive() async {
    final id = ++_requestId;
    setState(() { _loading = true; _error = null; _report = null; _reports = []; });
    try {
      final result = await _api('');
      if (!mounted || id != _requestId) return;
      final raw = result['reports'];
      if (raw is! List) throw Exception('The monthly report list is invalid.');
      final list = raw.whereType<Map<String, dynamic>>().where((r) {
        final month = r['month'];
        return month is String && RegExp(r'^\d{4}-(0[1-9]|1[0-2])$').hasMatch(month);
      }).toList();
      if (list.length != raw.length) throw Exception('The monthly report list is incomplete.');
      if (list.isEmpty) {
        setState(() { _reports = []; _loading = false; });
      } else {
        // Keep the spinner visible until the most recent report has loaded.
        _reports = list;
        await _loadMonth(list.first['month'] as String);
      }
    } catch (e) {
      if (mounted && id == _requestId) setState(() { _loading = false; _error = _message(e); });
    }
  }

  Future<void> _loadMonth(String month) async {
    final id = ++_requestId;
    setState(() { _loading = true; _error = null; _report = null; _page = 0; _seen.clear(); _completed = false; _completing = false; });
    try {
      final result = await _api('/${Uri.encodeComponent(month)}');
      if (!mounted || id != _requestId) return;
      final raw = result['cards'];
      if (result['month'] != month || raw is! List || raw.length != 6) {
        throw Exception('This report is incomplete.');
      }
      final cards = <Map<String, dynamic>>[];
      for (var i = 0; i < raw.length; i++) {
        final card = raw[i];
        if (card is! Map<String, dynamic> || card['id'].toString() != '${i+1}' || card['data'] is! Map) {
          throw Exception('This report is incomplete.');
        }
        cards.add(card);
      }
      result['cards'] = cards;
      setState(() {
        _report = result;
        _loading = false;
        _completed = result['completed_at'] != null && result['preview_only'] != true;
        _seen.add(0);
      });
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && id == _requestId && _pager.hasClients) _pager.jumpToPage(0);
      });
    } catch (e) {
      if (mounted && id == _requestId) setState(() { _loading = false; _error = _message(e); });
    }
  }
  Future<void> _complete() async {
    if(_completed || _completing || _seen.length != 6 || _report == null) return;
    final id=_requestId; setState(() => _completing=true);
    try { await _api('/${Uri.encodeComponent(_report!['month'] as String)}/complete',post:true);
      if(mounted && id==_requestId) setState(() { _completed=true; _completing=false; });
    } catch(_) { if(mounted && id==_requestId) {setState(()=>_completing=false); ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Could not record completion. Please try again.'))); } }
  }
  String _message(Object error) {
    final message = error.toString();
    if (message.startsWith('Exception: ') && !message.contains('http')) {
      return message.substring(11);
    }
    return 'Could not load your monthly review. Please check your connection and try again.';
  }
  String _month(String month) { try { return DateFormat('MMMM yyyy').format(DateFormat('yyyy-MM').parseStrict(month)); } catch(_) { return month; } }
  String _rs(dynamic value) => value is num ? _money.format(value) : 'Unavailable';
  String _pct(dynamic value) => value is num ? '${value>0?'+':''}${value.toStringAsFixed(2)}%' : 'Unavailable';
  Color _change(dynamic n) => n is! num || n == 0 ? Colors.white : n < 0 ? const Color(0xffffb4ba) : const Color(0xffa7f0c8);
  Widget _label(String s) => Text(s,style:const TextStyle(color:Color(0xffd4dce5),fontSize:13,letterSpacing:.3));
  Widget _amount(String s,{Color color=Colors.white}) => TweenAnimationBuilder<double>(tween:Tween(begin:0,end:1),duration:const Duration(milliseconds:420),builder:(c,v,child)=>Opacity(opacity:v,child:Transform.translate(offset:Offset(0,8*(1-v)),child:child)),child:Text(s,style:TextStyle(color:color,fontSize:32,fontWeight:FontWeight.w800)));
  Widget _alloc(Map<String,dynamic> data,{required bool sectors}) {
    final items=(data['allocation'] as List? ?? []).whereType<Map<String,dynamic>>().toList();
    if(items.isEmpty)return const Text('No equity holdings for this month.');
    return Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      if(sectors) Center(child:SizedBox(height:178,width:178,child:CustomPaint(painter:_DonutPainter(items,_palette),child:Center(child:Padding(padding:const EdgeInsets.all(37),child:FittedBox(fit:BoxFit.scaleDown,child:Text('${(items.first['percent'] as num).toStringAsFixed(2)}%',style:const TextStyle(fontSize:26,fontWeight:FontWeight.w800)))))))),
      if(!sectors) ClipRRect(borderRadius:BorderRadius.circular(12),child:Row(children:items.where((e)=>(e['percent'] as num)>0).map((e)=>Expanded(flex:math.max(1,((e['percent'] as num)*100).round()).toInt(),child:Container(height:58,color:_palette[items.indexOf(e)%_palette.length]))).toList())),
      const SizedBox(height:14),
      ...List.generate(items.length,(i){final a=items[i];return Padding(padding:const EdgeInsets.only(bottom:10),child:Row(children:[Container(width:10,height:10,decoration:BoxDecoration(color:_palette[i%_palette.length],borderRadius:BorderRadius.circular(3))),const SizedBox(width:10),Expanded(child:Text('${a['label']}')),Text('${(a['percent'] as num).toStringAsFixed(2)}%',style:const TextStyle(fontWeight:FontWeight.w700))]));}),
    ]);
  }
  Widget _movers(Map<String,dynamic> d,bool positive) {
    final rows=(d['holdings'] as List? ?? []).whereType<Map<String,dynamic>>().toList();
    if(rows.isEmpty)return Text('No eligible ${positive?'positive':'negative'} monthly price returns.');
    return Column(children:List.generate(rows.length,(i){final h=rows[i];return Container(margin:const EdgeInsets.only(bottom:14),padding:const EdgeInsets.all(14),decoration:BoxDecoration(color:Colors.white.withValues(alpha:.08),borderRadius:BorderRadius.circular(16)),child:Row(children:[Text('0${i+1}',style:const TextStyle(color:Color(0xffe0c58b),fontWeight:FontWeight.bold,fontSize:20)),const SizedBox(width:12),Expanded(child:Text('${h['name']}',style:const TextStyle(fontWeight:FontWeight.w600))),const SizedBox(width:8),Text(_pct(h['return_pct']),style:TextStyle(color:_change(h['return_pct']),fontSize:18,fontWeight:FontWeight.w800))]));}));
  }
  Widget _story(int i) {
    final d=Map<String,dynamic>.from(_report!['cards'][i]['data'] as Map);
    final children=<Widget>[];
    switch(i){
      case 0: children.addAll([_label('MONTH-END PORTFOLIO VALUE'),_amount(_rs(d['month_end_value'])),const SizedBox(height:18),_label('MONTHLY TIME-WEIGHTED NAV RETURN'),_amount(_pct(d['monthly_return_pct']),color:_change(d['monthly_return_pct'])),const SizedBox(height:18),_label('Opening portfolio value'),Text(_rs(d['opening_value']),style:const TextStyle(fontSize:20)),const SizedBox(height:12),Text('${d['holdings_count']} month-end holdings')]);break;
      case 1: children.add(_alloc(d,sectors:true));break;
      case 2: children.addAll([_label('TOP MONTHLY PRICE PERFORMERS'),_movers(d,true)]);break;
      case 3: children.addAll([_label('HOLDINGS THAT DECLINED THIS MONTH'),_movers(d,false)]);break;
      case 4: children.addAll([_alloc(d,sectors:false),const SizedBox(height:14),_label('NET CASH & SETTLEMENTS'),Text(_rs(d['net_cash_and_settlements']),style:const TextStyle(fontSize:20,fontWeight:FontWeight.w700))]);break;
      case 5: children.addAll([const Center(child:Icon(Icons.savings_outlined,color:Color(0xffe0c58b),size:76)),const SizedBox(height:14),_label('MONTHLY DIVIDEND ENTITLEMENT'),_amount(_rs(d['monthly_dividend'])),const SizedBox(height:18),_label('FINANCIAL YEAR TO DATE'),_amount(_rs(d['fy_dividend'])),const SizedBox(height:12),Text('${d['company_count']} companies this month')]);break;
    }
    return Container(margin:const EdgeInsets.fromLTRB(14,8,14,8),decoration:BoxDecoration(gradient:LinearGradient(colors:[_colors[i],_colors[i].withValues(alpha:.92)],begin:Alignment.topLeft,end:Alignment.bottomRight),borderRadius:BorderRadius.circular(28)),child:DefaultTextStyle(style:const TextStyle(color:Colors.white,fontSize:15,height:1.35),child:LayoutBuilder(builder:(context,c)=>SingleChildScrollView(padding:const EdgeInsets.all(24),child:ConstrainedBox(constraints:BoxConstraints(minHeight:math.max(0,c.maxHeight-48).toDouble()),child:Column(crossAxisAlignment:CrossAxisAlignment.start,mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Column(crossAxisAlignment:CrossAxisAlignment.start,children:[Row(children:[Text('0${i+1} / 06',style:const TextStyle(color:Color(0xffe0c58b),fontWeight:FontWeight.w700)),const Spacer(),Text(_month(_report!['month'] as String))]),const SizedBox(height:24),Text(_titles[i],style:const TextStyle(fontSize:29,fontWeight:FontWeight.w800,height:1.12)),const SizedBox(height:24),...children,if(d['basis']!=null) ...[const SizedBox(height:14),_label('${d['basis']}')],if(i==0 && (_report!['warnings'] as List? ?? []).isNotEmpty)...[const SizedBox(height:14),...(_report!['warnings'] as List).map((w)=>Padding(padding:const EdgeInsets.only(bottom:5),child:_label('$w')))] ]),const Padding(padding:EdgeInsets.only(top:24),child:Text('PROFIT FROM IT  •  YOUR WEALTH STORY',style:TextStyle(color:Color(0xffd6c7a3),fontSize:10,letterSpacing:1,fontWeight:FontWeight.bold)))]))))));
  }
  @override
  Widget build(BuildContext context) {
    return Scaffold(backgroundColor:const Color(0xfff5f7fa),appBar:AppBar(title:const Text('Your Wealth Story'),backgroundColor:const Color(0xfff5f7fa),actions:[IconButton(onPressed:_loading?null:_loadArchive,icon:const Icon(Icons.refresh),tooltip:'Refresh reports')]),body:SafeArea(child:_loading?const Center(child:CircularProgressIndicator()):_error!=null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[Text(_error!,textAlign:TextAlign.center),TextButton(onPressed:_loadArchive,child:const Text('Retry'))]))):_report==null?Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.auto_stories_outlined,size:48),const SizedBox(height:12),const Text('No published monthly reviews for this account yet.',textAlign:TextAlign.center),const SizedBox(height:8),Text('Selected client ID: ${widget.activeClientId}',textAlign:TextAlign.center),const SizedBox(height:12),OutlinedButton(onPressed:_loadArchive,child:const Text('Refresh reports'))]))):Column(children:[if(_report!['preview_only']==true) const Padding(padding:EdgeInsets.all(8),child:Text('Staff preview • Client engagement is not recorded',textAlign:TextAlign.center)),Padding(padding:const EdgeInsets.symmetric(horizontal:18),child:Row(children:[Expanded(child:Text('${_report!['client_name']}',overflow:TextOverflow.ellipsis,style:const TextStyle(fontWeight:FontWeight.w600))),DropdownButton<String>(value:_report!['month'] as String,items:_reports.map((r)=>DropdownMenuItem<String>(value:r['month'] as String,child:Text(_month(r['month'] as String)))).toList(),onChanged:(m){if(m!=null)_loadMonth(m);})])),Padding(padding:const EdgeInsets.fromLTRB(18,8,18,0),child:Row(children:List.generate(6,(i)=>Expanded(child:AnimatedContainer(duration:const Duration(milliseconds:200),margin:const EdgeInsets.symmetric(horizontal:2),height:4,decoration:BoxDecoration(color:_seen.contains(i)?const Color(0xffb99b5f):const Color(0xffdce2eb),borderRadius:BorderRadius.circular(3))))))),Expanded(child:PageView.builder(controller:_pager,itemCount:6,onPageChanged:(i)=>setState((){_page=i;_seen.add(i);}),itemBuilder:(_,i)=>_story(i))),Padding(padding:const EdgeInsets.fromLTRB(18,0,18,8),child:Row(children:[IconButton(onPressed:_page==0?null:()=>_pager.previousPage(duration:const Duration(milliseconds:260),curve:Curves.easeOut),icon:const Icon(Icons.arrow_back),tooltip:'Previous card'),const Spacer(),Text('${_page+1} of 6'),const Spacer(),if(_page<5)IconButton(onPressed:()=>_pager.nextPage(duration:const Duration(milliseconds:260),curve:Curves.easeOut),icon:const Icon(Icons.arrow_forward),tooltip:'Next card')else FilledButton(onPressed:_completed||_completing||_seen.length!=6?null:_complete,child:Text(_completed?'Completed':_completing?'Saving…':_report!['preview_only']==true?'Finish preview':'Finish'))]))])));
  }
}
class _DonutPainter extends CustomPainter {
  _DonutPainter(this.items,this.colors);
  final List<Map<String,dynamic>> items; final List<Color> colors;
  @override
  void paint(Canvas canvas,Size size){final width=27.0;final rect=Offset(width/2,width/2)&Size(size.width-width,size.height-width);final total=items.fold<double>(0,(sum,e)=>sum+(e['percent'] as num).toDouble());if(total<=0)return;double angle=-math.pi/2;for(int i=0;i<items.length;i++){final sweep=2*math.pi*(items[i]['percent'] as num)/total;canvas.drawArc(rect,angle,sweep,false,Paint()..color=colors[i%colors.length]..style=PaintingStyle.stroke..strokeWidth=width);angle+=sweep;}}
  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate)=>oldDelegate.items!=items;
}
