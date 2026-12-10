import 'dart:convert';

import 'package:profit_from_it_investors/network/http_request.dart';
import 'package:profit_from_it_investors/utility/local_storage.dart';

/// One lightweight, shared request for ALL combined tabs; 5-minute server
/// snapshot and 90-second in-app reuse. Details load only when opened.
class ClientAggregateService {
  static Future<Map<String, dynamic>>? _inFlight;
  static String _accountKey = '';
  static DateTime? _expiresAt;

  static Future<Map<String, dynamic>> overview({bool refresh = false}) async {
    final account = await LocalStorage.getId();
    if (_accountKey != account || refresh) {
      _accountKey = account;
      _inFlight = null;
      _expiresAt = null;
    }
    if (_inFlight != null &&
        _expiresAt != null &&
        DateTime.now().isBefore(_expiresAt!)) {
      return _inFlight!;
    }
    final pending = _get('client-aggregate/overview');
    _inFlight = pending;
    _expiresAt = DateTime.now().add(const Duration(seconds: 90));
    try {
      return await pending;
    } catch (_) {
      _inFlight = null; // retry failures; never cache an error as zero.
      _expiresAt = null;
      rethrow;
    }
  }

  static Future<Map<String, dynamic>> page(String section, int page) async {
    assert(
      section == 'clients' ||
          section == 'holdings' ||
          section == 'transactions',
    );
    final url = section == 'transactions'
        ? 'client-aggregate-transactions?page=$page'
        : 'client-aggregate/$section?page=$page';
    return _get(url);
  }

  static Future<Map<String, dynamic>> _get(String path) async {
    final response = await httpGet(path);
    if (response == null || response.statusCode != 200) {
      throw StateError(
        response?.statusCode == 503
            ? 'Portfolio totals are being prepared. Please retry shortly.'
            : 'Could not load the combined portfolio. Please retry.',
      );
    }
    final parsed = jsonDecode(response.body);
    if (parsed is! Map || parsed['status'] != 200 || parsed['data'] is! Map) {
      throw StateError('The server returned an unexpected response.');
    }
    return Map<String, dynamic>.from(parsed['data'] as Map);
  }

  static void clear() {
    _accountKey = '';
    _inFlight = null;
    _expiresAt = null;
  }
}
