import 'package:flutter_test/flutter_test.dart';
import 'package:ejbl_bigasan/core/utils/fifo_insights.dart';
import 'package:ejbl_bigasan/models/expense_model.dart';
import 'package:ejbl_bigasan/models/rice_variety.dart';
import 'package:ejbl_bigasan/models/sale_model.dart';
import 'package:ejbl_bigasan/models/stock_batch.dart';

void main() {
  final refNow = DateTime(2026, 12, 2, 12, 0);

  RiceVariety makeVariety({
    String id = 'rice-bp',
    String code = 'BP',
    String name = 'Buco Pandan',
    double retailKgPrice = 50.0,
    double wholesaleSackPrice = 1170.0,
    double orderingPointKg = 50.0,
    double currentStockKg = 100.0,
  }) {
    return RiceVariety(
      id: id,
      code: code,
      name: name,
      wholesaleSackPrice: wholesaleSackPrice,
      retailSackPrice: wholesaleSackPrice + 50,
      retailKgPrice: retailKgPrice,
      orderingPointKg: orderingPointKg,
      currentStockKg: currentStockKg,
    );
  }

  group('FifoInsightsCalculator', () {
    test('classifies batch age tiers accurately into fresh, aging, and prioritySell',
        () {
      expect(classifyBatchAge(0), BatchAgeTier.fresh);
      expect(classifyBatchAge(14), BatchAgeTier.fresh);
      expect(classifyBatchAge(15), BatchAgeTier.aging);
      expect(classifyBatchAge(29), BatchAgeTier.aging);
      expect(classifyBatchAge(30), BatchAgeTier.prioritySell);
      expect(batchAgeLabel(35), 'Sell First · 35d');
    });

    test('detects supplier puhunan hike and flags low margin with suggested price',
        () {
      final variety = makeVariety(retailKgPrice: 50.0);
      final batches = [
        StockBatch(
          id: 'b-1',
          riceVarietyId: 'rice-bp',
          batchNo: 'B1',
          receivedDate: refNow.subtract(const Duration(days: 20)),
          initialKg: 100,
          remainingKg: 25,
          unitCostPerKg: 40.0,
        ),
        StockBatch(
          id: 'b-2',
          riceVarietyId: 'rice-bp',
          batchNo: 'B2',
          receivedDate: refNow.subtract(const Duration(days: 2)),
          initialKg: 100,
          remainingKg: 75,
          unitCostPerKg: 45.0,
        ),
      ];

      final insight = FifoInsightsCalculator.computeVarietyInsight(
        variety: variety,
        activeBatches: batches,
        sales: const [],
        now: refNow,
      );

      expect(insight.oldestBatchAgeDays, 20);
      expect(insight.ageTier, BatchAgeTier.aging);
      expect(insight.latestUnitCostPerKg, 45.0);
      expect(insight.previousUnitCostPerKg, 40.0);
      expect(insight.costDeltaPerKg, 5.0);
      expect(insight.retailMarginPct, closeTo(10.0, 0.01));
      expect(insight.isLowMargin, isTrue);
      // 45 / 0.88 = 51.136 -> ceil = 52.0
      expect(insight.suggestedRetailKgPrice, 52.0);
    });

    test('calculates velocity-based days remaining and suggested restock sacks',
        () {
      final variety = makeVariety(
        currentStockKg: 60.0,
        orderingPointKg: 40.0,
      );
      final sales = [
        SaleModel(
          id: 's1',
          invoiceType: 'SI',
          invoiceNo: 'SI 1',
          saleDate: refNow.subtract(const Duration(days: 5)),
          fulfillmentType: 'walk_in',
          subtotal: 3000,
          totalAmount: 3000,
          totalCogs: 2400,
          paymentMethod: 'cash',
          items: [
            SaleItemModel(
              id: 'i1',
              saleId: 's1',
              riceVarietyId: 'rice-bp',
              riceVarietyCode: 'BP',
              riceVarietyName: 'Buco Pandan',
              unit: 'kg',
              qtyInput: 60,
              totalKg: 60,
              appliedPricePerKg: 50,
              lineTotal: 3000,
              itemCogs: 2400,
            ),
          ],
        ),
        // Voided sale must be ignored in velocity calculation
        SaleModel(
          id: 's2',
          invoiceType: 'NSI',
          invoiceNo: 'NSI-1',
          saleDate: refNow.subtract(const Duration(days: 1)),
          fulfillmentType: 'walk_in',
          subtotal: 5000,
          totalAmount: 5000,
          totalCogs: 4000,
          paymentMethod: 'cash',
          status: 'voided',
          items: [
            SaleItemModel(
              id: 'i2',
              saleId: 's2',
              riceVarietyId: 'rice-bp',
              riceVarietyCode: 'BP',
              riceVarietyName: 'Buco Pandan',
              unit: 'kg',
              qtyInput: 100,
              totalKg: 100,
              appliedPricePerKg: 50,
              lineTotal: 5000,
              itemCogs: 4000,
            ),
          ],
        ),
      ];

      final insight = FifoInsightsCalculator.computeVarietyInsight(
        variety: variety,
        activeBatches: const [],
        sales: sales,
        now: refNow,
      );

      // span = 5 + 1 = 6 days -> 60 / 6 = 10 kg/day -> 60 / 10 = 6.0 days left
      expect(insight.avgDailyKgSold, closeTo(10.0, 0.01));
      expect(insight.estimatedDaysLeft, closeTo(6.0, 0.01));
      // target 14d * 10 = 140 kg - 60 = 80 kg -> ceil(80/25) = 4 sacks
      expect(insight.suggestedRestockSacks, 4);
    });

    test('computes store FIFO gross and net profit excluding COGS, drawings, and voids',
        () {
      final varieties = [
        makeVariety(
          id: 'rice-bp',
          code: 'BP',
          name: 'Buco Pandan',
          retailKgPrice: 60.0,
          currentStockKg: 40.0,
        ),
      ];
      final batches = [
        StockBatch(
          id: 'b-old',
          riceVarietyId: 'rice-bp',
          batchNo: 'B-OLD',
          receivedDate: refNow.subtract(const Duration(days: 35)),
          initialKg: 100,
          remainingKg: 40,
          unitCostPerKg: 42.0,
        ),
      ];
      final sales = [
        SaleModel(
          id: 's-active',
          invoiceType: 'SI',
          invoiceNo: 'SI 2',
          saleDate: refNow,
          fulfillmentType: 'walk_in',
          subtotal: 1200,
          totalAmount: 1200,
          totalCogs: 840,
          paymentMethod: 'cash',
          items: [
            SaleItemModel(
              id: 'i-a',
              saleId: 's-active',
              riceVarietyId: 'rice-bp',
              riceVarietyCode: 'BP',
              riceVarietyName: 'Buco Pandan',
              unit: 'kg',
              qtyInput: 20,
              totalKg: 20,
              appliedPricePerKg: 60,
              lineTotal: 1200,
              itemCogs: 840,
            ),
          ],
        ),
        SaleModel(
          id: 's-void',
          invoiceType: 'SI',
          invoiceNo: 'SI 3',
          saleDate: refNow,
          fulfillmentType: 'walk_in',
          subtotal: 500,
          totalAmount: 500,
          totalCogs: 350,
          paymentMethod: 'cash',
          status: 'voided',
        ),
      ];
      final expenses = [
        ExpenseModel(
          id: 'e-cogs',
          expenseDate: refNow,
          invoiceNo: '-',
          category: 'COGS',
          description: 'Restock ignored to avoid double counting',
          paymentMethod: 'cash',
          amount: 4200,
        ),
        ExpenseModel(
          id: 'e-draw',
          expenseDate: refNow,
          invoiceNo: '-',
          category: 'PERSONAL_WITHDRAWAL',
          description: 'Owner drawing excluded from profit',
          paymentMethod: 'cash',
          amount: 200,
        ),
        ExpenseModel(
          id: 'e-fuel',
          expenseDate: refNow,
          invoiceNo: '-',
          category: 'OPEX_FUEL',
          description: 'Delivery fuel',
          paymentMethod: 'cash',
          amount: 150,
        ),
        ExpenseModel(
          id: 'e-void',
          expenseDate: refNow,
          invoiceNo: '-',
          category: 'OPEX_FUEL',
          description: 'Voided fuel',
          paymentMethod: 'cash',
          amount: 99,
          status: 'voided',
        ),
      ];

      final store = FifoInsightsCalculator.computeStoreInsight(
        varieties: varieties,
        allActiveBatches: batches,
        sales: sales,
        expenses: expenses,
        now: refNow,
      );

      expect(store.totalRevenue, 1200.0);
      expect(store.totalFifoCogs, 840.0);
      expect(store.grossProfit, 360.0);
      expect(store.grossMarginPct, closeTo(30.0, 0.01));
      expect(store.operatingExpenses, 150.0);
      expect(store.netProfit, 210.0);
      expect(store.agingVarieties.length, 1);
      expect(store.agingVarieties.first.ageTier, BatchAgeTier.prioritySell);
      expect(store.urgentRestockVarieties.length, 1);
      expect(store.lowMarginVarieties, isEmpty);
    });

    test('includes sales 20 days ago in default 30-day rolling velocity and excludes >30d sales',
        () {
      final variety = makeVariety(
        currentStockKg: 84.0,
        orderingPointKg: 50.0,
      );

      final sale20DaysAgo = SaleModel(
        id: 's-20d',
        invoiceType: 'SI',
        invoiceNo: 'SI 20',
        saleDate: refNow.subtract(const Duration(days: 20)),
        fulfillmentType: 'pickup',
        subtotal: 5250,
        totalAmount: 5250,
        totalCogs: 4480,
        paymentMethod: 'cash',
        items: [
          SaleItemModel(
            id: 'i-20d',
            saleId: 's-20d',
            riceVarietyId: 'rice-bp',
            riceVarietyCode: 'BP',
            riceVarietyName: 'Buco Pandan',
            unit: 'SACK',
            qtyInput: 4.2,
            totalKg: 105,
            appliedPricePerKg: 50,
            lineTotal: 5250,
            itemCogs: 4480,
          ),
        ],
      );

      final sale40DaysAgo = SaleModel(
        id: 's-40d',
        invoiceType: 'SI',
        invoiceNo: 'SI 40',
        saleDate: refNow.subtract(const Duration(days: 40)),
        fulfillmentType: 'pickup',
        subtotal: 2500,
        totalAmount: 2500,
        totalCogs: 2100,
        paymentMethod: 'cash',
        items: [
          SaleItemModel(
            id: 'i-40d',
            saleId: 's-40d',
            riceVarietyId: 'rice-bp',
            riceVarietyCode: 'BP',
            riceVarietyName: 'Buco Pandan',
            unit: 'SACK',
            qtyInput: 2,
            totalKg: 50,
            appliedPricePerKg: 50,
            lineTotal: 2500,
            itemCogs: 2100,
          ),
        ],
      );

      final includedInsight = FifoInsightsCalculator.computeVarietyInsight(
        variety: variety,
        activeBatches: const [],
        sales: [sale20DaysAgo],
        now: refNow,
      );
      // span = 20 + 1 = 21 days -> 105 / 21 = 5.0 kg/day -> 84 / 5 = 16.8 days left
      expect(includedInsight.avgDailyKgSold, closeTo(5.0, 0.01));
      expect(includedInsight.estimatedDaysLeft, closeTo(16.8, 0.01));

      final excludedInsight = FifoInsightsCalculator.computeVarietyInsight(
        variety: variety,
        activeBatches: const [],
        sales: [sale40DaysAgo],
        now: refNow,
      );
      expect(excludedInsight.avgDailyKgSold, 0.0);
      expect(excludedInsight.estimatedDaysLeft, isNull);
    });
  });
}
