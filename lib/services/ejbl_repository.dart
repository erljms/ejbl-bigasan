import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/user_profile.dart';
import '../models/rice_variety.dart';
import '../models/stock_batch.dart';
import '../models/sale_model.dart';
import '../models/expense_model.dart';
import '../models/consignment_client.dart';
import '../models/void_audit_model.dart';
import '../models/bir_entry_model.dart';
import '../models/ejbl_models.dart' as api;
import 'ejbl_backend_service.dart';

class EjblRepository {
  final SupabaseClient? _supabase;
  late final EjblBackendService? _backend;

  SupabaseClient? get supabase => _supabase;
  EjblBackendService? get backend => _backend;
  bool get isSupabaseConnected => _supabase != null;

  EjblRepository({SupabaseClient? supabase}) : _supabase = supabase {
    _backend = supabase != null ? EjblBackendService(supabase) : null;
  }

  final List<Map<String, dynamic>> _suppliers = [];
  Map<String, dynamic>? _latestReconciliation;
  double _liveCashBoxBalance = 0.0;
  double _liveGcashBalance = 0.0;
  double _liveTodaySales = 0.0;
  double _liveTodayExpenses = 0.0;

  // Active Current User State
  UserProfile currentUser = UserProfile(
    id: 'usr-admin-01',
    fullName: 'Business Owner',
    role: UserRole.admin,
    email: 'admin@ejbl.ph',
    phone: '+63 917 555 0186',
    storeAddress:
        'Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal',
  );

  // In-Memory Seed Data matching Screenshots
  final List<RiceVariety> _riceVarieties = [
    RiceVariety(
      id: 'rice-cp',
      code: 'CP',
      name: 'Sinandomeng',
      wholesaleSackPrice: 1250.00,
      retailSackPrice: 1300.00,
      retailKgPrice: 54.00,
      orderingPointKg: 40.00,
      currentStockKg: 142.00,
    ),
    RiceVariety(
      id: 'rice-mc',
      code: 'MC',
      name: 'Maharlika',
      wholesaleSackPrice: 1200.00,
      retailSackPrice: 1250.00,
      retailKgPrice: 52.00,
      orderingPointKg: 50.00,
      currentStockKg: 86.00,
    ),
    RiceVariety(
      id: 'rice-ph',
      code: 'PH',
      name: 'Premium Hasmin',
      wholesaleSackPrice: 1475.00,
      retailSackPrice: 1550.00,
      retailKgPrice: 63.00,
      orderingPointKg: 50.00, // Triggering low-stock alert!
      currentStockKg: 38.00,
    ),
    RiceVariety(
      id: 'rice-dn',
      code: 'DN',
      name: 'Dinorado Special',
      wholesaleSackPrice: 1350.00,
      retailSackPrice: 1420.00,
      retailKgPrice: 58.00,
      orderingPointKg: 30.00,
      currentStockKg: 110.00,
    ),
    RiceVariety(
      id: 'rice-sc',
      code: 'SC',
      name: 'Super C4',
      wholesaleSackPrice: 1150.00,
      retailSackPrice: 1220.00,
      retailKgPrice: 50.00,
      orderingPointKg: 40.00,
      currentStockKg: 95.00,
    ),
  ];

  final List<StockBatch> _stockBatches = [
    StockBatch(
      id: 'batch-cp-01',
      riceVarietyId: 'rice-cp',
      batchNo: 'BATCH-20261101-01',
      receivedDate: DateTime(2026, 11, 1),
      initialKg: 100.00,
      remainingKg: 42.00,
      unitCostPerKg: 42.00,
      status: 'active',
    ),
    StockBatch(
      id: 'batch-cp-02',
      riceVarietyId: 'rice-cp',
      batchNo: 'BATCH-20261115-02',
      receivedDate: DateTime(2026, 11, 15),
      initialKg: 100.00,
      remainingKg: 100.00,
      unitCostPerKg: 43.50,
      status: 'active',
    ),
    StockBatch(
      id: 'batch-mc-01',
      riceVarietyId: 'rice-mc',
      batchNo: 'BATCH-20261110-01',
      receivedDate: DateTime(2026, 11, 10),
      initialKg: 100.00,
      remainingKg: 86.00,
      unitCostPerKg: 40.00,
      status: 'active',
    ),
    StockBatch(
      id: 'batch-ph-01',
      riceVarietyId: 'rice-ph',
      batchNo: 'BATCH-20261108-01',
      receivedDate: DateTime(2026, 11, 8),
      initialKg: 75.00,
      remainingKg: 38.00,
      unitCostPerKg: 49.00,
      status: 'active',
    ),
  ];

  final List<SaleModel> _sales = [
    SaleModel(
      id: 'sale-001',
      invoiceType: 'SI',
      invoiceNo: 'SI 1042',
      saleDate: DateTime(2026, 11, 22, 10, 42),
      fulfillmentType: 'walk_in',
      subtotal: 1250.00,
      totalAmount: 1250.00,
      totalCogs: 1050.00,
      paymentMethod: 'cash',
      paymentStatus: 'paid',
      status: 'active',
      items: [
        SaleItemModel(
          id: 'item-001',
          saleId: 'sale-001',
          riceVarietyId: 'rice-cp',
          riceVarietyCode: 'CP',
          riceVarietyName: 'Sinandomeng',
          unit: 'sack',
          qtyInput: 1,
          totalKg: 25.0,
          appliedPricePerKg: 1250.00,
          lineTotal: 1250.00,
          itemCogs: 1050.00,
        ),
      ],
    ),
    SaleModel(
      id: 'sale-002',
      invoiceType: 'NSI',
      invoiceNo: 'NSI-0217',
      saleDate: DateTime(2026, 11, 22, 10, 18),
      fulfillmentType: 'walk_in',
      subtotal: 260.00,
      totalAmount: 260.00,
      totalCogs: 200.00,
      paymentMethod: 'gcash',
      paymentStatus: 'paid',
      status: 'active',
      items: [
        SaleItemModel(
          id: 'item-002',
          saleId: 'sale-002',
          riceVarietyId: 'rice-mc',
          riceVarietyCode: 'MC',
          riceVarietyName: 'Maharlika',
          unit: 'kg',
          qtyInput: 5,
          totalKg: 5.0,
          appliedPricePerKg: 52.00,
          lineTotal: 260.00,
          itemCogs: 200.00,
        ),
      ],
    ),
    SaleModel(
      id: 'sale-003',
      invoiceType: 'SI',
      invoiceNo: 'SI 1041',
      saleDate: DateTime(2026, 11, 22, 9, 51),
      fulfillmentType: 'delivery',
      deliveryFee: 0.0,
      subtotal: 630.00,
      totalAmount: 630.00,
      totalCogs: 490.00,
      paymentMethod: 'others',
      paymentStatus: 'paid',
      status: 'active',
      items: [
        SaleItemModel(
          id: 'item-003',
          saleId: 'sale-003',
          riceVarietyId: 'rice-ph',
          riceVarietyCode: 'PH',
          riceVarietyName: 'Premium Hasmin',
          unit: 'kg',
          qtyInput: 10,
          totalKg: 10.0,
          appliedPricePerKg: 63.00,
          lineTotal: 630.00,
          itemCogs: 490.00,
        ),
      ],
    ),
    SaleModel(
      id: 'sale-004',
      invoiceType: 'NSI',
      invoiceNo: 'NSI-0216',
      saleDate: DateTime(2026, 11, 22, 9, 22),
      fulfillmentType: 'walk_in',
      subtotal: 162.00,
      totalAmount: 162.00,
      totalCogs: 126.00,
      paymentMethod: 'cash',
      paymentStatus: 'paid',
      status: 'voided', // VOIDED in screenshot!
      items: [
        SaleItemModel(
          id: 'item-004',
          saleId: 'sale-004',
          riceVarietyId: 'rice-cp',
          riceVarietyCode: 'CP',
          riceVarietyName: 'Sinandomeng',
          unit: 'kg',
          qtyInput: 3,
          totalKg: 3.0,
          appliedPricePerKg: 54.00,
          lineTotal: 162.00,
          itemCogs: 126.00,
        ),
      ],
    ),
  ];

  final List<ExpenseModel> _expenses = [
    ExpenseModel(
      id: 'exp-001',
      expenseDate: DateTime(2026, 11, 22),
      invoiceNo: 'EXP-031',
      category: 'FUEL',
      description: 'Delivery tricycle fuel',
      paymentMethod: 'cash',
      amount: 450.00,
    ),
    ExpenseModel(
      id: 'exp-002',
      expenseDate: DateTime(2026, 11, 22),
      invoiceNo: 'EXP-032',
      category: 'SUPPLIES',
      description: 'Plastic packaging sacks and tie',
      paymentMethod: 'cash',
      amount: 820.00,
    ),
  ];

  final List<ConsignmentClient> _consignmentClients = [
    ConsignmentClient(
      id: 'con-001',
      businessName: 'GA-RA-HE Carinderia',
      contactPerson: 'Ate Susan',
      contactInfo: '+63 917 111 2233',
      paymentTerms: '15 days',
      totalBalance: 2500.00,
    ),
    ConsignmentClient(
      id: 'con-002',
      businessName: 'Caribbean Grill & Resto',
      contactPerson: 'Chef Tony',
      contactInfo: '+63 917 444 5566',
      paymentTerms: '30 days',
      totalBalance: 4850.00,
    ),
  ];

  final List<VoidAuditModel> _voidAuditLogs = [
    VoidAuditModel(
      id: 'void-001',
      recordType: 'sale',
      recordId: 'sale-004',
      originalSnapshot: {
        'invoice_no': 'NSI-0216',
        'amount': 162.00,
        'item': 'Sinandomeng 3kg'
      },
      reason: 'Customer cancelled transaction right before packing.',
      voidedByName: 'Store Manager',
      voidedAt: DateTime(2026, 11, 22, 9, 25),
    ),
  ];

  final List<BirEntryModel> _birEntries = [
    BirEntryModel(
      id: 'bir-001',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 8),
      accountTitle: 'Cash on Hand',
      debit: 1250.00,
      credit: 0.00,
      sourceRef: 'SI 1042',
    ),
    BirEntryModel(
      id: 'bir-002',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 8),
      accountTitle: 'Sales Revenue',
      debit: 0.00,
      credit: 1250.00,
      sourceRef: 'SI 1042',
    ),
    BirEntryModel(
      id: 'bir-003',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 8),
      accountTitle: 'Accounts Receivable',
      debit: 2500.00,
      credit: 0.00,
      sourceRef: 'CON-018',
    ),
    BirEntryModel(
      id: 'bir-004',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 8),
      accountTitle: 'Consignment Sales',
      debit: 0.00,
      credit: 2500.00,
      sourceRef: 'CON-018',
    ),
    BirEntryModel(
      id: 'bir-005',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 7),
      accountTitle: 'Delivery Fuel',
      debit: 450.00,
      credit: 0.00,
      sourceRef: 'EXP-031',
    ),
    BirEntryModel(
      id: 'bir-006',
      bookType: 'GL',
      entryDate: DateTime(2026, 6, 7),
      accountTitle: 'Cash on Hand',
      debit: 0.00,
      credit: 450.00,
      sourceRef: 'EXP-031',
    ),
  ];

  final List<CapitalEntryModel> _capitalEntries = [
    CapitalEntryModel(
      id: 'cap-001',
      entryDate: DateTime(2026, 1, 15),
      entryType: 'contribution',
      amount: 150000.00,
      description: 'Owner Initial Capital Investment',
    ),
    CapitalEntryModel(
      id: 'cap-002',
      entryDate: DateTime(2026, 5, 10),
      entryType: 'contribution',
      amount: 50000.00,
      description: 'Additional working capital for expansion',
    ),
    CapitalEntryModel(
      id: 'cap-003',
      entryDate: DateTime(2026, 6, 1),
      entryType: 'withdrawal',
      amount: 15000.00,
      description: 'Owner Personal Drawing',
    ),
  ];

  int _nextSiNumber = 1043;
  int _nextNsiNumber = 218;
  int _nextExpNumber = 33;

  // GETTERS
  List<RiceVariety> getRiceVarieties() => List.unmodifiable(_riceVarieties);
  List<StockBatch> getStockBatches(String riceVarietyId) => _stockBatches
      .where((b) => b.riceVarietyId == riceVarietyId && !b.isDepleted)
      .toList();
  List<SaleModel> getSales() => List.unmodifiable(_sales);
  List<ExpenseModel> getExpenses() => List.unmodifiable(_expenses);
  List<ConsignmentClient> getConsignmentClients() =>
      List.unmodifiable(_consignmentClients);
  List<VoidAuditModel> getVoidAuditLogs() => List.unmodifiable(_voidAuditLogs);
  List<BirEntryModel> getBirEntries(String bookType) =>
      _birEntries.where((e) => e.bookType == bookType).toList();
  List<CapitalEntryModel> getCapitalEntries() =>
      List.unmodifiable(_capitalEntries);

  // Financial Summary
  double get cashBoxBalance =>
      isSupabaseConnected ? _liveCashBoxBalance : 12460.00;
  double get gcashBalance =>
      isSupabaseConnected ? _liveGcashBalance : 8940.00;
  double get todaySalesTotal => isSupabaseConnected
      ? _liveTodaySales
      : _sales
          .where((s) => !s.isVoided)
          .fold(0.0, (sum, s) => sum + s.totalAmount);
  double get todayExpensesTotal => isSupabaseConnected
      ? _liveTodayExpenses
      : _expenses
          .where((e) => !e.isVoided)
          .fold(0.0, (sum, e) => sum + e.amount);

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

  Future<UserProfile> signIn(String email, String password) async {
    if (!isSupabaseConnected) {
      final lower = email.toLowerCase();
      if (lower.contains('helper') || lower.contains('staff')) {
        switchRole(UserRole.staff);
      } else if (lower.contains('manager')) {
        switchRole(UserRole.manager);
      } else {
        switchRole(UserRole.admin);
      }
      return currentUser;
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

    await syncFromSupabase();
    return currentUser;
  }

  Future<UserProfile?> restoreSession() async {
    if (!isSupabaseConnected) return null;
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
    if (isSupabaseConnected) {
      await _backend!.signOut();
    }
  }

  Future<void> changePassword(String newPassword) async {
    final trimmed = newPassword.trim();
    if (trimmed.length < 6) {
      throw Exception('Password must be at least 6 characters.');
    }
    if (isSupabaseConnected) {
      await _supabase!.auth.updateUser(UserAttributes(password: trimmed));
    }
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
      for (final row in cashbookRows) {
        cashIn += (row['cash_amount'] as num?)?.toDouble() ?? 0.0;
        onlineIn += (row['online_amount'] as num?)?.toDouble() ?? 0.0;
      }
      double cashOut = 0.0;
      double onlineOut = 0.0;
      for (final e in _expenses.where((e) => !e.isVoided)) {
        if (e.paymentMethod == 'cash') {
          cashOut += e.amount;
        } else {
          onlineOut += e.amount;
        }
      }
      _liveCashBoxBalance = cashIn - cashOut;
      _liveGcashBalance = onlineIn - onlineOut;

      _latestReconciliation = await client
          .from('daily_cash_reconciliations')
          .select()
          .order('recon_date', ascending: false)
          .limit(1)
          .maybeSingle();
    } else {
      _liveCashBoxBalance = 0.0;
      _liveGcashBalance = 0.0;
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

  // SWITCH USER ROLE (For demo and testing RBAC when offline)
  void switchRole(UserRole role) {
    switch (role) {
      case UserRole.staff:
        currentUser = UserProfile(
          id: 'usr-staff-01',
          fullName: 'Delivery Helper',
          role: UserRole.staff,
          email: 'helper@ejbl.ph',
          phone: '+63 917 555 0186',
        );
        break;
      case UserRole.manager:
        currentUser = UserProfile(
          id: 'usr-mgr-01',
          fullName: 'Store Manager',
          role: UserRole.manager,
          email: 'manager@ejbl.ph',
          phone: '+63 917 555 0186',
        );
        break;
      case UserRole.admin:
        currentUser = UserProfile(
          id: 'usr-admin-01',
          fullName: 'Business Owner',
          role: UserRole.admin,
          email: 'admin@ejbl.ph',
          phone: '+63 917 555 0186',
        );
        break;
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
    if (isSupabaseConnected) {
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

    final invoiceNo = invoiceType == 'SI'
        ? 'SI ${_nextSiNumber++}'
        : 'NSI-${(_nextNsiNumber++).toString().padLeft(4, '0')}';

    double totalAmount = deliveryFee;
    double totalSubtotal = 0.0;
    double totalCogs = 0.0;

    final List<SaleItemModel> saleItems = [];

    for (final item in items) {
      final riceId = item['rice_variety_id'] as String;
      final unit = item['unit'] as String;
      final qtyInput = (item['qty_input'] as num).toDouble();
      final appliedPrice = (item['applied_price'] as num).toDouble();
      final isOverridden = item['is_price_overridden'] as bool? ?? false;

      final riceIndex = _riceVarieties.indexWhere((r) => r.id == riceId);
      if (riceIndex == -1) continue;
      final rice = _riceVarieties[riceIndex];

      final totalKg = unit == 'sack' ? qtyInput * 25.0 : qtyInput;
      final lineTotal =
          unit == 'sack' ? qtyInput * appliedPrice : totalKg * appliedPrice;

      // FIFO Allocation from stock batches
      double neededKg = totalKg;
      double itemCogs = 0.0;

      for (int i = 0; i < _stockBatches.length; i++) {
        final batch = _stockBatches[i];
        if (batch.riceVarietyId == riceId && !batch.isDepleted) {
          final deductKg =
              neededKg > batch.remainingKg ? batch.remainingKg : neededKg;
          final batchCogs = deductKg * batch.unitCostPerKg;

          // Update batch remaining
          _stockBatches[i] = StockBatch(
            id: batch.id,
            riceVarietyId: batch.riceVarietyId,
            supplierId: batch.supplierId,
            batchNo: batch.batchNo,
            receivedDate: batch.receivedDate,
            initialKg: batch.initialKg,
            remainingKg: batch.remainingKg - deductKg,
            unitCostPerKg: batch.unitCostPerKg,
            expenseId: batch.expenseId,
            status: (batch.remainingKg - deductKg <= 0) ? 'depleted' : 'active',
          );

          itemCogs += batchCogs;
          neededKg -= deductKg;
          if (neededKg <= 0) break;
        }
      }

      // Deduct total stock on rice variety
      _riceVarieties[riceIndex] = rice.copyWith(
        currentStockKg: (rice.currentStockKg - totalKg).clamp(0.0, 999999.0),
      );

      totalSubtotal += lineTotal;
      totalCogs += itemCogs;

      saleItems.add(SaleItemModel(
        id: 'item-${DateTime.now().millisecondsSinceEpoch}-${saleItems.length}',
        saleId: 'sale-temp',
        riceVarietyId: rice.id,
        riceVarietyCode: rice.code,
        riceVarietyName: rice.name,
        unit: unit,
        qtyInput: qtyInput,
        totalKg: totalKg,
        appliedPricePerKg: appliedPrice,
        isPriceOverridden: isOverridden,
        lineTotal: lineTotal,
        itemCogs: itemCogs,
      ));
    }

    totalAmount += totalSubtotal;

    String? clientName;
    if (isConsignment && consignmentClientId != null) {
      final clientIndex =
          _consignmentClients.indexWhere((c) => c.id == consignmentClientId);
      if (clientIndex != -1) {
        final client = _consignmentClients[clientIndex];
        clientName = client.businessName;
        _consignmentClients[clientIndex] = ConsignmentClient(
          id: client.id,
          businessName: client.businessName,
          contactPerson: client.contactPerson,
          contactInfo: client.contactInfo,
          paymentTerms: client.paymentTerms,
          totalBalance: client.totalBalance + totalAmount,
        );
      }
    }

    final newSale = SaleModel(
      id: 'sale-${DateTime.now().millisecondsSinceEpoch}',
      invoiceType: invoiceType,
      invoiceNo: invoiceNo,
      saleDate: DateTime.now(),
      fulfillmentType: fulfillmentType,
      deliveryFee: deliveryFee,
      subtotal: totalSubtotal,
      totalAmount: totalAmount,
      totalCogs: totalCogs,
      isConsignment: isConsignment,
      consignmentClientId: consignmentClientId,
      consignmentClientName: clientName,
      paymentMethod: paymentMethod,
      paymentStatus: isConsignment ? 'unpaid' : 'paid',
      status: 'active',
      createdBy: currentUser.fullName,
      items: saleItems,
    );

    _sales.insert(0, newSale);

    // Auto-post to BIR Books only for SI (receipted) sales
    if (invoiceType == 'SI') {
      if (!isConsignment) {
        _birEntries.insert(
          0,
          BirEntryModel(
            id: 'bir-${DateTime.now().millisecondsSinceEpoch}-1',
            bookType: 'CRJ',
            entryDate: DateTime.now(),
            accountTitle:
                paymentMethod == 'cash' ? 'Cash on Hand' : 'GCash/Bank',
            debit: totalAmount,
            credit: 0.00,
            sourceRef: invoiceNo,
          ),
        );
        _birEntries.insert(
          0,
          BirEntryModel(
            id: 'bir-${DateTime.now().millisecondsSinceEpoch}-2',
            bookType: 'GL',
            entryDate: DateTime.now(),
            accountTitle: 'Sales Revenue',
            debit: 0.00,
            credit: totalSubtotal,
            sourceRef: invoiceNo,
          ),
        );
      } else {
        _birEntries.insert(
          0,
          BirEntryModel(
            id: 'bir-${DateTime.now().millisecondsSinceEpoch}-3',
            bookType: 'GJ',
            entryDate: DateTime.now(),
            accountTitle: 'Accounts Receivable - Consignment',
            debit: totalAmount,
            credit: 0.00,
            sourceRef: invoiceNo,
          ),
        );
      }
    }

    return newSale;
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
    if (isSupabaseConnected) {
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

    final genInvoiceNo = invoiceNo ?? 'EXP-0${_nextExpNumber++}';
    final expense = ExpenseModel(
      id: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      expenseDate: DateTime.now(),
      invoiceNo: genInvoiceNo,
      category: category,
      description: description,
      paymentMethod: paymentMethod,
      amount: amount,
      status: 'active',
      createdBy: currentUser.fullName,
    );

    _expenses.insert(0, expense);

    // Post to CDJ
    _birEntries.insert(
      0,
      BirEntryModel(
        id: 'bir-${DateTime.now().millisecondsSinceEpoch}-4',
        bookType: 'CDJ',
        entryDate: DateTime.now(),
        accountTitle: description,
        debit: amount,
        credit: 0.00,
        sourceRef: genInvoiceNo,
      ),
    );

    return expense;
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
    if (isSupabaseConnected) {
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
      return;
    }

    final riceIndex = _riceVarieties.indexWhere((r) => r.id == riceVarietyId);
    if (riceIndex == -1) return;
    final rice = _riceVarieties[riceIndex];

    final totalCost = initialKg * unitCostPerKg;
    final batchNo =
        'BATCH-${DateTime.now().year}${DateTime.now().month.toString().padLeft(2, '0')}${DateTime.now().day.toString().padLeft(2, '0')}-${_stockBatches.length + 1}';

    // 1. Auto-create COGS Expense
    final expense = await createExpense(
      category: 'COGS',
      description:
          'Restock: ${rice.name} ($initialKg kg @ ₱$unitCostPerKg/kg) from $supplierName',
      paymentMethod: paymentMethod,
      amount: totalCost,
    );

    // 2. Add Stock Batch
    final batch = StockBatch(
      id: 'batch-${DateTime.now().millisecondsSinceEpoch}',
      riceVarietyId: riceVarietyId,
      batchNo: batchNo,
      receivedDate: DateTime.now(),
      initialKg: initialKg,
      remainingKg: initialKg,
      unitCostPerKg: unitCostPerKg,
      expenseId: expense?.id,
      status: 'active',
    );
    _stockBatches.insert(0, batch);

    // 3. Update Rice Variety currentStockKg
    _riceVarieties[riceIndex] = rice.copyWith(
      currentStockKg: rice.currentStockKg + initialKg,
    );
  }

  // Void Sale (Immutable Audit trail & inventory rollback)
  Future<bool> voidSale({
    required String saleId,
    required String reason,
  }) async {
    if (!currentUser.canVoidTransactions) {
      throw Exception(
          'Unauthorized: Only Manager or Admin can void transactions.');
    }

    if (isSupabaseConnected) {
      await _backend!.voidSale(saleId: saleId, reason: reason);
      await syncFromSupabase();
      return true;
    }

    final index = _sales.indexWhere((s) => s.id == saleId);
    if (index == -1) return false;
    final sale = _sales[index];

    // Audit Log Entry
    _voidAuditLogs.insert(
      0,
      VoidAuditModel(
        id: 'void-${DateTime.now().millisecondsSinceEpoch}',
        recordType: 'sale',
        recordId: sale.id,
        originalSnapshot: sale.toJson(),
        reason: reason,
        voidedByName: currentUser.fullName,
        voidedAt: DateTime.now(),
      ),
    );

    // Restore Inventory to varieties
    for (final item in sale.items) {
      final riceIndex =
          _riceVarieties.indexWhere((r) => r.id == item.riceVarietyId);
      if (riceIndex != -1) {
        final rice = _riceVarieties[riceIndex];
        _riceVarieties[riceIndex] = rice.copyWith(
          currentStockKg: rice.currentStockKg + item.totalKg,
        );
      }
    }

    // Mark as voided
    _sales[index] = SaleModel(
      id: sale.id,
      invoiceType: sale.invoiceType,
      invoiceNo: sale.invoiceNo,
      saleDate: sale.saleDate,
      fulfillmentType: sale.fulfillmentType,
      deliveryFee: sale.deliveryFee,
      subtotal: sale.subtotal,
      totalAmount: sale.totalAmount,
      totalCogs: sale.totalCogs,
      isConsignment: sale.isConsignment,
      consignmentClientId: sale.consignmentClientId,
      consignmentClientName: sale.consignmentClientName,
      paymentMethod: sale.paymentMethod,
      paymentStatus: sale.paymentStatus,
      status: 'voided',
      createdBy: sale.createdBy,
      items: sale.items,
    );

    return true;
  }

  Future<bool> voidExpense({
    required String expenseId,
    required String reason,
  }) async {
    if (!currentUser.canVoidTransactions) {
      throw Exception(
          'Unauthorized: Only Manager or Admin can void transactions.');
    }
    if (isSupabaseConnected) {
      await _backend!.voidExpense(expenseId: expenseId, reason: reason);
      await syncFromSupabase();
      return true;
    }
    return false;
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
    if (!currentUser.canReceiveStock) {
      throw Exception('Unauthorized to add rice varieties.');
    }

    final trimmedCode = code.trim().toUpperCase();
    final trimmedName = name.trim();
    final wholesaleKgPrice = sackWeightKg > 0
        ? double.parse((wholesaleSackPrice / sackWeightKg).toStringAsFixed(2))
        : 0.0;

    if (isSupabaseConnected) {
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

    final newVariety = RiceVariety(
      id: 'rice-${DateTime.now().millisecondsSinceEpoch}',
      code: trimmedCode,
      name: trimmedName,
      sackWeightKg: sackWeightKg,
      retailKgPrice: retailKgPrice,
      retailSackPrice: retailSackPrice,
      wholesaleSackPrice: wholesaleSackPrice,
      wholesaleKgPrice: wholesaleKgPrice,
      orderingPointKg: orderingPointKg,
      currentStockKg: 0.0,
      isActive: true,
    );
    _riceVarieties.add(newVariety);
    return newVariety;
  }

  // Update Rice Prices (Manager / Admin)
  Future<void> updateRicePrices({
    required String riceVarietyId,
    required double retailKgPrice,
    required double wholesaleSackPrice,
    required double orderingPointKg,
  }) async {
    if (!currentUser.canOverridePrice) {
      throw Exception('Unauthorized to edit rice prices.');
    }

    if (isSupabaseConnected) {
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
      return;
    }

    final index = _riceVarieties.indexWhere((r) => r.id == riceVarietyId);
    if (index != -1) {
      final rice = _riceVarieties[index];
      _riceVarieties[index] = rice.copyWith(
        retailKgPrice: retailKgPrice,
        wholesaleSackPrice: wholesaleSackPrice,
        orderingPointKg: orderingPointKg,
      );
    }
  }

  // Add Consignment Client (for clients not yet in the list)
  Future<ConsignmentClient> addConsignmentClient({
    required String businessName,
    String contactPerson = '',
    String phone = '',
  }) async {
    final trimmedName = businessName.trim();
    if (trimmedName.isEmpty) {
      throw Exception('Client / business name is required.');
    }

    if (isSupabaseConnected) {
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

    final client = ConsignmentClient(
      id: 'cons-${DateTime.now().millisecondsSinceEpoch}',
      businessName: trimmedName,
      contactPerson:
          contactPerson.trim().isEmpty ? trimmedName : contactPerson.trim(),
      contactInfo: phone.trim(),
      totalBalance: 0.0,
      isActive: true,
    );
    _consignmentClients.add(client);
    return client;
  }

  // Consignment Payment Collection
  Future<void> collectConsignmentPayment({
    required String clientId,
    required double amount,
    required String paymentMethod,
    required String refNo,
  }) async {
    if (isSupabaseConnected) {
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
      return;
    }

    final clientIndex = _consignmentClients.indexWhere((c) => c.id == clientId);
    if (clientIndex == -1) return;
    final client = _consignmentClients[clientIndex];

    _consignmentClients[clientIndex] = ConsignmentClient(
      id: client.id,
      businessName: client.businessName,
      contactPerson: client.contactPerson,
      contactInfo: client.contactInfo,
      paymentTerms: client.paymentTerms,
      totalBalance: (client.totalBalance - amount).clamp(0.0, 999999.0),
    );

    // Auto-post to CRJ
    _birEntries.insert(
      0,
      BirEntryModel(
        id: 'bir-${DateTime.now().millisecondsSinceEpoch}-5',
        bookType: 'CRJ',
        entryDate: DateTime.now(),
        accountTitle: 'Accounts Receivable Collection - ${client.businessName}',
        debit: amount,
        credit: 0.00,
        sourceRef: refNo,
      ),
    );
  }

  // Capital Entry
  Future<void> addCapitalEntry({
    required String entryType,
    required double amount,
    required String description,
  }) async {
    if (!currentUser.canAccessCapital) {
      throw Exception('Unauthorized to access Capital.');
    }

    if (isSupabaseConnected) {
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
      return;
    }

    _capitalEntries.insert(
      0,
      CapitalEntryModel(
        id: 'cap-${DateTime.now().millisecondsSinceEpoch}',
        entryDate: DateTime.now(),
        entryType: entryType,
        amount: amount,
        description: description,
      ),
    );
  }

  // Daily Cash Reconciliation (daily_cash_reconciliations)
  Future<void> saveDailyReconciliation({
    required double expectedCash,
    required double countedCashBox,
    double? expectedOnline,
    double? countedOnline,
    String? notes,
  }) async {
    if (!isSupabaseConnected || !currentUser.isAdmin) return;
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
