import 'dart:convert';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../models/bir_entry_model.dart';
import '../../models/consignment_client.dart';
import '../../models/expense_model.dart';
import '../../models/login_audit_model.dart';
import '../../models/rice_variety.dart';
import '../../models/sale_model.dart';
import '../../models/stock_batch.dart';
import '../../models/void_audit_model.dart';

/// Builds full JSON data backups and printable summary backup PDFs for EJBL Bigasan.
class StoreBackupBuilder {
  const StoreBackupBuilder._();

  static Map<String, dynamic> buildBackupMap({
    required String exportedBy,
    required List<RiceVariety> riceVarieties,
    required List<StockBatch> stockBatches,
    required List<Map<String, dynamic>> suppliers,
    required List<ConsignmentClient> consignmentClients,
    required List<SaleModel> sales,
    required List<ExpenseModel> expenses,
    required List<CapitalEntryModel> capitalEntries,
    required List<BirEntryModel> birEntries,
    required List<VoidAuditModel> voidAuditLogs,
    required List<LoginAuditModel> loginAuditLogs,
    DateTime? exportedAt,
  }) {
    final timestamp = (exportedAt ?? DateTime.now()).toUtc().toIso8601String();
    return {
      'metadata': {
        'app': 'EJBL Bigasan',
        'schema_version': '005',
        'exported_at': timestamp,
        'exported_by': exportedBy,
        'counts': {
          'rice_varieties': riceVarieties.length,
          'active_stock_batches': stockBatches.length,
          'suppliers': suppliers.length,
          'consignment_clients': consignmentClients.length,
          'sales': sales.length,
          'expenses': expenses.length,
          'capital_entries': capitalEntries.length,
          'bir_ledger_entries': birEntries.length,
          'void_audit_logs': voidAuditLogs.length,
          'login_audit_logs': loginAuditLogs.length,
        },
      },
      'rice_varieties': riceVarieties.map((v) => v.toJson()).toList(),
      'active_stock_batches': stockBatches.map((b) => b.toJson()).toList(),
      'suppliers': suppliers,
      'consignment_clients': consignmentClients.map((c) => c.toJson()).toList(),
      'sales': sales.map((s) => s.toJson()).toList(),
      'expenses': expenses.map((e) => e.toJson()).toList(),
      'capital_entries': capitalEntries.map((c) => c.toJson()).toList(),
      'bir_ledger_entries': birEntries.map((b) => b.toJson()).toList(),
      'void_audit_logs': voidAuditLogs.map((v) => v.toJson()).toList(),
      'login_audit_logs': loginAuditLogs.map((l) => l.toJson()).toList(),
    };
  }

  static String buildBackupJson({
    required String exportedBy,
    required List<RiceVariety> riceVarieties,
    required List<StockBatch> stockBatches,
    required List<Map<String, dynamic>> suppliers,
    required List<ConsignmentClient> consignmentClients,
    required List<SaleModel> sales,
    required List<ExpenseModel> expenses,
    required List<CapitalEntryModel> capitalEntries,
    required List<BirEntryModel> birEntries,
    required List<VoidAuditModel> voidAuditLogs,
    required List<LoginAuditModel> loginAuditLogs,
    DateTime? exportedAt,
  }) {
    final map = buildBackupMap(
      exportedBy: exportedBy,
      riceVarieties: riceVarieties,
      stockBatches: stockBatches,
      suppliers: suppliers,
      consignmentClients: consignmentClients,
      sales: sales,
      expenses: expenses,
      capitalEntries: capitalEntries,
      birEntries: birEntries,
      voidAuditLogs: voidAuditLogs,
      loginAuditLogs: loginAuditLogs,
      exportedAt: exportedAt,
    );
    return const JsonEncoder.withIndent('  ').convert(map);
  }

  static String _php(double amount) {
    final formatter = NumberFormat('#,##0.00');
    return 'PHP ${formatter.format(amount)}';
  }

  static Future<Uint8List> buildBackupPdfBytes({
    required String exportedBy,
    required double cashBoxBalance,
    required double gcashBalance,
    required List<RiceVariety> riceVarieties,
    required List<StockBatch> stockBatches,
    required List<ConsignmentClient> consignmentClients,
    required List<SaleModel> sales,
    required List<ExpenseModel> expenses,
    required List<CapitalEntryModel> capitalEntries,
    required List<BirEntryModel> birEntries,
    required List<VoidAuditModel> voidAuditLogs,
    required List<LoginAuditModel> loginAuditLogs,
  }) async {
    final doc = pw.Document();
    final dateFmt = DateFormat('yyyy-MM-dd');
    final stamp = DateFormat('MMM dd, yyyy h:mm a').format(DateTime.now());

    final totalStockKg =
        stockBatches.fold<double>(0.0, (sum, b) => sum + b.remainingKg);
    final totalStockCostValue =
        stockBatches.fold<double>(0.0, (sum, b) => sum + b.totalRemainingCost);
    final totalConsignmentAr =
        consignmentClients.fold<double>(0.0, (sum, c) => sum + c.totalBalance);
    final netCapital = capitalEntries.fold<double>(
      0.0,
      (sum, c) =>
          c.entryType == 'withdrawal' ? sum - c.amount : sum + c.amount,
    );

    final stockedVarieties =
        riceVarieties.where((v) => v.currentStockKg > 0).toList();

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            'EJBL BIGASAN - Full Store Backup Summary',
            style: const pw.TextStyle(
                fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Exported: $stamp by $exportedBy',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            '1. Backup Record Counts & Financial Snapshot',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
                fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const ['Section', 'Count / Volume', 'Snapshot Value'],
            data: [
              [
                'Cash Box & Online',
                'Live synced balances',
                'Cash ${_php(cashBoxBalance)} | Online ${_php(gcashBalance)}',
              ],
              [
                'Rice Varieties & Active Batches',
                '${riceVarieties.length} varieties / ${stockBatches.length} batches',
                '${totalStockKg.toStringAsFixed(1)} kg (${_php(totalStockCostValue)})',
              ],
              [
                'Consignment Clients (AR)',
                '${consignmentClients.length} clients',
                _php(totalConsignmentAr),
              ],
              [
                'Sales & Expenses',
                '${sales.length} sales / ${expenses.length} expenses',
                '${sales.where((s) => !s.isVoided).length} active sales',
              ],
              [
                'Capital & BIR Books',
                '${capitalEntries.length} capital / ${birEntries.length} BIR rows',
                'Net Capital ${_php(netCapital)}',
              ],
              [
                'Audit Trail Records',
                '${loginAuditLogs.length} login / ${voidAuditLogs.length} void logs',
                'Immutable audit retention',
              ],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            '2. Current Stocked Inventory (${stockedVarieties.length})',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (stockedVarieties.isEmpty)
            pw.Text('No positive stock varieties at export time.',
                style: const pw.TextStyle(fontSize: 8.5))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                  fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              headers: const ['Code', 'Rice Variety', 'On Hand (kg)', 'Retail / kg'],
              data: stockedVarieties
                  .map((v) => [
                        v.code,
                        v.name,
                        v.currentStockKg.toStringAsFixed(1),
                        _php(v.retailKgPrice),
                      ])
                  .toList(),
            ),
          pw.SizedBox(height: 12),
          pw.Text(
            '3. Recent Login & Void Audit Trail',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (loginAuditLogs.isEmpty && voidAuditLogs.isEmpty)
            pw.Text('No audit entries synced yet.',
                style: const pw.TextStyle(fontSize: 8.5))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                  fontSize: 8, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              headers: const ['Date / Time', 'Type', 'Actor', 'Detail / Where'],
              data: [
                ...loginAuditLogs.take(10).map((l) => [
                      DateFormat('yyyy-MM-dd HH:mm')
                          .format(l.loggedAt.toLocal()),
                      l.eventType.toUpperCase(),
                      '${l.userFullName} (${l.userRole})',
                      '${l.platform} - ${l.locationLabel}',
                    ]),
                ...voidAuditLogs.take(10).map((v) => [
                      dateFmt.format(v.voidedAt.toLocal()),
                      'VOID ${v.recordType.toUpperCase()}',
                      v.voidedByName,
                      v.reason,
                    ]),
              ],
            ),
        ],
      ),
    );

    return doc.save();
  }
}
