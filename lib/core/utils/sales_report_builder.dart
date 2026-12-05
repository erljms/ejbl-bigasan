import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import '../../models/expense_model.dart';
import '../../models/sale_model.dart';

/// Filter window for generated Sales & FIFO Profit PDF reports.
enum SalesReportPeriod { today, last7Days, last30Days, allTime }

extension SalesReportPeriodLabel on SalesReportPeriod {
  String get label {
    switch (this) {
      case SalesReportPeriod.today:
        return 'Today';
      case SalesReportPeriod.last7Days:
        return 'Last 7 Days';
      case SalesReportPeriod.last30Days:
        return 'Last 30 Days';
      case SalesReportPeriod.allTime:
        return 'All Time';
    }
  }
}

/// Aggregated per-variety sales, kilogram volume, and FIFO gross profit row.
class VarietySalesRow {
  final String code;
  final String name;
  final double totalKg;
  final double revenue;
  final double fifoCogs;

  const VarietySalesRow({
    required this.code,
    required this.name,
    required this.totalKg,
    required this.revenue,
    required this.fifoCogs,
  });

  double get grossProfit => revenue - fifoCogs;
}

/// Aggregated sales, payment, and FIFO profitability summary for a reporting window.
class SalesReportSummary {
  final SalesReportPeriod period;
  final DateTime startDate;
  final DateTime endDate;
  final int activeSaleCount;
  final int voidedSaleCount;
  final int siCount;
  final double siRevenue;
  final int nsiCount;
  final double nsiRevenue;
  final int consignmentCount;
  final double consignmentRevenue;
  final double cashTotal;
  final double gcashTotal;
  final double bankTotal;
  final double unpaidArTotal;
  final double totalKgSold;
  final double totalRevenue;
  final double totalFifoCogs;
  final double grossProfit;
  final double grossMarginPct;
  final double operatingExpenses;
  final double netProfit;
  final List<VarietySalesRow> varietyRows;
  final List<SaleModel> filteredSales;

  const SalesReportSummary({
    required this.period,
    required this.startDate,
    required this.endDate,
    required this.activeSaleCount,
    required this.voidedSaleCount,
    required this.siCount,
    required this.siRevenue,
    required this.nsiCount,
    required this.nsiRevenue,
    required this.consignmentCount,
    required this.consignmentRevenue,
    required this.cashTotal,
    required this.gcashTotal,
    required this.bankTotal,
    required this.unpaidArTotal,
    required this.totalKgSold,
    required this.totalRevenue,
    required this.totalFifoCogs,
    required this.grossProfit,
    required this.grossMarginPct,
    required this.operatingExpenses,
    required this.netProfit,
    required this.varietyRows,
    required this.filteredSales,
  });
}

/// Builds sales summaries and printable A4 PDF reports covering SI, NSI, and Consignments.
class SalesReportBuilder {
  const SalesReportBuilder._();

  static DateTime _dayStart(DateTime d) => DateTime(d.year, d.month, d.day);

  static DateTime _computeStartDate(
      SalesReportPeriod period, DateTime today, List<SaleModel> sales) {
    switch (period) {
      case SalesReportPeriod.today:
        return today;
      case SalesReportPeriod.last7Days:
        return today.subtract(const Duration(days: 6));
      case SalesReportPeriod.last30Days:
        return today.subtract(const Duration(days: 29));
      case SalesReportPeriod.allTime:
        if (sales.isEmpty) return today;
        var earliest = _dayStart(sales.first.saleDate);
        for (final s in sales) {
          final d = _dayStart(s.saleDate);
          if (d.isBefore(earliest)) earliest = d;
        }
        return earliest;
    }
  }

  static bool _inRange(DateTime date, DateTime start, DateTime end) {
    final day = _dayStart(date);
    return !day.isBefore(start) && !day.isAfter(end);
  }

  static SalesReportSummary summarize({
    required List<SaleModel> sales,
    required List<ExpenseModel> expenses,
    required SalesReportPeriod period,
    DateTime? now,
  }) {
    final refNow = now ?? DateTime.now();
    final endDate = _dayStart(refNow);
    final startDate = _computeStartDate(period, endDate, sales);

    int activeSaleCount = 0;
    int voidedSaleCount = 0;
    int siCount = 0;
    double siRevenue = 0.0;
    int nsiCount = 0;
    double nsiRevenue = 0.0;
    int consignmentCount = 0;
    double consignmentRevenue = 0.0;
    double cashTotal = 0.0;
    double gcashTotal = 0.0;
    double bankTotal = 0.0;
    double unpaidArTotal = 0.0;
    double totalKgSold = 0.0;
    double totalRevenue = 0.0;
    double totalFifoCogs = 0.0;

    final varietyAccum = <String,
        ({String code, String name, double kg, double rev, double cogs})>{};
    final activeFilteredSales = <SaleModel>[];

    for (final s in sales) {
      if (!_inRange(s.saleDate, startDate, endDate)) continue;
      if (s.isVoided) {
        voidedSaleCount++;
        continue;
      }

      activeFilteredSales.add(s);
      activeSaleCount++;
      totalRevenue += s.totalAmount;
      totalFifoCogs += s.totalCogs;

      if (s.isSI) {
        siCount++;
        siRevenue += s.totalAmount;
      } else {
        nsiCount++;
        nsiRevenue += s.totalAmount;
      }

      if (s.isConsignment) {
        consignmentCount++;
        consignmentRevenue += s.totalAmount;
        unpaidArTotal += s.remainingBalance;
      }

      final collected = s.isConsignment ? s.amountPaid : s.totalAmount;
      final method = s.paymentMethod.toLowerCase();
      if (collected > 0) {
        if (method == 'cash') {
          cashTotal += collected;
        } else if (method == 'gcash') {
          gcashTotal += collected;
        } else {
          bankTotal += collected;
        }
      }

      for (final item in s.items) {
        totalKgSold += item.totalKg;
        final key = item.riceVarietyCode.isNotEmpty
            ? item.riceVarietyCode
            : item.riceVarietyId;
        final prev = varietyAccum[key];
        varietyAccum[key] = (
          code: item.riceVarietyCode.isNotEmpty ? item.riceVarietyCode : '-',
          name: item.riceVarietyName.isNotEmpty
              ? item.riceVarietyName
              : 'Rice Variety',
          kg: (prev?.kg ?? 0.0) + item.totalKg,
          rev: (prev?.rev ?? 0.0) + item.lineTotal,
          cogs: (prev?.cogs ?? 0.0) + item.itemCogs,
        );
      }
    }

    double operatingExpenses = 0.0;
    for (final e in expenses) {
      if (e.isVoided) continue;
      if (!_inRange(e.expenseDate, startDate, endDate)) continue;
      final cat = e.category.toUpperCase();
      if (cat == 'COGS' || cat == 'PERSONAL_WITHDRAWAL' || cat == 'DRAW') {
        continue;
      }
      operatingExpenses += e.amount;
    }

    final grossProfit = totalRevenue - totalFifoCogs;
    final grossMarginPct =
        totalRevenue > 0 ? (grossProfit / totalRevenue) * 100.0 : 0.0;
    final netProfit = grossProfit - operatingExpenses;

    final varietyRows = varietyAccum.values
        .map((v) => VarietySalesRow(
              code: v.code,
              name: v.name,
              totalKg: v.kg,
              revenue: v.rev,
              fifoCogs: v.cogs,
            ))
        .toList()
      ..sort((a, b) => b.revenue.compareTo(a.revenue));

    activeFilteredSales.sort((a, b) => b.saleDate.compareTo(a.saleDate));

    return SalesReportSummary(
      period: period,
      startDate: startDate,
      endDate: endDate,
      activeSaleCount: activeSaleCount,
      voidedSaleCount: voidedSaleCount,
      siCount: siCount,
      siRevenue: siRevenue,
      nsiCount: nsiCount,
      nsiRevenue: nsiRevenue,
      consignmentCount: consignmentCount,
      consignmentRevenue: consignmentRevenue,
      cashTotal: cashTotal,
      gcashTotal: gcashTotal,
      bankTotal: bankTotal,
      unpaidArTotal: unpaidArTotal,
      totalKgSold: totalKgSold,
      totalRevenue: totalRevenue,
      totalFifoCogs: totalFifoCogs,
      grossProfit: grossProfit,
      grossMarginPct: grossMarginPct,
      operatingExpenses: operatingExpenses,
      netProfit: netProfit,
      varietyRows: varietyRows,
      filteredSales: activeFilteredSales,
    );
  }

  static String _php(double amount) {
    final formatter = NumberFormat('#,##0.00');
    return 'PHP ${formatter.format(amount)}';
  }

  static Future<Uint8List> buildPdfBytes(
    SalesReportSummary summary, {
    required String generatedBy,
  }) async {
    final doc = pw.Document();
    final dateFmt = DateFormat('yyyy-MM-dd');
    final stampFmt = DateFormat('MMM dd, yyyy h:mm a');
    final generatedAt = stampFmt.format(DateTime.now());
    final rangeLabel =
        '${dateFmt.format(summary.startDate)} to ${dateFmt.format(summary.endDate)}';

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (context) => [
          pw.Text(
            'EJBL BIGASAN - Sales & FIFO Profit Report',
            style: const pw.TextStyle(
                fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'Blk 9 Lot 1, Phase 5E, Verdantpoint, San Isidro, Rodriguez, Rizal 1860',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Period: ${summary.period.label} ($rangeLabel)  |  Generated: $generatedAt by $generatedBy',
            style: const pw.TextStyle(fontSize: 8.5, color: PdfColors.grey700),
          ),
          pw.SizedBox(height: 14),
          pw.Text(
            '1. Revenue & FIFO Profitability Summary',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
                fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const ['Metric', 'Count / Volume', 'Amount'],
            data: [
              [
                'Total Active Sales Revenue',
                '${summary.activeSaleCount} sales (${summary.totalKgSold.toStringAsFixed(1)} kg)',
                _php(summary.totalRevenue),
              ],
              [
                'Receipted Sales (SI)',
                '${summary.siCount} invoices',
                _php(summary.siRevenue),
              ],
              [
                'Non-Receipted Sales (NSI)',
                '${summary.nsiCount} records',
                _php(summary.nsiRevenue),
              ],
              [
                'B2B Consignment Sales',
                '${summary.consignmentCount} deliveries',
                _php(summary.consignmentRevenue),
              ],
              [
                'FIFO Cost of Goods Sold (COGS)',
                'Batch-allocated cost',
                _php(summary.totalFifoCogs),
              ],
              [
                'FIFO Gross Profit (${summary.grossMarginPct.toStringAsFixed(1)}%)',
                'Revenue minus FIFO COGS',
                _php(summary.grossProfit),
              ],
              [
                'Operating Expenses (OpEx)',
                'Excludes restock COGS & drawings',
                _php(summary.operatingExpenses),
              ],
              [
                'Estimated Net Store Profit',
                'Gross Profit minus OpEx (${summary.voidedSaleCount} voided excluded)',
                _php(summary.netProfit),
              ],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            '2. Collection & Mode of Payment Breakdown',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.TableHelper.fromTextArray(
            headerStyle: const pw.TextStyle(
                fontSize: 8.5, fontWeight: pw.FontWeight.bold),
            cellStyle: const pw.TextStyle(fontSize: 8.5),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.grey200),
            headers: const [
              'Cash Collected',
              'GCash Collected',
              'Bank / Transfer',
              'Unpaid Consignment AR',
            ],
            data: [
              [
                _php(summary.cashTotal),
                _php(summary.gcashTotal),
                _php(summary.bankTotal),
                _php(summary.unpaidArTotal),
              ],
            ],
          ),
          pw.SizedBox(height: 12),
          pw.Text(
            '3. Sales by Rice Variety',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (summary.varietyRows.isEmpty)
            pw.Text('No active rice sales recorded in this period.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                  fontSize: 8.5, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 8),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              headers: const [
                'Code',
                'Variety',
                'Kg Sold',
                'Sacks (25kg)',
                'Revenue',
                'FIFO COGS',
                'Gross Profit',
              ],
              data: summary.varietyRows.map((v) {
                return [
                  v.code,
                  v.name,
                  v.totalKg.toStringAsFixed(1),
                  (v.totalKg / 25.0).toStringAsFixed(2),
                  _php(v.revenue),
                  _php(v.fifoCogs),
                  _php(v.grossProfit),
                ];
              }).toList(),
            ),
          pw.SizedBox(height: 12),
          pw.Text(
            '4. Sales Transactions (${summary.filteredSales.length})',
            style: const pw.TextStyle(
                fontSize: 11, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          if (summary.filteredSales.isEmpty)
            pw.Text('No transactions in selected date range.',
                style: const pw.TextStyle(fontSize: 9))
          else
            pw.TableHelper.fromTextArray(
              headerStyle: const pw.TextStyle(
                  fontSize: 8, fontWeight: pw.FontWeight.bold),
              cellStyle: const pw.TextStyle(fontSize: 7.5),
              headerDecoration:
                  const pw.BoxDecoration(color: PdfColors.grey200),
              headers: const [
                'Date',
                'Invoice',
                'Customer / Mode',
                'Payment',
                'Items',
                'Total',
              ],
              data: summary.filteredSales.map((s) {
                final itemsText = s.items
                    .map((i) =>
                        '${i.riceVarietyCode} ${i.qtyInput.toStringAsFixed(i.qtyInput % 1 == 0 ? 0 : 1)} ${i.unit}')
                    .join(', ');
                final customer = s.isConsignment
                    ? '${s.consignmentClientName ?? 'Consignment'} (${s.paymentStatus.toUpperCase()})'
                    : (s.fulfillmentType == 'delivery'
                        ? 'Delivery'
                        : 'Walk-in');
                return [
                  dateFmt.format(s.saleDate),
                  '${s.invoiceType} ${s.invoiceNo}',
                  customer,
                  s.isConsignment && s.paymentStatus == 'unpaid'
                      ? 'AR Unpaid'
                      : s.paymentMethod.toUpperCase(),
                  itemsText.isEmpty ? '-' : itemsText,
                  _php(s.totalAmount),
                ];
              }).toList(),
            ),
        ],
      ),
    );

    return doc.save();
  }
}
