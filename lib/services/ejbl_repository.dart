import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/utils/device_context.dart';
import '../models/user_profile.dart';
import '../models/rice_variety.dart';
import '../models/stock_batch.dart';
import '../models/sale_model.dart';
import '../models/expense_model.dart';
import '../models/consignment_client.dart';
import '../models/login_audit_model.dart';
import '../models/void_audit_model.dart';
import '../models/bir_entry_model.dart';
import '../models/ejbl_models.dart' as api;
import 'ejbl_backend_service.dart';

class EjblRepository {
  final SupabaseClient? _supabase;
  late final EjblBackendService? _backend;

  SupabaseClient? get supabase => _supabase;
  EjblBackendService? get backend => _backend;
  bool get isSupabaseConfigured => _supabase != null;
  bool get isSupabaseConnected => _supabase?.auth.currentSession != null;

  EjblRepository({SupabaseClient? supabase}) : _supabase = supabase {
    _backend = supabase != null ? EjblBackendService(supabase) : null;
  }

  static UserProfile _emptyUserProfile() => UserProfile(
        id: '',
        fullName: '',
        role: UserRole.staff,
        email: '',
        phone: '',
        isActive: false,
      );

  final List<Map<String, dynamic>> _suppliers = [];
  Map<String, dynamic>? _latestReconciliation;
  double _liveCashBoxBalance = 0.0;
  double _liveGcashBalance = 0.0;
  double _liveTodaySales = 0.0;
  double _liveTodayExpenses = 0.0;
  double _liveTodayCashDelta = 0.0;
  double _liveTodayOnlineDelta = 0.0;

  // Active Current User State (populated only after Supabase Auth)
  UserProfile currentUser = _emptyUserProfile();

  final List<RiceVariety> _riceVarieties = [];
  final List<StockBatch> _stockBatches = [];
  final List<SaleModel> _sales = [];
  final List<ExpenseModel> _expenses = [];
  final List<ConsignmentClient> _consignmentClients = [];
  final List<VoidAuditModel> _voidAuditLogs = [];
  final List<LoginAuditModel> _loginAuditLogs = [];
  final List<BirEntryModel> _birEntries = [];
  final List<CapitalEntryModel> _capitalEntries = [];

  // GETTERS
  List<RiceVariety> getRiceVarieties() => List.unmodifiable(_riceVarieties);
  List<StockBatch> getAllActiveStockBatches() =>
      _stockBatches.where((b) => !b.isDepleted).toList();
  List<StockBatch> getStockBatches(String riceVarietyId) => _stockBatches
      .where((b) => b.riceVarietyId == riceVarietyId && !b.isDepleted)
      .toList();
  List<SaleModel> getSales() => List.unmodifiable(_sales);
  List<ExpenseModel> getExpenses() => List.unmodifiable(_expenses);
  List<ConsignmentClient> getConsignmentClients() =>
      List.unmodifiable(_consignmentClients);
  List<VoidAuditModel> getVoidAuditLogs() => List.unmodifiable(_voidAuditLogs);
  List<LoginAuditModel> getLoginAuditLogs() =>
      List.unmodifiable(_loginAuditLogs);
  List<BirEntryModel> getBirEntries(String bookType) =>
      _birEntries.where((e) => e.bookType == bookType).toList();
  List<BirEntryModel> getAllBirEntries() => List.unmodifiable(_birEntries);
  List<CapitalEntryModel> getCapitalEntries() =>
      List.unmodifiable(_capitalEntries);

  // Financial Summary (live synced totals only)
  double get cashBoxBalance => _liveCashBoxBalance;
  double get gcashBalance => _liveGcashBalance;
  double get todaySalesTotal => _liveTodaySales;
  double get todayExpensesTotal => _liveTodayExpenses;
  double get todayCashDelta => _liveTodayCashDelta;
  double get todayOnlineDelta => _liveTodayOnlineDelta;

  List<Map<String, dynamic>> get suppliers => List.unmodifiable(_suppliers);
  Map<String, dynamic>? get latestReconciliation => _latestReconciliation == null
      ? null
      : Map<String, dynamic>.unmodifiable(_latestReconciliation!);

  UserRole _mapApiRole(api.UserRole role) {
    switch (role) {
      case api.UserRole.staff:
        return UserRole.staff;
      case api.UserRole.manager:
        return UserRole.manager;
      case api.UserRole.admin:
        return UserRole.admin;
    }
  }

  String _mapFulfillmentToDb(String fulfillmentType) {
    if (fulfillmentType == 'walk_in' || fulfillmentType == 'pickup') {
      return 'pickup';
    }
    return 'delivery';
  }

  String _mapPaymentMethodToDb(String method) {
    switch (method.toLowerCase()) {
      case 'cash':
        return 'cash';
      case 'gcash':
        return 'gcash';
      case 'bank':
      case 'others':
      case 'bank_transfer':
        return 'bank_transfer';
      default:
        return 'cash';
    }
  }

  String _mapExpenseCategoryToDb(String category) {
    switch (category.toUpperCase()) {
      case 'FUEL':
        return 'OPEX_FUEL';
      case 'SUPPLIES':
        return 'OFFICE_SUPPLIES';
      case 'UTILITIES':
      case 'MISC':
      case 'OPEX':
        return 'OTHER';
      case 'DRAW':
        return 'PERSONAL_WITHDRAWAL';
      default:
        return category.toUpperCase();
    }
  }

  void _requireLiveSession() {
    if (!isSupabaseConnected) {
      throw Exception('Your session has expired. Please sign in again.');
    }
  }

  Future<UserProfile> signIn(String email, String password) async {
    if (!isSupabaseConfigured) {
      throw Exception(
          'Backend connection is not configured. Please contact the store administrator.');
    }

    final backend = _backend!;
    await backend.signIn(email: email, password: password);
    final apiProfile = await backend.getMyProfile();
    if (apiProfile == null || !apiProfile.isActive) {
      await backend.signOut();
      throw Exception(
          'Your account is missing an active profile in public.profiles.');
    }

    currentUser = UserProfile(
      id: apiProfile.id,
      fullName: apiProfile.fullName,
      role: _mapApiRole(apiProfile.role),
      email: backend.currentUser?.email ?? email.trim(),
      isActive: apiProfile.isActive,
    );

    await _tryLogUserActivity('login');
    await syncFromSupabase();
    return currentUser;
  }

  Future<void> _tryLogUserActivity(String eventType) async {
    if (!isSupabaseConfigured || !isSupabaseConnected) return;
    try {
      final ctx = DeviceContext.capture();
      await _backend!.logUserActivity(
        eventType: eventType,
        platform: ctx.platform,
        deviceInfo: ctx.deviceInfo,
        locationLabel: ctx.locationLabel,
      );
    } catch (_) {
      // Non-fatal if Migration 005 has not been applied yet.
    }
  }

  Future<UserProfile?> restoreSession() async {
    if (!isSupabaseConfigured) return null;
    final backend = _backend!;
    final authUser = backend.currentUser;
    if (authUser == null) return null;

    final apiProfile = await backend.getMyProfile();
    if (apiProfile == null || !apiProfile.isActive) {
      await backend.signOut();
      return null;
    }

    currentUser = UserProfile(
      id: apiProfile.id,
      fullName: apiProfile.fullName,
      role: _mapApiRole(apiProfile.role),
      email: authUser.email ?? '',
      isActive: apiProfile.isActive,
    );
    await syncFromSupabase();
    return currentUser;
  }

  Future<void> signOut() async {
    if (isSupabaseConfigured) {
      await _tryLogUserActivity('logout');
      await _backend!.signOut();
    }
    _riceVarieties.clear();
    _stockBatches.clear();
    _suppliers.clear();
    _sales.clear();
    _expenses.clear();
    _consignmentClients.clear();
    _voidAuditLogs.clear();
    _loginAuditLogs.clear();
    _birEntries.clear();
    _capitalEntries.clear();
    _latestReconciliation = null;
    _liveCashBoxBalance = 0.0;
    _liveGcashBalance = 0.0;
    _liveTodaySales = 0.0;
    _liveTodayExpenses = 0.0;
    _liveTodayCashDelta = 0.0;
    _liveTodayOnlineDelta = 0.0;
    currentUser = _emptyUserProfile();
  }

  Future<void> changePassword(String newPassword) async {
    final trimmed = newPassword.trim();
    if (trimmed.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }
    _requireLiveSession();
    await _supabase!.auth.updateUser(UserAttributes(password: trimmed));
  }

  Future<void> sendPasswordResetEmail(String email) async {
    if (!isSupabaseConfigured) {
      throw Exception(
          'Backend connection is not configured. Please contact the store administrator.');
    }
    await _supabase!.auth.resetPasswordForEmail(email.trim().toLowerCase());
  }

  Future<void> syncFromSupabase() async {
    if (!isSupabaseConnected) return;
    final client = _supabase!;
    final backend = _backend!;

    // 1. Inventory summary (v_inventory_summary)
    final summary = await backend.getInventorySummary();
    final varietyById = <String, api.InventorySummaryItem>{};
    _riceVarieties
      ..clear()
      ..addAll(summary.map((item) {
        varietyById[item.riceVarietyId] = item;
        return RiceVariety(
          id: item.riceVarietyId,
          code: item.code,
          name: item.name,
          wholesaleSackPrice: item.wholesaleSackPrice,
          retailSackPrice: item.retailSackPrice,
          wholesaleKgPrice: item.wholesaleKgPrice,
          retailKgPrice: item.retailKgPrice,
          orderingPointKg: item.orderingPointKg,
          sackWeightKg: item.sackWeightKg,
          currentStockKg: item.totalRemainingKg,
          isActive: true,
        );
      }));

    // 2. Active FIFO stock batches
    final batchRows = await client
        .from('stock_batches')
        .select()
        .gt('remaining_kg', 0)
        .order('received_date', ascending: true)
        .order('created_at', ascending: true);
    _stockBatches
      ..clear()
      ..addAll((batchRows as List).map((raw) {
        final row = raw as Map<String, dynamic>;
        final recDate = DateTime.parse(row['received_date'] as String);
        final invoiceNo = row['supplier_invoice_no'] as String?;
        final remKg = (row['remaining_kg'] as num).toDouble();
        return StockBatch(
          id: row['id'] as String,
          riceVarietyId: row['rice_variety_id'] as String,
          supplierId: row['supplier_id'] as String?,
          batchNo: (invoiceNo != null && invoiceNo.trim().isNotEmpty)
              ? invoiceNo
              : 'BATCH-${DateFormat('yyyyMMdd').format(recDate)}',
          receivedDate: recDate,
          initialKg: (row['initial_kg'] as num).toDouble(),
          remainingKg: remKg,
          unitCostPerKg: (row['unit_cost_per_kg'] as num).toDouble(),
          expenseId: row['expense_id'] as String?,
          status: remKg <= 0 ? 'depleted' : 'active',
        );
      }));

    // 3. Suppliers
    final supplierRows = await backend.getSuppliers();
    _suppliers
      ..clear()
      ..addAll(supplierRows);

    // 4. Consignment clients master list
    final clientRows = await backend.getConsignmentClients();
    final clientNameById = <String, String>{};
    for (final c in clientRows) {
      clientNameById[c['id'] as String] = c['business_name'] as String;
    }

    // 5. Sales + nested sale_items + sale_payments (RLS-scoped)
    final saleRows = await client
        .from('sales')
        .select('*, sale_items(*), sale_payments(*)')
        .order('sale_date', ascending: false)
        .order('created_at', ascending: false)
        .limit(100);

    final openBalanceByClient = <String, double>{};
    _sales.clear();
    for (final raw in (saleRows as List)) {
      final row = raw as Map<String, dynamic>;
      final saleId = row['id'] as String;
      final rawItems = (row['sale_items'] as List?) ?? const [];
      final rawPayments = (row['sale_payments'] as List?) ?? const [];

      double totalCogs = 0.0;
      final items = rawItems.map((itRaw) {
        final it = itRaw as Map<String, dynamic>;
        final varietyId = it['rice_variety_id'] as String;
        final variety = varietyById[varietyId];
        final itemCogs = (it['total_fifo_cogs'] as num?)?.toDouble() ?? 0.0;
        totalCogs += itemCogs;
        return SaleItemModel(
          id: it['id'] as String,
          saleId: saleId,
          riceVarietyId: varietyId,
          riceVarietyCode: variety?.code ?? '',
          riceVarietyName: variety?.name ?? '',
          unit: (it['unit'] as String).toLowerCase(),
          qtyInput: (it['qty_input'] as num).toDouble(),
          unitQtyKg: variety?.sackWeightKg ?? 25.0,
          totalKg: (it['qty_kg'] as num).toDouble(),
          appliedPricePerKg: (it['applied_price_per_kg'] as num).toDouble(),
          isPriceOverridden: it['price_overridden'] as bool? ?? false,
          lineTotal: (it['line_total'] as num).toDouble(),
          itemCogs: itemCogs,
        );
      }).toList();

      String payMethod = 'cash';
      if (rawPayments.isNotEmpty) {
        final firstPay = rawPayments.first as Map<String, dynamic>;
        final m = firstPay['method'] as String? ?? 'cash';
        payMethod = m == 'bank_transfer' ? 'others' : m;
      }

      final clientId = row['consignment_client_id'] as String?;
      final isConsignment = row['is_consignment'] as bool? ?? false;
      final status = row['status'] as String? ?? 'active';
      final totalAmount = (row['total_amount'] as num).toDouble();
      final amountPaid = (row['amount_paid'] as num?)?.toDouble() ?? 0.0;

      if (isConsignment && status == 'active' && clientId != null) {
        final remaining = (totalAmount - amountPaid).clamp(0.0, double.infinity);
        openBalanceByClient[clientId] =
            (openBalanceByClient[clientId] ?? 0.0) + remaining;
      }

      final fulfillmentRaw = row['fulfillment_type'] as String? ?? 'pickup';
      _sales.add(SaleModel(
        id: saleId,
        invoiceType: row['invoice_type'] as String,
        invoiceNo: row['invoice_no'] as String,
        saleDate: DateTime.parse(row['sale_date'] as String),
        fulfillmentType: fulfillmentRaw == 'pickup' ? 'walk_in' : fulfillmentRaw,
        deliveryFee: (row['delivery_fee'] as num?)?.toDouble() ?? 0.0,
        subtotal: (row['rice_subtotal'] as num).toDouble(),
        totalAmount: totalAmount,
        totalCogs: totalCogs,
        isConsignment: isConsignment,
        consignmentClientId: clientId,
        consignmentClientName:
            clientId != null ? clientNameById[clientId] : null,
        paymentMethod: payMethod,
        paymentStatus: row['payment_status'] as String? ?? 'paid',
        amountPaid: amountPaid,
        status: status,
        createdBy: row['created_by'] as String?,
        items: items,
      ));
    }

    _consignmentClients
      ..clear()
      ..addAll(clientRows.map((c) {
        final id = c['id'] as String;
        return ConsignmentClient(
          id: id,
          businessName: c['business_name'] as String,
          contactPerson: c['notes'] as String? ?? '',
          contactInfo: c['contact_info'] as String? ?? '',
          paymentTerms: c['payment_schedule'] as String? ?? 'Every Sunday',
          totalBalance: openBalanceByClient[id] ?? 0.0,
          isActive: true,
        );
      }));

    // 6. Expenses (RLS-scoped)
    final expenseRows = await client
        .from('expenses')
        .select()
        .order('expense_date', ascending: false)
        .order('created_at', ascending: false)
        .limit(100);
    _expenses
      ..clear()
      ..addAll((expenseRows as List).map((raw) {
        final e = raw as Map<String, dynamic>;
        final pm = e['payment_method'] as String? ?? 'cash';
        return ExpenseModel(
          id: e['id'] as String,
          expenseDate: DateTime.parse(e['expense_date'] as String),
          invoiceNo: (e['invoice_no'] as String?) ?? '-',
          category: e['category'] as String,
          description: e['description'] as String,
          paymentMethod: pm == 'bank_transfer' ? 'bank' : pm,
          amount: (e['amount'] as num).toDouble(),
          status: e['status'] as String? ?? 'active',
          createdBy: e['created_by'] as String?,
        );
      }));

    // 7. Cashbook / today totals
    final todayStr = DateFormat('yyyy-MM-dd').format(DateTime.now());
    _liveTodaySales = _sales
        .where((s) =>
            !s.isVoided &&
            DateFormat('yyyy-MM-dd').format(s.saleDate) == todayStr)
        .fold(0.0, (sum, s) => sum + s.totalAmount);
    _liveTodayExpenses = _expenses
        .where((e) =>
            !e.isVoided &&
            DateFormat('yyyy-MM-dd').format(e.expenseDate) == todayStr)
        .fold(0.0, (sum, e) => sum + e.amount);

    if (currentUser.canAccessBusinessRecords) {
      final cashbookRows = await backend.getCashbookEntries(limit: 200);
      double cashIn = 0.0;
      double onlineIn = 0.0;
      double todayCashIn = 0.0;
      double todayOnlineIn = 0.0;
      for (final row in cashbookRows) {
        final c = (row['cash_amount'] as num?)?.toDouble() ?? 0.0;
        final o = (row['online_amount'] as num?)?.toDouble() ?? 0.0;
        cashIn += c;
        onlineIn += o;
        final entryDate = (row['entry_date'] as String?) ?? '';
        if (entryDate.startsWith(todayStr)) {
          todayCashIn += c;
          todayOnlineIn += o;
        }
      }
      double cashOut = 0.0;
      double onlineOut = 0.0;
      double todayCashOut = 0.0;
      double todayOnlineOut = 0.0;
      for (final e in _expenses.where((e) => !e.isVoided)) {
        final isToday = DateFormat('yyyy-MM-dd').format(e.expenseDate) == todayStr;
        if (e.paymentMethod == 'cash') {
          cashOut += e.amount;
          if (isToday) todayCashOut += e.amount;
        } else {
          onlineOut += e.amount;
          if (isToday) todayOnlineOut += e.amount;
        }
      }
      _liveCashBoxBalance = cashIn - cashOut;
      _liveGcashBalance = onlineIn - onlineOut;
      _liveTodayCashDelta = todayCashIn - todayCashOut;
      _liveTodayOnlineDelta = todayOnlineIn - todayOnlineOut;

      _latestReconciliation = await client
          .from('daily_cash_reconciliations')
          .select()
          .order('recon_date', ascending: false)
          .limit(1)
          .maybeSingle();
    } else {
      _liveCashBoxBalance = 0.0;
      _liveGcashBalance = 0.0;
      _liveTodayCashDelta = 0.0;
      _liveTodayOnlineDelta = 0.0;
      _latestReconciliation = null;
    }

    // 8. Void audit logs (Manager own, Admin all)
    _voidAuditLogs.clear();
    if (currentUser.canVoidTransactions) {
      final voidRows = await backend.getVoidAuditLogs(limit: 100);
      _voidAuditLogs.addAll(voidRows.map((v) {
        return VoidAuditModel(
          id: v['id'] as String,
          recordType: v['record_type'] as String,
          recordId: v['record_id'] as String,
          originalSnapshot: v['original_snapshot'] ?? {},
          reason: v['reason'] as String,
          voidedById: v['voided_by'] as String?,
          voidedByName: v['voided_by'] == currentUser.id
              ? currentUser.fullName
              : 'Manager / Admin',
          voidedAt: DateTime.parse(v['voided_at'] as String),
        );
      }));
    }

    // 8b. Login activity audit logs (Admin only)
    _loginAuditLogs.clear();
    if (currentUser.isAdmin) {
      try {
        final loginRows = await backend.getLoginAuditLogs(limit: 100);
        _loginAuditLogs.addAll(loginRows.map(LoginAuditModel.fromJson));
      } catch (_) {
        // Non-fatal if Migration 005 has not been applied yet.
      }
    }

    // 9. BIR Books & Capital Entries (Admin only)
    _birEntries.clear();
    _capitalEntries.clear();
    if (currentUser.canAccessBIRBooks) {
      final birRows = await backend.getBirEntries(limit: 300);
      _birEntries.addAll(birRows.map((b) {
        return BirEntryModel(
          id: b['id'] as String,
          bookType: b['book_type'] as String,
          entryDate: DateTime.parse(b['entry_date'] as String),
          accountTitle: b['account_title'] as String,
          debit: (b['debit'] as num?)?.toDouble() ?? 0.0,
          credit: (b['credit'] as num?)?.toDouble() ?? 0.0,
          sourceRef: (b['reference_no'] as String?) ??
              (b['particulars'] as String? ?? '-'),
          isManualEntry: b['is_manual'] as bool? ?? false,
        );
      }));

      final capRows = await client
          .from('capital_entries')
          .select()
          .eq('status', 'active')
          .order('entry_date', ascending: false);
      _capitalEntries.addAll((capRows as List).map((raw) {
        final c = raw as Map<String, dynamic>;
        final typeRaw = c['entry_type'] as String;
        return CapitalEntryModel(
          id: c['id'] as String,
          entryDate: DateTime.parse(c['entry_date'] as String),
          entryType: typeRaw == 'owner_withdrawal'
              ? 'withdrawal'
              : 'contribution',
          amount: (c['amount'] as num).toDouble(),
          description: c['description'] as String,
        );
      }));
    }
  }

  // FIFO Stock Deduction Engine
  Future<SaleModel?> createSale({
    required String invoiceType,
    required String fulfillmentType,
    required double deliveryFee,
    required List<Map<String, dynamic>> items,
    required String paymentMethod,
    required bool isConsignment,
    String? consignmentClientId,
    String? refNo,
  }) async {
    _requireLiveSession();

    final dbFulfillment = _mapFulfillmentToDb(fulfillmentType);
    final dbMethod = _mapPaymentMethodToDb(paymentMethod);
    final rpcItems = <api.SaleItemInput>[];
    double expectedTotal = deliveryFee;

    for (final item in items) {
      final riceId = item['rice_variety_id'] as String;
      final unitLower = (item['unit'] as String).toLowerCase();
      final dbUnit = unitLower == 'sack' ? 'SACK' : 'KG';
      final qtyInput = (item['qty_input'] as num).toDouble();
      final appliedPrice = (item['applied_price'] as num).toDouble();
      final isOverridden = item['is_price_overridden'] as bool? ?? false;

      final rice = _riceVarieties.firstWhere((r) => r.id == riceId);
      final qtyKg = dbUnit == 'SACK' ? qtyInput * rice.sackWeightKg : qtyInput;

      double? appliedPerKg;
      double effectivePerKg;
      if (isOverridden) {
        effectivePerKg =
            dbUnit == 'SACK' ? appliedPrice / rice.sackWeightKg : appliedPrice;
        appliedPerKg = effectivePerKg;
      } else {
        if (dbUnit == 'SACK') {
          final useWholesale = qtyInput >= 3 || dbFulfillment == 'pickup';
          final sackPrice =
              useWholesale ? rice.wholesaleSackPrice : rice.retailSackPrice;
          effectivePerKg = sackPrice / rice.sackWeightKg;
        } else {
          effectivePerKg = rice.retailKgPrice;
        }
        appliedPerKg = null; // Let server compute exact guide price
      }

      expectedTotal +=
          double.parse((qtyKg * effectivePerKg).toStringAsFixed(2));
      rpcItems.add(api.SaleItemInput(
        riceVarietyId: riceId,
        qtyInput: qtyInput,
        unit: dbUnit,
        appliedPricePerKg: appliedPerKg,
      ));
    }

    final payments = isConsignment
        ? const <api.PaymentInput>[]
        : [
            api.PaymentInput(
              method: dbMethod,
              amount: double.parse(expectedTotal.toStringAsFixed(2)),
              referenceNo: refNo,
            ),
          ];

    final saleId = await _backend!.createSale(
      saleDate: DateTime.now(),
      invoiceType: invoiceType,
      fulfillmentType: dbFulfillment,
      deliveryFee: deliveryFee,
      isConsignment: isConsignment,
      consignmentClientId: isConsignment ? consignmentClientId : null,
      items: rpcItems,
      payments: payments,
    );

    await syncFromSupabase();
    return _sales.where((s) => s.id == saleId).firstOrNull;
  }

  // Create Expense
  Future<ExpenseModel?> createExpense({
    required String category,
    required String description,
    required String paymentMethod,
    required double amount,
    String? invoiceNo,
    String? refNo,
  }) async {
    _requireLiveSession();
    final expId = await _backend!.recordExpense(
      expenseDate: DateTime.now(),
      invoiceNo: invoiceNo,
      category: _mapExpenseCategoryToDb(category),
      description: description,
      paymentMethod: _mapPaymentMethodToDb(paymentMethod),
      amount: amount,
      referenceNo: refNo,
    );
    await syncFromSupabase();
    return _expenses.where((e) => e.id == expId).firstOrNull;
  }

  // Receive Stock Batch (FIFO intake + Auto COGS)
  Future<void> receiveStock({
    required String riceVarietyId,
    required double initialKg,
    required double unitCostPerKg,
    required String supplierName,
    required String paymentMethod,
    String? supplierInvoiceNo,
  }) async {
    _requireLiveSession();
    String? supplierId;
    final match = _suppliers.where(
      (s) =>
          (s['name'] as String).toLowerCase() ==
          supplierName.trim().toLowerCase(),
    );
    if (match.isNotEmpty) {
      supplierId = match.first['id'] as String;
    }

    await _backend!.receiveStock(
      riceVarietyId: riceVarietyId,
      supplierId: supplierId,
      receivedDate: DateTime.now(),
      qtyKg: initialKg,
      unitCostPerKg: unitCostPerKg,
      paymentMethod: _mapPaymentMethodToDb(paymentMethod),
      supplierInvoiceNo: supplierInvoiceNo,
      notes: supplierId == null && supplierName.trim().isNotEmpty
          ? 'Supplier: ${supplierName.trim()}'
          : null,
    );
    await syncFromSupabase();
  }

  // Void Sale (Immutable Audit trail & inventory rollback)
  Future<bool> voidSale({
    required String saleId,
    required String reason,
  }) async {
    _requireLiveSession();
    if (!currentUser.canVoidTransactions) {
      throw Exception(
          'Unauthorized: Only Manager or Admin can void transactions.');
    }

    await _backend!.voidSale(saleId: saleId, reason: reason);
    await syncFromSupabase();
    return true;
  }

  Future<bool> voidExpense({
    required String expenseId,
    required String reason,
  }) async {
    _requireLiveSession();
    if (!currentUser.canVoidTransactions) {
      throw Exception(
          'Unauthorized: Only Manager or Admin can void transactions.');
    }
    await _backend!.voidExpense(expenseId: expenseId, reason: reason);
    await syncFromSupabase();
    return true;
  }

  // Add Rice Variety (Manager / Admin)
  Future<RiceVariety> addRiceVariety({
    required String code,
    required String name,
    required double sackWeightKg,
    required double retailKgPrice,
    required double retailSackPrice,
    required double wholesaleSackPrice,
    required double orderingPointKg,
  }) async {
    _requireLiveSession();
    if (!currentUser.canReceiveStock) {
      throw Exception('Unauthorized to add rice varieties.');
    }

    final trimmedCode = code.trim().toUpperCase();
    final trimmedName = name.trim();
    final wholesaleKgPrice = sackWeightKg > 0
        ? double.parse((wholesaleSackPrice / sackWeightKg).toStringAsFixed(2))
        : 0.0;

    final inserted = await _supabase!
        .from('rice_varieties')
        .insert({
          'code': trimmedCode,
          'name': trimmedName,
          'sack_weight_kg': sackWeightKg,
          'retail_kg_price': retailKgPrice,
          'retail_sack_price': retailSackPrice,
          'wholesale_sack_price': wholesaleSackPrice,
          'wholesale_kg_price': wholesaleKgPrice,
          'ordering_point_kg': orderingPointKg,
          'is_active': true,
        })
        .select()
        .single();
    await syncFromSupabase();
    return RiceVariety.fromJson(inserted);
  }

  // Update Rice Prices (Manager / Admin)
  Future<void> updateRicePrices({
    required String riceVarietyId,
    required double retailKgPrice,
    required double wholesaleSackPrice,
    required double orderingPointKg,
  }) async {
    _requireLiveSession();
    if (!currentUser.canOverridePrice) {
      throw Exception('Unauthorized to edit rice prices.');
    }

    final existing = _riceVarieties.firstWhere((r) => r.id == riceVarietyId);
    final sackWt = existing.sackWeightKg > 0 ? existing.sackWeightKg : 25.0;
    await _supabase!.from('rice_varieties').update({
      'retail_kg_price': retailKgPrice,
      'wholesale_sack_price': wholesaleSackPrice,
      'wholesale_kg_price':
          double.parse((wholesaleSackPrice / sackWt).toStringAsFixed(2)),
      'ordering_point_kg': orderingPointKg,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', riceVarietyId);
    await syncFromSupabase();
  }

  // Add Consignment Client (for clients not yet in the list)
  Future<ConsignmentClient> addConsignmentClient({
    required String businessName,
    String contactPerson = '',
    String phone = '',
  }) async {
    _requireLiveSession();
    final trimmedName = businessName.trim();
    if (trimmedName.isEmpty) {
      throw Exception('Client / business name is required.');
    }

    final inserted = await _supabase!
        .from('consignment_clients')
        .insert({
          'business_name': trimmedName,
          'contact_info': phone.trim().isEmpty ? null : phone.trim(),
          'payment_schedule': 'Every Sunday',
          'notes': contactPerson.trim().isEmpty ? null : contactPerson.trim(),
          'is_active': true,
        })
        .select()
        .single();
    await syncFromSupabase();
    return ConsignmentClient.fromJson(inserted);
  }

  // Consignment Payment Collection
  Future<void> collectConsignmentPayment({
    required String clientId,
    required double amount,
    required String paymentMethod,
    required String refNo,
  }) async {
    _requireLiveSession();
    final openSales = _sales
        .where((s) =>
            !s.isVoided &&
            s.isConsignment &&
            s.consignmentClientId == clientId &&
            s.remainingBalance > 0)
        .toList()
      ..sort((a, b) => a.saleDate.compareTo(b.saleDate));

    if (openSales.isEmpty) {
      throw Exception('No open consignment sales found for this client.');
    }

    double remainingToApply = amount;
    final dbMethod = _mapPaymentMethodToDb(paymentMethod);
    for (final sale in openSales) {
      if (remainingToApply <= 0) break;
      final chunk = remainingToApply > sale.remainingBalance
          ? sale.remainingBalance
          : remainingToApply;
      await _backend!.recordConsignmentPayment(
        saleId: sale.id,
        paymentDate: DateTime.now(),
        method: dbMethod,
        amount: double.parse(chunk.toStringAsFixed(2)),
        referenceNo: refNo,
      );
      remainingToApply -= chunk;
    }

    await syncFromSupabase();
  }

  // Capital Entry
  Future<void> addCapitalEntry({
    required String entryType,
    required double amount,
    required String description,
  }) async {
    _requireLiveSession();
    if (!currentUser.canAccessCapital) {
      throw Exception('Unauthorized to access Capital.');
    }

    if (entryType == 'withdrawal') {
      await _backend!.recordExpense(
        expenseDate: DateTime.now(),
        category: 'PERSONAL_WITHDRAWAL',
        description: description,
        paymentMethod: 'cash',
        amount: amount,
      );
    } else {
      final dbType = entryType == 'opening_capital'
          ? 'opening_capital'
          : 'owner_contribution';
      await _backend!.recordCapitalEntry(
        entryDate: DateTime.now(),
        entryType: dbType,
        amount: amount,
        description: description,
        paymentMethod: 'cash',
      );
    }
    await syncFromSupabase();
  }

  // Daily Cash Reconciliation (daily_cash_reconciliations)
  Future<void> saveDailyReconciliation({
    required double expectedCash,
    required double countedCashBox,
    double? expectedOnline,
    double? countedOnline,
    String? notes,
  }) async {
    _requireLiveSession();
    if (!currentUser.isAdmin) {
      throw Exception('Unauthorized to record daily cash reconciliation.');
    }
    final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
    final onlineExp = expectedOnline ?? _liveGcashBalance;
    final onlineCnt = countedOnline ?? onlineExp;
    await _supabase!.from('daily_cash_reconciliations').upsert(
      {
        'recon_date': today,
        'expected_cash': expectedCash,
        'counted_cash_box': countedCashBox,
        'expected_online': onlineExp,
        'counted_online': onlineCnt,
        'notes': notes,
        'recorded_by': currentUser.id,
        'updated_at': DateTime.now().toUtc().toIso8601String(),
      },
      onConflict: 'recon_date',
    );
    await syncFromSupabase();
  }
}
