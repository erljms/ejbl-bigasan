import 'dart:math' as math;
import '../../models/expense_model.dart';
import '../../models/rice_variety.dart';
import '../../models/sale_model.dart';
import '../../models/stock_batch.dart';

/// FIFO stock age band for rice warehouse quality monitoring (*bukbok* / rotation alert).
enum BatchAgeTier { fresh, aging, prioritySell }

/// Classifies a rice batch's age in days into fresh (<15d), aging (15-29d), or prioritySell (>=30d).
BatchAgeTier classifyBatchAge(int days) {
  if (days >= 30) return BatchAgeTier.prioritySell;
  if (days >= 15) return BatchAgeTier.aging;
  return BatchAgeTier.fresh;
}

/// Returns a concise display badge label for a FIFO batch's age.
String batchAgeLabel(int days) {
  final clamped = math.max(0, days);
  switch (classifyBatchAge(clamped)) {
    case BatchAgeTier.fresh:
      return 'Fresh · ${clamped}d';
    case BatchAgeTier.aging:
      return 'Aging · ${clamped}d';
    case BatchAgeTier.prioritySell:
      return 'Sell First · ${clamped}d';
  }
}

/// Per-variety FIFO aging, supplier *puhunan* margin, and velocity restock decision insight.
class VarietyInsight {
  final String riceVarietyId;
  final String code;
  final String name;
  final double currentStockKg;
  final int? oldestBatchAgeDays;
  final BatchAgeTier? ageTier;
  final double? latestUnitCostPerKg;
  final double? previousUnitCostPerKg;
  final double? costDeltaPerKg;
  final double? retailMarginPct;
  final bool isLowMargin;
  final double? suggestedRetailKgPrice;
  final double avgDailyKgSold;
  final double? estimatedDaysLeft;
  final int suggestedRestockSacks;

  const VarietyInsight({
    required this.riceVarietyId,
    required this.code,
    required this.name,
    required this.currentStockKg,
    this.oldestBatchAgeDays,
    this.ageTier,
    this.latestUnitCostPerKg,
    this.previousUnitCostPerKg,
    this.costDeltaPerKg,
    this.retailMarginPct,
    this.isLowMargin = false,
    this.suggestedRetailKgPrice,
    this.avgDailyKgSold = 0.0,
    this.estimatedDaysLeft,
    this.suggestedRestockSacks = 0,
  });
}

/// Store-wide FIFO financial summary and operational decision alerts.
class StoreProfitInsight {
  final double totalRevenue;
  final double totalFifoCogs;
  final double grossProfit;
  final double grossMarginPct;
  final double operatingExpenses;
  final double netProfit;
  final List<VarietyInsight> agingVarieties;
  final List<VarietyInsight> lowMarginVarieties;
  final List<VarietyInsight> urgentRestockVarieties;

  const StoreProfitInsight({
    required this.totalRevenue,
    required this.totalFifoCogs,
    required this.grossProfit,
    required this.grossMarginPct,
    required this.operatingExpenses,
    required this.netProfit,
    required this.agingVarieties,
    required this.lowMarginVarieties,
    required this.urgentRestockVarieties,
  });
}

/// Pure-Dart decision support engine transforming EJBL FIFO batches, sales, and expenses
/// into batch aging, margin protection, days-of-stock forecasting, and net profit insights.
class FifoInsightsCalculator {
  const FifoInsightsCalculator._();

  static VarietyInsight computeVarietyInsight({
    required RiceVariety variety,
    required List<StockBatch> activeBatches,
    required List<SaleModel> sales,
    DateTime? now,
    int windowDays = 30,
  }) {
    final refNow = now ?? DateTime.now();

    final varietyBatches = activeBatches
        .where((b) => b.riceVarietyId == variety.id && !b.isDepleted)
        .toList()
      ..sort((a, b) => a.receivedDate.compareTo(b.receivedDate));

    int? oldestAgeDays;
    BatchAgeTier? ageTier;
    double? latestCost;
    double? prevCost;
    double? costDelta;
    double? marginPct;
    bool isLowMargin = false;
    double? suggestedPrice;

    if (varietyBatches.isNotEmpty) {
      final oldest = varietyBatches.first;
      oldestAgeDays = math.max(0, refNow.difference(oldest.receivedDate).inDays);
      ageTier = classifyBatchAge(oldestAgeDays);

      latestCost = varietyBatches.last.unitCostPerKg;
      if (varietyBatches.length >= 2) {
        prevCost = varietyBatches[varietyBatches.length - 2].unitCostPerKg;
        costDelta = double.parse((latestCost - prevCost).toStringAsFixed(2));
      }

      if (variety.retailKgPrice > 0) {
        marginPct = ((variety.retailKgPrice - latestCost) / variety.retailKgPrice) * 100.0;
      } else {
        marginPct = 0.0;
      }

      final hasCostHike = costDelta != null && costDelta > 0;
      isLowMargin = marginPct < 10.0 || (hasCostHike && marginPct < 15.0);
      if (isLowMargin) {
        suggestedPrice = (latestCost / 0.88).ceilToDouble();
      }
    }

    final cutoff = refNow.subtract(Duration(days: windowDays));
    double totalKgSoldInWindow = 0.0;
    DateTime? earliestSaleInWindow;

    for (final sale in sales) {
      if (sale.isVoided) continue;
      if (sale.saleDate.isBefore(cutoff)) continue;
      double saleVarietyKg = 0.0;
      for (final item in sale.items) {
        if (item.riceVarietyId == variety.id) {
          saleVarietyKg += item.totalKg;
        }
      }
      if (saleVarietyKg > 0) {
        totalKgSoldInWindow += saleVarietyKg;
        if (earliestSaleInWindow == null ||
            sale.saleDate.isBefore(earliestSaleInWindow)) {
          earliestSaleInWindow = sale.saleDate;
        }
      }
    }

    double avgDailyKg = 0.0;
    double? estimatedDaysLeft;
    if (totalKgSoldInWindow > 0 && earliestSaleInWindow != null) {
      final spanDays =
          (math.max(0, refNow.difference(earliestSaleInWindow).inDays) + 1)
              .clamp(1, windowDays);
      avgDailyKg = totalKgSoldInWindow / spanDays;
      estimatedDaysLeft = avgDailyKg > 0
          ? variety.currentStockKg / avgDailyKg
          : null;
    }

    final sackWt = variety.sackWeightKg > 0 ? variety.sackWeightKg : 25.0;
    int suggestedSacks = 0;
    if (estimatedDaysLeft != null && estimatedDaysLeft < 7.0) {
      final neededKg = (avgDailyKg * 14.0) - variety.currentStockKg;
      suggestedSacks = (neededKg / sackWt).ceil().clamp(1, 99);
    } else if (variety.isLowStock) {
      final neededKg = (variety.orderingPointKg * 2.0) - variety.currentStockKg;
      suggestedSacks = (neededKg / sackWt).ceil().clamp(1, 99);
    }

    return VarietyInsight(
      riceVarietyId: variety.id,
      code: variety.code,
      name: variety.name,
      currentStockKg: variety.currentStockKg,
      oldestBatchAgeDays: oldestAgeDays,
      ageTier: ageTier,
      latestUnitCostPerKg: latestCost,
      previousUnitCostPerKg: prevCost,
      costDeltaPerKg: costDelta,
      retailMarginPct: marginPct,
      isLowMargin: isLowMargin,
      suggestedRetailKgPrice: suggestedPrice,
      avgDailyKgSold: avgDailyKg,
      estimatedDaysLeft: estimatedDaysLeft,
      suggestedRestockSacks: suggestedSacks,
    );
  }

  static StoreProfitInsight computeStoreInsight({
    required List<RiceVariety> varieties,
    required List<StockBatch> allActiveBatches,
    required List<SaleModel> sales,
    required List<ExpenseModel> expenses,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();

    double totalRevenue = 0.0;
    double totalFifoCogs = 0.0;
    for (final s in sales) {
      if (s.isVoided) continue;
      totalRevenue += s.totalAmount;
      totalFifoCogs += s.totalCogs;
    }

    final grossProfit = totalRevenue - totalFifoCogs;
    final grossMarginPct =
        totalRevenue > 0 ? (grossProfit / totalRevenue) * 100.0 : 0.0;

    double operatingExpenses = 0.0;
    for (final e in expenses) {
      if (e.isVoided) continue;
      final cat = e.category.toUpperCase();
      if (cat == 'COGS' || cat == 'PERSONAL_WITHDRAWAL' || cat == 'DRAW') {
        continue;
      }
      operatingExpenses += e.amount;
    }

    final netProfit = grossProfit - operatingExpenses;

    final agingList = <VarietyInsight>[];
    final lowMarginList = <VarietyInsight>[];
    final urgentRestockList = <VarietyInsight>[];

    for (final v in varieties) {
      final insight = computeVarietyInsight(
        variety: v,
        activeBatches: allActiveBatches,
        sales: sales,
        now: refNow,
      );
      if (insight.ageTier == BatchAgeTier.aging ||
          insight.ageTier == BatchAgeTier.prioritySell) {
        agingList.add(insight);
      }
      if (insight.isLowMargin) {
        lowMarginList.add(insight);
      }
      if (insight.estimatedDaysLeft != null && insight.estimatedDaysLeft! < 7.0) {
        urgentRestockList.add(insight);
      }
    }

    agingList.sort((a, b) =>
        (b.oldestBatchAgeDays ?? 0).compareTo(a.oldestBatchAgeDays ?? 0));
    lowMarginList.sort((a, b) =>
        (a.retailMarginPct ?? 0).compareTo(b.retailMarginPct ?? 0));
    urgentRestockList.sort((a, b) =>
        (a.estimatedDaysLeft ?? 999).compareTo(b.estimatedDaysLeft ?? 999));

    return StoreProfitInsight(
      totalRevenue: totalRevenue,
      totalFifoCogs: totalFifoCogs,
      grossProfit: grossProfit,
      grossMarginPct: grossMarginPct,
      operatingExpenses: operatingExpenses,
      netProfit: netProfit,
      agingVarieties: agingList,
      lowMarginVarieties: lowMarginList,
      urgentRestockVarieties: urgentRestockList,
    );
  }
}
