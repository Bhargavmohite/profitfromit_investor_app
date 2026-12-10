import 'dart:convert';

DashboardResponse dashboardResponseFromJson(String str) =>
    DashboardResponse.fromJson(json.decode(str));

String dashboardResponseToJson(DashboardResponse data) =>
    json.encode(data.toJson());

class DashboardResponse {
  int? status;
  String? message;
  Data? data;

  DashboardResponse({this.status, this.message, this.data});

  factory DashboardResponse.fromJson(Map<String, dynamic> json) =>
      DashboardResponse(
        status: json["status"],
        message: json["message"],
        data: json["data"] == null ? null : Data.fromJson(json["data"]),
      );

  Map<String, dynamic> toJson() => {
    "status": status,
    "message": message,
    "data": data?.toJson(),
  };
}

class Data {
  String? name;

  // Logged-in account relationship
  String? ctype;
  int? partnerId;

  int? familyId;
  int? isFamilyMaster;
  bool? canSelectFamily;

  // Readonly-admin client switching
  int? isReadonlyAdmin;
  bool? canSwitchClients;
  int? masterClientId;
  int? activeClientId;
  bool? isClientImpersonating;
  List<ClientList>? clientList;

  String? oldestVoucherDate;
  String? portfolioValue;
  double? xirr;
  String? todaysGainLoss;
  double? todaysGainLossPercentage;
  String? totalGainLoss;
  String? unrealised;
  String? realised;
  String? dividend;

  // Contribution values
  String? payIn;
  String? payOut;
  String? netContribution;

  String? totalHolding;
  String? totalGainer;
  String? totalLoser;

  List<TopHolding>? topHoldings;
  List<DailyGainHolding>? todayGainHoldings;
  List<DailyGainHolding>? totalGainHoldings;
  List<FamilyList>? familyList;

  // Full portfolio-performance curve returned by Dashboard API.
  PortfolioCurve? portfolioCurve;

  Data({
    this.name,
    this.ctype,
    this.partnerId,
    this.familyId,
    this.isFamilyMaster,
    this.canSelectFamily,
    this.isReadonlyAdmin,
    this.canSwitchClients,
    this.masterClientId,
    this.activeClientId,
    this.isClientImpersonating,
    this.clientList,
    this.oldestVoucherDate,
    this.portfolioValue,
    this.xirr,
    this.todaysGainLoss,
    this.todaysGainLossPercentage,
    this.totalGainLoss,
    this.unrealised,
    this.realised,
    this.dividend,
    this.payIn,
    this.payOut,
    this.netContribution,
    this.totalHolding,
    this.totalGainer,
    this.totalLoser,
    this.topHoldings,
    this.todayGainHoldings,
    this.totalGainHoldings,
    this.familyList,
    this.portfolioCurve,
  });

  factory Data.fromJson(Map<String, dynamic> json) => Data(
    name: json["name"]?.toString(),

    ctype: json["ctype"]?.toString(),

    partnerId: json["partner_id"] == null
        ? null
        : int.tryParse(json["partner_id"].toString()),

    familyId: json["family_id"] == null
        ? null
        : int.tryParse(json["family_id"].toString()),

    isFamilyMaster:
        int.tryParse(json["is_family_master"]?.toString() ?? "0") ?? 0,

    canSelectFamily:
        json["can_select_family"] == true ||
        json["can_select_family"]?.toString() == "1" ||
        json["can_select_family"]?.toString().toLowerCase() == "true",

    isReadonlyAdmin:
        int.tryParse(json["is_readonly_admin"]?.toString() ?? "0") ?? 0,

    canSwitchClients:
        json["can_switch_clients"] == true ||
        json["can_switch_clients"]?.toString() == "1" ||
        json["can_switch_clients"]?.toString().toLowerCase() == "true",

    masterClientId: json["master_client_id"] == null
        ? null
        : int.tryParse(json["master_client_id"].toString()),

    activeClientId: json["active_client_id"] == null
        ? null
        : int.tryParse(json["active_client_id"].toString()),

    isClientImpersonating:
        json["is_client_impersonating"] == true ||
        json["is_client_impersonating"]?.toString() == "1" ||
        json["is_client_impersonating"]?.toString().toLowerCase() == "true",

    clientList: json["client_list"] == null
        ? []
        : List<ClientList>.from(
            json["client_list"].map((x) => ClientList.fromJson(x)),
          ),

    oldestVoucherDate: json["oldest_voucher_date"]?.toString(),

    portfolioValue: json["portfolio_value"]?.toString(),

    xirr: double.tryParse(json["xirr"]?.toString() ?? "0") ?? 0.0,

    todaysGainLoss: json["todays_gain_loss"]?.toString(),

    todaysGainLossPercentage:
        double.tryParse(
          json["todays_gain_loss_percentage"]?.toString() ?? "0",
        ) ??
        0.0,

    totalGainLoss: json["total_gain_loss"]?.toString(),

    unrealised: json["unrealised"]?.toString(),

    realised: json["realised"]?.toString(),

    dividend: json["dividend"]?.toString(),

    // =============================
    // CONTRIBUTION
    // =============================
    payIn: json["pay_in"]?.toString(),

    payOut: json["pay_out"]?.toString(),

    netContribution: json["net_contribution"]?.toString(),

    totalHolding: json["total_holding"]?.toString() ?? "0",

    totalGainer: json["total_gainer"]?.toString() ?? "0",

    totalLoser: json["total_loser"]?.toString() ?? "0",

    topHoldings: json["top_holdings"] == null
        ? []
        : List<TopHolding>.from(
            json["top_holdings"].map((x) => TopHolding.fromJson(x)),
          ),

    todayGainHoldings: json["today_gain_holdings"] == null
        ? null
        : List<DailyGainHolding>.from(
            json["today_gain_holdings"].map(
              (x) => DailyGainHolding.fromJson(x),
            ),
          ),

    totalGainHoldings: json["total_gain_holdings"] == null
        ? null
        : List<DailyGainHolding>.from(
            json["total_gain_holdings"].map(
              (x) => DailyGainHolding.fromJson(x),
            ),
          ),

    familyList: json["family_list"] == null
        ? []
        : List<FamilyList>.from(
            json["family_list"].map((x) => FamilyList.fromJson(x)),
          ),

    portfolioCurve: json["portfolio_curve"] == null
        ? null
        : PortfolioCurve.fromJson(json["portfolio_curve"]),
  );

  Map<String, dynamic> toJson() => {
    "name": name,
    "ctype": ctype,
    "partner_id": partnerId,
    "family_id": familyId,
    "is_family_master": isFamilyMaster,
    "can_select_family": canSelectFamily,
    "is_readonly_admin": isReadonlyAdmin,
    "can_switch_clients": canSwitchClients,
    "master_client_id": masterClientId,
    "active_client_id": activeClientId,
    "is_client_impersonating": isClientImpersonating,
    "client_list": clientList == null
        ? []
        : List<dynamic>.from(clientList!.map((x) => x.toJson())),
    "oldest_voucher_date": oldestVoucherDate,
    "portfolio_value": portfolioValue,
    "xirr": xirr,
    "todays_gain_loss": todaysGainLoss,
    "todays_gain_loss_percentage": todaysGainLossPercentage,
    "total_gain_loss": totalGainLoss,
    "unrealised": unrealised,
    "realised": realised,
    "dividend": dividend,

    // Contribution
    "pay_in": payIn,
    "pay_out": payOut,
    "net_contribution": netContribution,

    "total_holding": totalHolding,
    "total_gainer": totalGainer,
    "total_loser": totalLoser,

    "top_holdings": topHoldings == null
        ? []
        : List<dynamic>.from(topHoldings!.map((x) => x.toJson())),

    "today_gain_holdings": todayGainHoldings == null
        ? null
        : List<dynamic>.from(todayGainHoldings!.map((x) => x.toJson())),

    "total_gain_holdings": totalGainHoldings == null
        ? null
        : List<dynamic>.from(totalGainHoldings!.map((x) => x.toJson())),

    "family_list": familyList == null
        ? []
        : List<dynamic>.from(familyList!.map((x) => x.toJson())),

    "portfolio_curve": portfolioCurve?.toJson(),
  };
}

class PortfolioCurve {
  double? baseNav;
  double? currentNav;
  String? inceptionDate;
  int? pointCount;

  List<String> dates;
  List<double> portfolioValues;
  List<double> equityValues;
  List<double> ledgerValues;
  List<double> navValues;

  PortfolioCurve({
    this.baseNav,
    this.currentNav,
    this.inceptionDate,
    this.pointCount,
    this.dates = const [],
    this.portfolioValues = const [],
    this.equityValues = const [],
    this.ledgerValues = const [],
    this.navValues = const [],
  });

  static List<double> _toDoubleList(dynamic value) {
    if (value is! List) {
      return <double>[];
    }

    return value
        .map((e) => double.tryParse(e?.toString() ?? "0") ?? 0.0)
        .toList();
  }

  static List<String> _toStringList(dynamic value) {
    if (value is! List) {
      return <String>[];
    }

    return value.map((e) => e?.toString() ?? "").toList();
  }

  factory PortfolioCurve.fromJson(Map<String, dynamic> json) => PortfolioCurve(
    baseNav: double.tryParse(json["base_nav"]?.toString() ?? "100") ?? 100.0,
    currentNav:
        double.tryParse(json["current_nav"]?.toString() ?? "100") ?? 100.0,
    inceptionDate: json["inception_date"]?.toString(),
    pointCount: int.tryParse(json["point_count"]?.toString() ?? "0") ?? 0,
    dates: _toStringList(json["dates"]),
    portfolioValues: _toDoubleList(json["portfolio_values"]),
    equityValues: _toDoubleList(json["equity_values"]),
    ledgerValues: _toDoubleList(json["ledger_values"]),
    navValues: _toDoubleList(json["nav_values"]),
  );

  Map<String, dynamic> toJson() => {
    "base_nav": baseNav,
    "current_nav": currentNav,
    "inception_date": inceptionDate,
    "point_count": pointCount,
    "dates": dates,
    "portfolio_values": portfolioValues,
    "equity_values": equityValues,
    "ledger_values": ledgerValues,
    "nav_values": navValues,
  };
}

class ClientList {
  int? id;
  String? name;
  String? ccode;
  bool isCurrent;

  ClientList({this.id, this.name, this.ccode, this.isCurrent = false});

  factory ClientList.fromJson(Map<String, dynamic> json) => ClientList(
    id: int.tryParse(json["id"]?.toString() ?? ""),
    name: json["name"]?.toString(),
    ccode: json["ccode"]?.toString(),
    isCurrent:
        json["is_current"] == true ||
        json["is_current"]?.toString() == "1" ||
        json["is_current"]?.toString().toLowerCase() == "true",
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "name": name,
    "ccode": ccode,
    "is_current": isCurrent,
  };
}

class FamilyList {
  int? id;
  String? name;

  FamilyList({this.id, this.name});

  factory FamilyList.fromJson(Map<String, dynamic> json) => FamilyList(
    id: int.tryParse(json["id"]?.toString() ?? ""),
    name: json["name"]?.toString(),
  );

  Map<String, dynamic> toJson() => {"id": id, "name": name};
}

class TopHolding {
  String? id;
  String? assetName;
  String? investedValue;
  String? currentValue;
  double? gainPercent;
  String? todays;
  double? todaysPercentage;

  TopHolding({
    this.id,
    this.assetName,
    this.investedValue,
    this.currentValue,
    this.gainPercent,
    this.todays,
    this.todaysPercentage,
  });

  factory TopHolding.fromJson(Map<String, dynamic> json) => TopHolding(
    id: json["id"]?.toString(),

    assetName: json["asset_name"]?.toString(),

    investedValue: json["invested_value"]?.toString(),

    currentValue: json["current_value"]?.toString(),

    gainPercent:
        double.tryParse(json["gain_percent"]?.toString() ?? "0") ?? 0.0,

    todays: json["todays"]?.toString(),

    todaysPercentage:
        double.tryParse(json["todays_percentage"]?.toString() ?? "0") ?? 0.0,
  );

  Map<String, dynamic> toJson() => {
    "id": id,
    "asset_name": assetName,
    "invested_value": investedValue,
    "current_value": currentValue,
    "gain_percent": gainPercent,
    "todays": todays,
    "todays_percentage": todaysPercentage,
  };
}

/// One currently held security in Today's Gain/Loss breakdown.
/// [dayChangePercent] is the price move of ONE share (independent of quantity).
/// [dayPnl] is that stock's total monetary contribution for the held quantity.
class DailyGainHolding {
  final String isin;
  final String nseSymbol;
  final String companyName;
  final double cmp;
  final double quantity;
  final double dayChangePercent;
  final double dayPnl;
  // All-time values are populated by total_gain_holdings. The daily response
  // continues to work unchanged because these fields are optional.
  final double investedAmount;
  final double currentAmount;
  final double realisedPnl;
  final double unrealisedPnl;
  final double totalPnl;
  final double? totalChangePercent;

  const DailyGainHolding({
    required this.isin,
    required this.nseSymbol,
    required this.companyName,
    required this.cmp,
    required this.quantity,
    required this.dayChangePercent,
    required this.dayPnl,
    this.investedAmount = 0,
    this.currentAmount = 0,
    this.realisedPnl = 0,
    this.unrealisedPnl = 0,
    this.totalPnl = 0,
    this.totalChangePercent,
  });

  static double _number(dynamic value) =>
      double.tryParse(value?.toString() ?? '') ?? 0.0;

  factory DailyGainHolding.fromJson(Map<String, dynamic> json) =>
      DailyGainHolding(
        isin: json['isin']?.toString() ?? '',
        nseSymbol: json['nse_symbol']?.toString() ?? '',
        companyName: json['company_name']?.toString() ?? '',
        cmp: _number(json['cmp']),
        quantity: _number(json['quantity']),
        dayChangePercent: _number(json['day_change_percent']),
        dayPnl: _number(json['day_pnl']),
        investedAmount: _number(json['invested_amount']),
        currentAmount: _number(json['current_amount']),
        realisedPnl: _number(json['realised_pnl']),
        unrealisedPnl: _number(json['unrealised_pnl']),
        totalPnl: _number(json['total_pnl']),
        totalChangePercent: json['total_change_percent'] == null
            ? null
            : _number(json['total_change_percent']),
      );

  Map<String, dynamic> toJson() => {
    'isin': isin,
    'nse_symbol': nseSymbol,
    'company_name': companyName,
    'cmp': cmp,
    'quantity': quantity,
    'day_change_percent': dayChangePercent,
    'day_pnl': dayPnl,
    'invested_amount': investedAmount,
    'current_amount': currentAmount,
    'realised_pnl': realisedPnl,
    'unrealised_pnl': unrealisedPnl,
    'total_pnl': totalPnl,
    'total_change_percent': totalChangePercent,
  };
}
