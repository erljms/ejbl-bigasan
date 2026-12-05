import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:ejbl_bigasan/core/utils/sales_report_builder.dart';
import 'package:ejbl_bigasan/core/utils/store_backup_builder.dart';
import 'package:ejbl_bigasan/models/bir_entry_model.dart';
import 'package:ejbl_bigasan/models/consignment_client.dart';
import 'package:ejbl_bigasan/models/expense_model.dart';
import 'package:ejbl_bigasan/models/login_audit_model.dart';
import 'package:ejbl_bigasan/models/rice_variety.dart';
import 'package:ejbl_bigasan/models/sale_model.dart';
import 'package:ejbl_bigasan/models/stock_batch.dart';
import 'package:ejbl_bigasan/models/void_audit_model.dart';

void main() {
  final refNow = DateTime(2026, 12, 5, 14, 30);

  group('SalesReportBuilder', () {
    final sales = [
      SaleModel(
        id: 's1',
        invoiceType: 'SI',
        invoiceNo: '1',
        saleDate: refNow,
        fulfillmentType: 'walk_in',
        subtotal: 1250,
        totalAmount: 1250,
        totalCogs: 1000,
        paymentMethod: 'cash',
        items: [
          SaleItemModel(
            id: 'i1',
            saleId: 's1',
            riceVarietyId: 'v1',
            riceVarietyCode: 'MC',
            riceVarietyName: 'MAGIC CASTLE',
            unit: 'SACK',
            qtyInput: 1,
            totalKg: 25,
            appliedPricePerKg: 50,
            lineTotal: 1250,
            itemCogs: 1000,
          ),
        ],
      ),
      SaleModel(
        id: 's2',
        invoiceType: 'NSI',
        invoiceNo: 'NSI-001',
        saleDate: refNow.subtract(const Duration(days: 10)),
        fulfillmentType: 'pickup',
        subtotal: 1500,
        totalAmount: 1500,
        totalCogs: 1100,
        paymentMethod: 'gcash',
        items: [
          SaleItemModel(
            id: 'i2',
            saleId: 's2',
            riceVarietyId: 'v2',
            riceVarietyCode: 'CP',
            riceVarietyName: 'COCO PANDAN',
            unit: 'SACK',
            qtyInput: 1,
            totalKg: 25,
            appliedPricePerKg: 60,
            lineTotal: 1500,
            itemCogs: 1100,
          ),
        ],
      ),
      SaleModel(
        id: 's3',
        invoiceType: 'SI',
        invoiceNo: '2',
        saleDate: refNow.subtract(const Duration(days: 10)),
        fulfillmentType: 'delivery',
        subtotal: 2500,
        totalAmount: 2500,
        totalCogs: 2240,
        isConsignment: true,
        consignmentClientId: 'c1',
        consignmentClientName: 'GA-RA-HE',
        paymentMethod: 'cash',
        paymentStatus: 'unpaid',
        amountPaid: 0,
        items: [
          SaleItemModel(
            id: 'i3',
            saleId: 's3',
            riceVarietyId: 'v1',
            riceVarietyCode: 'MC',
            riceVarietyName: 'MAGIC CASTLE',
            unit: 'SACK',
            qtyInput: 2,
            totalKg: 50,
            appliedPricePerKg: 50,
            lineTotal: 2500,
            itemCogs: 2240,
          ),
        ],
      ),
      // Voided sale should be counted in voidedSaleCount and excluded from totals.
      SaleModel(
        id: 's4',
        invoiceType: 'SI',
        invoiceNo: '3',
        saleDate: refNow,
        fulfillmentType: 'walk_in',
        subtotal: 999,
        totalAmount: 999,
        totalCogs: 800,
        paymentMethod: 'cash',
        status: 'voided',
      ),
    ];

    final expenses = [
      ExpenseModel(
        id: 'e1',
        expenseDate: refNow,
        invoiceNo: 'INV-1',
        category: 'OPEX_FUEL',
        description: 'Fuel delivery',
        paymentMethod: 'cash',
        amount: 200,
      ),
      ExpenseModel(
        id: 'e2',
        expenseDate: refNow,
        invoiceNo: 'INV-2',
        category: 'COGS',
        description: 'Restock excluded from OpEx',
        paymentMethod: 'cash',
        amount: 4000,
      ),
      ExpenseModel(
        id: 'e3',
        expenseDate: refNow,
        invoiceNo: 'DRAW-1',
        category: 'PERSONAL_WITHDRAWAL',
        description: 'Owner withdrawal excluded from OpEx',
        paymentMethod: 'cash',
        amount: 500,
      ),
    ];

    test('summarizes last30Days with SI/NSI/consignment splits and FIFO profit',
        () async {
      final summary = SalesReportBuilder.summarize(
        sales: sales,
        expenses: expenses,
        period: SalesReportPeriod.last30Days,
        now: refNow,
      );

      expect(summary.activeSaleCount, 3);
      expect(summary.voidedSaleCount, 1);
      expect(summary.siCount, 2);
      expect(summary.siRevenue, 3750.0);
      expect(summary.nsiCount, 1);
      expect(summary.nsiRevenue, 1500.0);
      expect(summary.consignmentCount, 1);
      expect(summary.consignmentRevenue, 2500.0);
      expect(summary.unpaidArTotal, 2500.0);
      expect(summary.cashTotal, 1250.0);
      expect(summary.gcashTotal, 1500.0);
      expect(summary.totalKgSold, 100.0);
      expect(summary.totalRevenue, 5250.0);
      expect(summary.totalFifoCogs, 4340.0);
      expect(summary.grossProfit, 910.0);
      expect(summary.operatingExpenses, 200.0);
      expect(summary.netProfit, 710.0);
      expect(summary.varietyRows.length, 2);
      expect(summary.varietyRows.first.code, 'MC');
      expect(summary.varietyRows.first.totalKg, 75.0);

      final pdfBytes = await SalesReportBuilder.buildPdfBytes(
        summary,
        generatedBy: 'Owner Test',
      );
      expect(pdfBytes.length, greaterThan(500));
    });

    test('filters today period accurately', () {
      final summary = SalesReportBuilder.summarize(
        sales: sales,
        expenses: expenses,
        period: SalesReportPeriod.today,
        now: refNow,
      );

      expect(summary.activeSaleCount, 1);
      expect(summary.voidedSaleCount, 1);
      expect(summary.totalRevenue, 1250.0);
      expect(summary.netProfit, 50.0); // 1250 - 1000 COGS - 200 fuel
    });
  });

  group('StoreBackupBuilder', () {
    test('builds valid JSON backup and PDF summary with metadata counts',
        () async {
      final varieties = [
        RiceVariety(
          id: 'v1',
          code: 'MC',
          name: 'MAGIC CASTLE',
          wholesaleSackPrice: 1250,
          retailSackPrice: 1250,
          retailKgPrice: 50,
          orderingPointKg: 50,
          currentStockKg: 500,
        ),
      ];
      final batches = [
        StockBatch(
          id: 'b1',
          riceVarietyId: 'v1',
          batchNo: 'B1',
          receivedDate: refNow,
          initialKg: 500,
          remainingKg: 500,
          unitCostPerKg: 45,
        ),
      ];
      final clients = [
        ConsignmentClient(
          id: 'c1',
          businessName: 'GA-RA-HE',
          contactPerson: '',
          contactInfo: '09170000000',
          totalBalance: 2500,
        ),
      ];
      final loginLogs = [
        LoginAuditModel(
          id: 'l1',
          userId: 'u1',
          userEmail: 'owner@ejbl.local',
          userFullName: 'EJBL Owner',
          userRole: 'admin',
          eventType: 'login',
          platform: 'Web PWA',
          locationLabel: 'Web (ejbl-bigasan.vercel.app)',
          loggedAt: refNow,
        ),
      ];

      final jsonStr = StoreBackupBuilder.buildBackupJson(
        exportedBy: 'EJBL Owner',
        riceVarieties: varieties,
        stockBatches: batches,
        suppliers: const [],
        consignmentClients: clients,
        sales: const [],
        expenses: const [],
        capitalEntries: [
          CapitalEntryModel(
            id: 'cap1',
            entryDate: refNow,
            entryType: 'contribution',
            amount: 80000,
            description: 'Opening capital',
          ),
        ],
        birEntries: [
          BirEntryModel(
            id: 'bir1',
            bookType: 'GL',
            entryDate: refNow,
            accountTitle: 'Cash on Hand',
            debit: 80000,
            sourceRef: 'CAP-1',
          ),
        ],
        voidAuditLogs: [
          VoidAuditModel(
            id: 'va1',
            recordType: 'sale',
            recordId: 's99',
            originalSnapshot: const {'invoice_no': 'NSI-009'},
            reason: 'UAT test',
            voidedByName: 'EJBL Owner',
            voidedAt: refNow,
          ),
        ],
        loginAuditLogs: loginLogs,
        exportedAt: refNow,
      );

      final decoded = jsonDecode(jsonStr) as Map<String, dynamic>;
      final meta = decoded['metadata'] as Map<String, dynamic>;
      final counts = meta['counts'] as Map<String, dynamic>;

      expect(meta['app'], 'EJBL Bigasan');
      expect(meta['exported_by'], 'EJBL Owner');
      expect(counts['rice_varieties'], 1);
      expect(counts['active_stock_batches'], 1);
      expect(counts['consignment_clients'], 1);
      expect(counts['login_audit_logs'], 1);
      expect(counts['void_audit_logs'], 1);

      final pdfBytes = await StoreBackupBuilder.buildBackupPdfBytes(
        exportedBy: 'EJBL Owner',
        cashBoxBalance: 4075.60,
        gcashBalance: 500.00,
        riceVarieties: varieties,
        stockBatches: batches,
        consignmentClients: clients,
        sales: const [],
        expenses: const [],
        capitalEntries: const [],
        birEntries: const [],
        voidAuditLogs: const [],
        loginAuditLogs: loginLogs,
      );
      expect(pdfBytes.length, greaterThan(500));
    });
  });
}
