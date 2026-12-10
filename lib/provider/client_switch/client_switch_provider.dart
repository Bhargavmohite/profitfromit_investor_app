import 'package:flutter/material.dart';
import 'package:profit_from_it_investors/model/dashboard_response.dart';
import 'package:profit_from_it_investors/utility/session_manager.dart';

class ClientSwitchProvider extends ChangeNotifier {
  List<ClientList> _clientList = [];
  ClientList? _selectedClient;

  String _ctype = '';
  int? _partnerId;

  int _isReadonlyAdmin = 0;
  bool _canSwitchClients = false;
  int? _masterClientId;
  int? _activeClientId;
  bool _isClientImpersonating = false;
  bool _isSwitching = false;
  bool _isAllClientsMode = false;
  bool _previousIsAllClientsMode = false;
  int? _switchingClientId;

  // Transaction snapshot used to roll back a client switch if the
  // destination Dashboard request fails or times out.
  bool _hasPendingSwitch = false;
  String _previousUserId = '';
  ClientList? _previousSelectedClient;
  int? _previousActiveClientId;
  bool _previousIsClientImpersonating = false;

  List<ClientList> get clientList => _clientList;
  ClientList? get selectedClient => _selectedClient;

  /// The authenticated account can be absent from the backend's client list
  /// (for example, when the list contains investors only). Its ID still comes
  /// from the authenticated Dashboard response, never from another client.
  ClientList? get masterAccount {
    final masterId = _masterClientId;
    if (masterId == null || masterId <= 0) return null;
    for (final client in _clientList) {
      if (client.id == masterId) return client;
    }
    return ClientList(id: masterId);
  }

  /// Show My Account first, without modifying the server-provided client list
  /// or exposing any additional investor accounts.
  List<ClientList> get selectableAccounts {
    final master = masterAccount;
    return [
      if (master != null) master,
      ..._clientList.where(
        (client) => master == null || client.id != master.id,
      ),
    ];
  }

  String get ctype => _ctype;
  int? get partnerId => _partnerId;

  int get isReadonlyAdmin => _isReadonlyAdmin;
  bool get canSwitchClients => _canSwitchClients;
  int? get masterClientId => _masterClientId;
  int? get activeClientId => _activeClientId;
  bool get isClientImpersonating => _isClientImpersonating;
  bool get isSwitching => _isSwitching;
  bool get isAllClientsMode => _isAllClientsMode;
  bool get isReturningFromAllClients =>
      _hasPendingSwitch && _previousIsAllClientsMode;
  bool get isAdminScope =>
      _ctype.trim().toLowerCase() == 'admin' ||
      _ctype.trim().toLowerCase() == 'both' ||
      isReadonlyAdminClient;
  String get allClientsLabel => isPartner ? 'All My Clients' : 'All Clients';
  int? get switchingClientId => _switchingClientId;

  bool get canReturnToMyProfile =>
      canShowAnyClientSwitch &&
      !_isSwitching &&
      (_isAllClientsMode ||
          (_masterClientId != null &&
              SessionManager.userId != _masterClientId.toString()));

  bool get isPartner => _ctype.trim().toLowerCase() == 'partner';

  /// Preserve the OLD readonly-admin rule exactly:
  /// readonly admin was a Client account with is_readonly_admin = 1.
  bool get isReadonlyAdminClient =>
      _ctype.trim().toLowerCase() == 'client' && _isReadonlyAdmin == 1;

  /// PARTNER flow:
  /// Partner can see only the client list returned by the backend.
  bool get canShowSwitchMember =>
      isPartner && _canSwitchClients && _clientList.isNotEmpty;

  /// OLD READONLY ADMIN flow:
  /// Keep the existing "Switch User" behavior.
  bool get canShowSwitchUser =>
      isAdminScope && _canSwitchClients && _clientList.isNotEmpty;

  /// Used internally when either switching mode is allowed.
  bool get canShowAnyClientSwitch => canShowSwitchMember || canShowSwitchUser;

  // A single server-side aggregate request covers all allowed clients.
  // Do not change the user-id header: it must always represent one client.
  bool selectAllClients() {
    if (!canShowAnyClientSwitch || _isSwitching || _isAllClientsMode) {
      return false;
    }
    _clearPendingSwitchSnapshot();
    _isAllClientsMode = true;
    notifyListeners();
    return true;
  }

  /// Called after Dashboard API.
  ///
  /// Dashboard is the source of truth for:
  /// - logged-in account ctype
  /// - partner relationship
  /// - switch permission
  /// - master/partner account
  /// - active client
  /// - allowed client list
  void syncFromDashboard(Data? data) {
    if (data == null) {
      clear(notify: true);
      return;
    }

    if (_isAllClientsMode) {
      return; // An old single-client response must not reset aggregate view.
    }
    _ctype = data.ctype ?? '';
    _partnerId = data.partnerId;

    _isReadonlyAdmin = data.isReadonlyAdmin ?? 0;
    _canSwitchClients = data.canSwitchClients == true;
    _masterClientId = data.masterClientId;
    _activeClientId = data.activeClientId;
    _isClientImpersonating = data.isClientImpersonating == true;
    _clientList = data.clientList ?? <ClientList>[];

    if (!canShowAnyClientSwitch) {
      _selectedClient = null;
      notifyListeners();
      return;
    }

    final String effectiveId =
        (_activeClientId ??
                int.tryParse(SessionManager.userId) ??
                _masterClientId ??
                0)
            .toString();

    try {
      _selectedClient = _clientList.firstWhere(
        (client) => client.id?.toString() == effectiveId,
      );
    } catch (_) {
      try {
        _selectedClient = _clientList.firstWhere(
          (client) => client.id == _masterClientId,
        );
      } catch (_) {
        // Admin/Both's master account is not a Client list entry.
        // Do not falsely highlight the first investor as selected.
        _selectedClient = null;
      }
    }

    notifyListeners();
  }

  bool isSelected(ClientList client) {
    // Aggregate mode is a separate view, even though it intentionally keeps
    // the last individual user-id in the session. No individual row should
    // be marked selected (or treated as a no-op) while viewing combined data.
    final id = client.id;
    return !_isAllClientsMode &&
        id != null &&
        SessionManager.userId == id.toString();
  }

  /// Switches the effective client used by all API requests.
  ///
  /// IMPORTANT:
  /// We intentionally DO NOT call /client/impersonate here.
  /// The authenticated Sanctum token must remain the original/master client.
  ///
  /// The app already sends SessionManager.userId as the `user-id` header on
  /// API requests. DashboardAPIController validates that selected id against
  /// the authenticated master user on every Dashboard request.
  ///
  /// This is the same proven mechanism already used by FamilyProvider.
  Future<bool> selectClient(ClientList client) async {
    final int? targetId = client.id;

    if (targetId == null) {
      return false;
    }

    // Allow BOTH supported switching modes:
    // 1) Partner -> assigned clients
    // 2) Readonly Admin Client -> existing allowed client list
    //
    // A normal Client satisfies neither condition.
    if (!canShowAnyClientSwitch || _isSwitching) {
      return false;
    }

    // Only the authenticated account or a server-authorized client is valid.
    if (targetId != _masterClientId &&
        !_clientList.any((allowed) => allowed.id == targetId)) {
      return false;
    }

    if (isSelected(client)) {
      return false;
    }

    // Save the complete previous switching state BEFORE changing the user-id.
    // The switch remains pending until Home confirms that the destination
    // Dashboard was loaded successfully.
    _hasPendingSwitch = true;
    _previousUserId = SessionManager.userId;
    _previousSelectedClient = _selectedClient;
    _previousActiveClientId = _activeClientId;
    _previousIsClientImpersonating = _isClientImpersonating;
    _previousIsAllClientsMode = _isAllClientsMode;

    _isSwitching = true;
    _switchingClientId = targetId;
    notifyListeners();

    try {
      // httpGet/httpPost automatically send this value as the `user-id`
      // header. Do not mark the switch complete yet; the Dashboard response
      // must validate the selected client first.
      SessionManager.changeUser(targetId.toString());
      _isAllClientsMode = false;

      _activeClientId = targetId;
      _isClientImpersonating =
          _masterClientId != null && targetId != _masterClientId;
      _selectedClient = client;

      notifyListeners();
      return true;
    } catch (e) {
      debugPrint('client switch error =======> $e');
      rollbackPendingSwitch();
      return false;
    }
  }

  /// Finalizes a pending switch only after the destination Dashboard succeeds.
  void confirmPendingSwitch() {
    if (!_hasPendingSwitch && !_isSwitching) {
      return;
    }

    _clearPendingSwitchSnapshot();
    _isSwitching = false;
    _switchingClientId = null;
    notifyListeners();
  }

  /// Restores the previous client if the destination Dashboard fails/times out.
  void rollbackPendingSwitch() {
    if (_hasPendingSwitch) {
      final fallbackUserId = _previousUserId.isNotEmpty
          ? _previousUserId
          : _previousActiveClientId?.toString() ?? '';

      if (fallbackUserId.isNotEmpty) {
        SessionManager.changeUser(fallbackUserId);
      }

      _selectedClient = _previousSelectedClient;
      _activeClientId = _previousActiveClientId;
      _isClientImpersonating = _previousIsClientImpersonating;
      _isAllClientsMode = _previousIsAllClientsMode;
    }

    _clearPendingSwitchSnapshot();
    _isSwitching = false;
    _switchingClientId = null;
    notifyListeners();
  }

  void _clearPendingSwitchSnapshot() {
    _hasPendingSwitch = false;
    _previousUserId = '';
    _previousIsAllClientsMode = false;
    _previousSelectedClient = null;
    _previousActiveClientId = null;
    _previousIsClientImpersonating = false;
  }

  /// Return to the original/master client locally.
  /// The next Dashboard request validates and confirms the state.
  Future<bool> returnToMaster() async {
    final master = masterAccount;
    if (master == null) return false;
    return selectClient(master);
  }

  void clear({bool notify = true}) {
    _clientList = [];
    _selectedClient = null;
    _ctype = '';
    _partnerId = null;
    _isReadonlyAdmin = 0;
    _canSwitchClients = false;
    _masterClientId = null;
    _activeClientId = null;
    _isClientImpersonating = false;
    _isSwitching = false;
    _switchingClientId = null;
    _isAllClientsMode = false;
    _clearPendingSwitchSnapshot();

    if (notify) {
      notifyListeners();
    }
  }
}
