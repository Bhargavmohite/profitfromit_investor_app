import 'dart:convert';

import 'package:profit_from_it_investors/network/http_request.dart';
import 'package:profit_from_it_investors/utility/local_storage.dart';
import 'package:profit_from_it_investors/utility/session_manager.dart';

/// Mobile Market Data bridge. Overview is a conditional 1s cache read; research
/// requests call the existing throttled NSE endpoints ONLY when requested.
class MarketDataService {
  const MarketDataService();

  static const String _research = 'v1/market';
  static const String _overview = 'market-data/mobile/overview';

  Future<MarketOverviewResult> overview(String? etag) async {
    final token = await LocalStorage.getAccessToken();
    final headers = <String, String>{
      if (token.isNotEmpty) 'Authorization': 'Bearer $token',
      if (SessionManager.userId.isNotEmpty) 'user-id': SessionManager.userId,
      'Accept': 'application/json',
      if (etag != null && etag.isNotEmpty) 'If-None-Match': etag,
    };
    final response = await httpGet(_overview, headers: headers);
    if (response == null) {
      throw const FormatException('No response from server');
    }
    if (response.statusCode == 304) {
      return const MarketOverviewResult(notModified: true);
    }
    if (response.statusCode != 200) {
      throw Exception('Market overview HTTP ${response.statusCode}');
    }
    final data = jsonDecode(response.body);
    if (data is! Map || data['data'] is! Map) {
      throw const FormatException('Invalid market data response');
    }
    return MarketOverviewResult(
      data: Map<String, dynamic>.from(data['data'] as Map),
      etag: response.headers['etag'],
    );
  }

  Future<Map<String, dynamic>> request(
    String path, [
    Map<String, String>? query,
  ]) async {
    final safeUri = Uri(path: '$_research/$path', queryParameters: query);
    final response = await httpGet(safeUri.toString());
    if (response == null ||
        response.statusCode < 200 ||
        response.statusCode >= 300) {
      throw Exception(
        'Market research HTTP ${response?.statusCode ?? 'offline'}',
      );
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) {
      throw const FormatException('Invalid research response');
    }
    return Map<String, dynamic>.from(decoded);
  }
}

class MarketOverviewResult {
  const MarketOverviewResult({this.notModified = false, this.data, this.etag});
  final bool notModified;
  final Map<String, dynamic>? data;
  final String? etag;
}
  