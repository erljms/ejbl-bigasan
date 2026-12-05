import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../core/supabase/supabase_config.dart';
import '../core/utils/fifo_insights.dart';
import '../services/ejbl_repository.dart';
import '../models/user_profile.dart';
import '../models/rice_variety.dart';
import '../models/stock_batch.dart';
import '../models/sale_model.dart';
import '../models/expense_model.dart';
import '../models/consignment_client.dart';
import '../models/login_audit_model.dart';
import '../models/void_audit_model.dart';
import '../models/bir_entry_model.dart';

// Single repository instance
final ejblRepoProvider = Provider<EjblRepository>((ref) {
  return EjblRepository(
    supabase: SupabaseConfig.isConfigured ? Supabase.instance.client : null,
  );
});

// Current User State Provider
class CurrentUserNotifier extends StateNotifier<UserProfile> {
  final EjblRepository _repo;

  CurrentUserNotifier(this._repo) : super(_repo.currentUser);

  Future<void> signIn(String email, String password) async {
    state = await _repo.signIn(email, password);
  }

  Future<bool> restoreSession() async {
    final profile = await _repo.restoreSession();
    if (profile != null) {
      state = profile;
      return true;
    }
    return false;
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = _repo.currentUser;
  }

  Future<void> changePassword(String newPassword) async {
    await _repo.changePassword(newPassword);
  }
}

final currentUserProvider = StateNotifierProvider<CurrentUserNotifier, UserProfile>((ref) {
  final repo = ref.watch(ejblRepoProvider);
  return CurrentUserNotifier(repo);
});

// App State Notifier that refreshes when transactions occur
class AppDataNotifier extends StateNotifier<int> {
  final EjblRepository repo;

  AppDataNotifier(this.repo) : super(0);

  void refresh() {
    state++;
  }
}

final appDataNotifierProvider = StateNotifierProvider<AppDataNotifier, int>((ref) {
  final repo = ref.watch(ejblRepoProvider);
  return AppDataNotifier(repo);
});

// Read-only and derived providers
final riceVarietiesProvider = Provider<List<RiceVariety>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getRiceVarieties();
});

final lowStockVarietiesProvider = Provider<List<RiceVariety>>((ref) {
  final list = ref.watch(riceVarietiesProvider);
  return list.where((r) => r.isLowStock).toList();
});

final salesProvider = Provider<List<SaleModel>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getSales();
});

final expensesProvider = Provider<List<ExpenseModel>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getExpenses();
});

final consignmentClientsProvider = Provider<List<ConsignmentClient>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getConsignmentClients();
});

final voidAuditLogsProvider = Provider<List<VoidAuditModel>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getVoidAuditLogs();
});

final loginAuditLogsProvider = Provider<List<LoginAuditModel>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getLoginAuditLogs();
});

final birEntriesProvider = Provider.family<List<BirEntryModel>, String>((ref, bookType) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getBirEntries(bookType);
});

final capitalEntriesProvider = Provider<List<CapitalEntryModel>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getCapitalEntries();
});

final activeStockBatchesProvider = Provider<List<StockBatch>>((ref) {
  ref.watch(appDataNotifierProvider);
  final repo = ref.watch(ejblRepoProvider);
  return repo.getAllActiveStockBatches();
});

final varietyInsightsMapProvider = Provider<Map<String, VarietyInsight>>((ref) {
  final varieties = ref.watch(riceVarietiesProvider);
  final batches = ref.watch(activeStockBatchesProvider);
  final sales = ref.watch(salesProvider);
  return {
    for (final v in varieties)
      v.id: FifoInsightsCalculator.computeVarietyInsight(
        variety: v,
        activeBatches: batches,
        sales: sales,
      ),
  };
});

final storeProfitInsightProvider = Provider<StoreProfitInsight>((ref) {
  final varieties = ref.watch(riceVarietiesProvider);
  final batches = ref.watch(activeStockBatchesProvider);
  final sales = ref.watch(salesProvider);
  final expenses = ref.watch(expensesProvider);
  return FifoInsightsCalculator.computeStoreInsight(
    varieties: varieties,
    allActiveBatches: batches,
    sales: sales,
    expenses: expenses,
  );
});

// Bottom Navigation Current Tab Index Provider
final bottomNavIndexProvider = StateProvider<int>((ref) => 0);
