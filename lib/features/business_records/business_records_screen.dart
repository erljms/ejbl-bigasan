// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/fifo_insights.dart';
import '../../core/utils/input_validator.dart';
import '../../core/utils/sales_report_builder.dart';
import '../../models/consignment_client.dart';
import '../../models/expense_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_header.dart';

class BusinessRecordsScreen extends ConsumerStatefulWidget {
  const BusinessRecordsScreen({super.key});

  @override
  ConsumerState<BusinessRecordsScreen> createState() =>
      _BusinessRecordsScreenState();
}

class _BusinessRecordsScreenState extends ConsumerState<BusinessRecordsScreen> {
  int _selectedTab = 0; // 0: Cashbook, 1: Consignments, 2: Expenses
  String _flowFilter = 'All flows';
  String _searchCashbook = '';
  final _countedCashController = TextEditingController();
  String? _reconciliationMessage;
  Color _reconciliationColor = Colors.white;

  @override
  void dispose() {
    _countedCashController.dispose();
    super.dispose();
  }

  Future<void> _handleReconciliation(double expectedCash) async {
    final cashErr = InputValidator.validateNonNegativeNumber(
      _countedCashController.text,
      fieldName: 'Counted cash',
      required: true,
    );
    if (cashErr != null) {
      setState(() {
        _reconciliationMessage = cashErr;
        _reconciliationColor = Colors.amber;
      });
      return;
    }
    final counted = double.parse(_countedCashController.text.trim());

    final diff = counted - expectedCash;
    String msg;
    Color color;
    if (diff == 0) {
      msg = 'BALANCED: Cash box perfectly matches records (₱0.00 variance)!';
      color = AppColors.successBg;
    } else if (diff > 0) {
      msg = 'SOBRA (Overage): +${CurrencyFormatter.format(diff)} above recorded cash.';
      color = Colors.amber.shade200;
    } else {
      msg = 'SHORT (Shortage): -${CurrencyFormatter.format(diff.abs())} below recorded cash.';
      color = AppColors.dangerBg;
    }

    final repo = ref.read(ejblRepoProvider);
    try {
      await repo.saveDailyReconciliation(
        expectedCash: expectedCash,
        countedCashBox: counted,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not save reconciliation: $e')),
        );
      }
      return;
    }

    setState(() {
      _reconciliationMessage = msg;
      _reconciliationColor = color;
    });

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_reconciliationMessage!),
        backgroundColor: AppColors.primaryDark,
      ),
    );
  }

  void _showCollectConsignmentDialog(ConsignmentClient client) {
    final amountController =
        TextEditingController(text: client.totalBalance.toString());
    final refController = TextEditingController();
    String paymentMethod = 'cash';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: Text('Collect Payment · ${client.businessName}'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                      'Current Outstanding: ${CurrencyFormatter.format(client.totalBalance)}',
                      style: const TextStyle(fontWeight: FontWeight.bold)),
                  const SizedBox(height: 12),
                  const Text('Payment Amount (Partial or Full):',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(prefixText: '₱ '),
                  ),
                  const SizedBox(height: 12),
                  const Text('Payment Method:',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _buildPill('Cash', 'cash', paymentMethod,
                          (v) => setDialogState(() => paymentMethod = v)),
                      const SizedBox(width: 8),
                      _buildPill('GCash', 'gcash', paymentMethod,
                          (v) => setDialogState(() => paymentMethod = v)),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: refController,
                    decoration: const InputDecoration(
                        hintText: 'Reference / OR Number (e.g. CR-091)'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final amtErr = InputValidator.validatePositiveNumber(
                      amountController.text,
                      fieldName: 'Payment amount',
                    );
                    final refErr = InputValidator.validateCode(
                      refController.text,
                      fieldName: 'Reference / OR number',
                      required: false,
                    );
                    final validationError = amtErr ?? refErr;
                    if (validationError != null) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(validationError),
                          backgroundColor: AppColors.dangerText,
                        ),
                      );
                      return;
                    }
                    final amount = double.parse(amountController.text.trim());
                    Navigator.pop(ctx);
                    final repo = ref.read(ejblRepoProvider);
                    try {
                      await repo.collectConsignmentPayment(
                        clientId: client.id,
                        amount: amount,
                        paymentMethod: paymentMethod,
                        refNo: refController.text.trim().isNotEmpty
                            ? refController.text.trim()
                            : 'CR-REC',
                      );
                      ref.read(appDataNotifierProvider.notifier).refresh();
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              'Payment of ${CurrencyFormatter.format(amount)} recorded in Cashbook & CRJ!'),
                          backgroundColor: AppColors.primaryDark,
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Error collecting payment: $e')),
                      );
                    }
                  },
                  child: const Text('Confirm Collection'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildPill(
      String title, String val, String current, Function(String) onSelect) {
    final isSelected = title.toLowerCase() == current.toLowerCase();
    return Expanded(
      child: InkWell(
        onTap: () => onSelect(val),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryDark : Colors.white,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
                color:
                    isSelected ? AppColors.primaryDark : AppColors.cardBorder),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  void _showVoidExpenseDialog(ExpenseModel exp) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: Text('Void ${exp.category} Expense',
              style:
                  const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This will reverse the cashbook & BIR CDJ/GL entries and create an immutable audit record visible to the Business Owner.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              const Text(
                'Reason for cancellation (Required):',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              TextField(
                controller: reasonController,
                decoration: const InputDecoration(
                  hintText: 'e.g. Duplicate entry or cancelled delivery',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel',
                  style: TextStyle(color: AppColors.textSecondary)),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.dangerText,
                minimumSize: const Size(100, 42),
              ),
              onPressed: () async {
                final reasonErr = InputValidator.validateText(
                  reasonController.text,
                  fieldName: 'Void reason',
                  required: true,
                  minLength: 5,
                );
                if (reasonErr != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(reasonErr),
                      backgroundColor: AppColors.dangerText,
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx);
                final repo = ref.read(ejblRepoProvider);
                try {
                  await repo.voidExpense(
                    expenseId: exp.id,
                    reason: reasonController.text.trim(),
                  );
                  ref.read(appDataNotifierProvider.notifier).refresh();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          '${exp.description} voided and retained in Audit Log.'),
                      backgroundColor: AppColors.dangerText,
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(e.toString().replaceFirst('Exception: ', '')),
                      backgroundColor: AppColors.dangerText,
                    ),
                  );
                }
              },
              child: const Text('Confirm Void'),
            ),
          ],
        );
      },
    );
  }

  Future<void> _showSalesReportDialog() async {
    SalesReportPeriod selectedPeriod = SalesReportPeriod.last30Days;
    await showDialog<void>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          final sales = ref.read(salesProvider);
          final expenses = ref.read(expensesProvider);
          final user = ref.read(currentUserProvider);
          final summary = SalesReportBuilder.summarize(
            sales: sales,
            expenses: expenses,
            period: selectedPeriod,
          );

          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: const Row(
              children: [
                Icon(Icons.assessment_outlined, color: AppColors.primaryDark),
                SizedBox(width: 8),
                Text('Sales & Profit Report',
                    style:
                        TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              ],
            ),
            content: SizedBox(
              width: 360,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Select a reporting window (includes SI, NSI, & B2B Consignments):',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<SalesReportPeriod>(
                      initialValue: selectedPeriod,
                      decoration: InputDecoration(
                        labelText: 'Report Period',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 10),
                      ),
                      items: SalesReportPeriod.values
                          .map((p) => DropdownMenuItem(
                                value: p,
                                child: Text(p.label,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setDialogState(() => selectedPeriod = val);
                        }
                      },
                    ),
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.accentMint.withValues(alpha: 0.4),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.line),
                      ),
                      child: Column(
                        children: [
                          _reportPreviewRow('Active Sales',
                              '${summary.activeSaleCount} (${summary.totalKgSold.toStringAsFixed(1)} kg)'),
                          const SizedBox(height: 6),
                          _reportPreviewRow('Total Sales Revenue',
                              CurrencyFormatter.format(summary.totalRevenue)),
                          const SizedBox(height: 6),
                          _reportPreviewRow('FIFO Gross Profit',
                              '${CurrencyFormatter.format(summary.grossProfit)} (${summary.grossMarginPct.toStringAsFixed(1)}%)'),
                          const SizedBox(height: 6),
                          _reportPreviewRow('Est. Net Profit (after OpEx)',
                              CurrencyFormatter.format(summary.netProfit)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryDark,
                  foregroundColor: Colors.white,
                ),
                onPressed: () async {
                  Navigator.pop(ctx);
                  final slug = selectedPeriod.label
                      .toLowerCase()
                      .replaceAll(' ', '_');
                  await Printing.layoutPdf(
                    name: 'EJBL_Sales_Report_$slug.pdf',
                    onLayout: (_) async => SalesReportBuilder.buildPdfBytes(
                      summary,
                      generatedBy: user.fullName.isNotEmpty
                          ? user.fullName
                          : 'EJBL User',
                    ),
                  );
                },
                icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                label: const Text('Export PDF'),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _reportPreviewRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style:
                const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
        Text(value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final sales = ref.watch(salesProvider);
    final expenses = ref.watch(expensesProvider);
    final consignments = ref.watch(consignmentClientsProvider);
    final repo = ref.watch(ejblRepoProvider);

    final expectedCashBox = repo.cashBoxBalance;
    final gcashTotal = repo.gcashBalance;
    final todaySales = repo.todaySalesTotal;
    final todayExpenses = repo.todayExpensesTotal;
    final cashDelta = repo.todayCashDelta;
    final onlineDelta = repo.todayOnlineDelta;
    final storeInsight = ref.watch(storeProfitInsightProvider);

    return Scaffold(
      appBar: const AppHeader(title: ''),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'BUSINESS RECORDS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.5,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Cashbook',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          letterSpacing: -0.5,
                        ),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'Auto-populated from your daily store activity.',
                        style: TextStyle(
                            fontSize: 13, color: AppColors.textSecondary),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: OutlinedButton.icon(
                    onPressed: _showSalesReportDialog,
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(116, 36),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      side: const BorderSide(color: AppColors.line),
                      backgroundColor: Colors.white,
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    icon: const Icon(Icons.assessment_outlined,
                        size: 16, color: AppColors.primaryDark),
                    label: const Text(
                      'Sales Report',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Tabs: Cashbook | Consignments | Expenses
            Row(
              children: [
                _buildSubTab('Cashbook', 0),
                const SizedBox(width: 20),
                _buildSubTab('Consignments', 1),
                const SizedBox(width: 20),
                _buildSubTab('Expenses', 2),
              ],
            ),
            const Divider(height: 16),

            if (_selectedTab == 0) ...[
              // 4 Stat Cards in 2x2 Grid (Matching Screenshot)
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: 'Cash box balance',
                      value: CurrencyFormatter.format(expectedCashBox),
                      delta:
                          '${cashDelta >= 0 ? '+' : '-'}${CurrencyFormatter.format(cashDelta.abs())} today',
                      isPositive: cashDelta >= 0,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      title: 'GCash / online',
                      value: CurrencyFormatter.format(gcashTotal),
                      delta:
                          '${onlineDelta >= 0 ? '+' : '-'}${CurrencyFormatter.format(onlineDelta.abs())} today',
                      isPositive: onlineDelta >= 0,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: _buildMetricCard(
                      title: "Today's sales",
                      value: CurrencyFormatter.format(todaySales),
                      delta: '${sales.length} transactions',
                      isNeutral: true,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _buildMetricCard(
                      title: "Today's expenses",
                      value: CurrencyFormatter.format(todayExpenses),
                      delta: '${expenses.length} entries',
                      isNeutral: true,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              _buildProfitInsightsCard(storeInsight),
              const SizedBox(height: 20),

              // Today's Cashbook Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.cardBorder),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Today's cashbook",
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w800)),
                    Text(DateFormat('d MMMM yyyy').format(DateTime.now()),
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.textMuted)),
                    const SizedBox(height: 14),

                    // Search & Flow filter
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            onChanged: (val) =>
                                setState(() => _searchCashbook = val),
                            decoration: const InputDecoration(
                              hintText: 'Search cashbook',
                              prefixIcon: Icon(Icons.search,
                                  size: 20, color: AppColors.textMuted),
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.inputBorder),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _flowFilter,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600),
                              items: const [
                                DropdownMenuItem(
                                    value: 'All flows',
                                    child: Text('All flows')),
                                DropdownMenuItem(
                                    value: 'expenses', child: Text('expenses')),
                                DropdownMenuItem(
                                    value: 'expenses', child: Text('expenses')),
                              ],
                              onChanged: (val) =>
                                  setState(() => _flowFilter = val!),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // expenses from Sales
                    if (_flowFilter != 'expenses')
                      ...sales
                          .where((s) => !s.isVoided && !s.isConsignment)
                          .where((s) {
                            if (_searchCashbook.trim().isEmpty) return true;
                            final query = _searchCashbook.trim().toLowerCase();
                            final desc = s.items.isNotEmpty
                                ? '${s.items.first.riceVarietyCode} ${s.items.first.riceVarietyName}'
                                : 'Rice sale';
                            return desc.toLowerCase().contains(query) ||
                                s.invoiceNo.toLowerCase().contains(query);
                          })
                          .map((s) {
                        return _buildCashFlowRow(
                          title: s.items.isNotEmpty
                              ? '${s.items.first.riceVarietyCode} ${s.items.first.riceVarietyName} · ${s.items.first.totalKg} kg'
                              : 'Rice sale',
                          subtitle:
                              '${s.invoiceNo} · ${s.paymentMethod.toUpperCase()}',
                          amount: '+${CurrencyFormatter.format(s.totalAmount)}',
                          isSales: true,
                        );
                      }),

                    // expenses from Expenses
                    if (_flowFilter != 'expenses')
                      ...expenses
                          .where((e) => !e.isVoided)
                          .where((e) {
                            if (_searchCashbook.trim().isEmpty) return true;
                            final query = _searchCashbook.trim().toLowerCase();
                            return e.description.toLowerCase().contains(query) ||
                                e.invoiceNo.toLowerCase().contains(query) ||
                                e.category.toLowerCase().contains(query);
                          })
                          .map((e) {
                        return _buildCashFlowRow(
                          title: e.description,
                          subtitle: '${e.invoiceNo} · ${e.category}',
                          amount: '-${CurrencyFormatter.format(e.amount)}',
                          isSales: false,
                        );
                      }),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // DAILY RECONCILIATION CARD (Dark Spruce Green)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.darkCardBg,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'DAILY RECONCILIATION',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.5,
                        color: Color(0xFFB4D9B8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      'Does the cash box match?',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('Expected cash',
                            style: TextStyle(
                                fontSize: 13, color: Color(0xFFD6EAD8))),
                        Text(
                          CurrencyFormatter.format(expectedCashBox),
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: Colors.white),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text(
                      'Counted cash',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFFD6EAD8)),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _countedCashController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(
                          color: Colors.white, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        filled: true,
                        fillColor: AppColors.darkCardInput,
                        hintText: 'e.g. 12460.00',
                        hintStyle: const TextStyle(color: Color(0xFF8BAE90)),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF86A389),
                          foregroundColor: const Color(0xFF142B17),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        onPressed: () => _handleReconciliation(expectedCashBox),
                        child: const Text('Save count',
                            style: TextStyle(fontWeight: FontWeight.w800)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Center(
                      child: Text(
                        'Count at closing time to identify Sobra or Short.',
                        style:
                            TextStyle(fontSize: 11, color: Color(0xFFA1C6A6)),
                      ),
                    ),
                    if (_reconciliationMessage != null) ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _reconciliationMessage!,
                          style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                              color: _reconciliationColor),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ] else if (_selectedTab == 1) ...[
              // CONSIGNMENTS TAB
              ...consignments.map((client) {
                return Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(client.businessName,
                              style: const TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.w800)),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: client.totalBalance > 0
                                  ? AppColors.warningBg
                                  : AppColors.successBg,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              client.totalBalance > 0
                                  ? 'Pending Balance'
                                  : 'Settled',
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color: client.totalBalance > 0
                                    ? AppColors.warningText
                                    : AppColors.successText,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                          'Contact: ${client.contactPerson} (${client.contactInfo}) · Terms: ${client.paymentTerms}',
                          style: const TextStyle(
                              fontSize: 12, color: AppColors.textMuted)),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Outstanding Balance',
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: AppColors.textMuted,
                                      fontWeight: FontWeight.w700)),
                              Text(
                                  CurrencyFormatter.format(client.totalBalance),
                                  style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w900,
                                      color: AppColors.primaryDark)),
                            ],
                          ),
                          if (client.totalBalance > 0 && user.isAdmin)
                            ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                minimumSize: const Size(120, 38),
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 14),
                              ),
                              onPressed: () =>
                                  _showCollectConsignmentDialog(client),
                              child: const Text('Collect Pay',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold)),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ] else ...[
              // EXPENSES LEDGER TAB
              ...expenses.map((e) {
                final canVoidExpense = user.canVoidTransactions &&
                    !e.isVoided &&
                    e.category.toUpperCase() != 'COGS';
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    e.description,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      decoration: e.isVoided
                                          ? TextDecoration.lineThrough
                                          : null,
                                      color: e.isVoided
                                          ? AppColors.textMuted
                                          : AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                if (e.isVoided) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.redBg,
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: const Text(
                                      'Voided',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.red,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            Text(
                                '${DateFormat('MMM dd, yyyy').format(e.expenseDate)} · ${e.category} · ${e.invoiceNo}',
                                style: const TextStyle(
                                    fontSize: 11, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 12),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${CurrencyFormatter.format(e.amount)}',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              decoration: e.isVoided
                                  ? TextDecoration.lineThrough
                                  : null,
                              color: e.isVoided
                                  ? AppColors.textMuted
                                  : AppColors.dangerText,
                            ),
                          ),
                          if (canVoidExpense)
                            InkWell(
                              onTap: () => _showVoidExpenseDialog(e),
                              child: const Padding(
                                padding: EdgeInsets.only(top: 4),
                                child: Text(
                                  'Void',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.dangerText),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSubTab(String title, int index) {
    final isSelected = _selectedTab == index;
    return InkWell(
      onTap: () => setState(() => _selectedTab = index),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14,
              fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
              color:
                  isSelected ? AppColors.primaryDark : AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 6),
          if (isSelected)
            Container(height: 2, width: 40, color: AppColors.primaryDark),
        ],
      ),
    );
  }

  Widget _buildProfitInsightsCard(StoreProfitInsight insight) {
    final hasAlerts = insight.lowMarginVarieties.isNotEmpty ||
        insight.agingVarieties.isNotEmpty ||
        insight.urgentRestockVarieties.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'FIFO Profit & Decision Insights',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.accentMint,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${insight.grossMarginPct.toStringAsFixed(1)}% margin',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'FIFO GROSS PROFIT',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.format(insight.grossProfit),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: insight.grossProfit >= 0
                            ? AppColors.successText
                            : AppColors.dangerText,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'OPERATING OPEX',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.format(insight.operatingExpenses),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'NET PROFIT',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      CurrencyFormatter.format(insight.netProfit),
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        color: insight.netProfit >= 0
                            ? AppColors.primaryDark
                            : AppColors.dangerText,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: hasAlerts ? AppColors.warningBg : AppColors.background,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(
                color:
                    hasAlerts ? AppColors.warningBorder : AppColors.cardBorder,
              ),
            ),
            child: hasAlerts
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (insight.lowMarginVarieties.isNotEmpty)
                        Text(
                          '• Low margin (${insight.lowMarginVarieties.length}): ${insight.lowMarginVarieties.first.name} (${insight.lowMarginVarieties.first.retailMarginPct?.toStringAsFixed(1)}%, suggest ${CurrencyFormatter.format(insight.lowMarginVarieties.first.suggestedRetailKgPrice ?? 0)}/kg)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.dangerText,
                          ),
                        ),
                      if (insight.agingVarieties.isNotEmpty)
                        Text(
                          '• Aging stock (${insight.agingVarieties.length}): ${insight.agingVarieties.first.name} batch is ${insight.agingVarieties.first.oldestBatchAgeDays} days old',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.warningText,
                          ),
                        ),
                      if (insight.urgentRestockVarieties.isNotEmpty)
                        Text(
                          '• Velocity reorder (${insight.urgentRestockVarieties.length}): ${insight.urgentRestockVarieties.first.name} ~${insight.urgentRestockVarieties.first.estimatedDaysLeft?.toStringAsFixed(1)}d left (restock ~${insight.urgentRestockVarieties.first.suggestedRestockSacks} sacks)',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                    ],
                  )
                : const Text(
                    'All active FIFO batches are fresh and margins are healthy.',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required String delta,
    bool isPositive = false,
    bool isNeutral = false,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.cardBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textMuted,
                  fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w900,
                  color: AppColors.textPrimary)),
          const SizedBox(height: 4),
          Text(
            delta,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: isNeutral
                  ? AppColors.textMuted
                  : (isPositive ? AppColors.successText : AppColors.dangerText),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCashFlowRow({
    required String title,
    required String subtitle,
    required String amount,
    required bool isSales,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: isSales ? AppColors.accentMint : AppColors.dangerBg,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isSales
                  ? Icons.arrow_upward_rounded
                  : Icons.arrow_downward_rounded,
              size: 16,
              color: isSales ? AppColors.primaryDark : AppColors.dangerText,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.w700)),
                Text(subtitle,
                    style: const TextStyle(
                        fontSize: 11, color: AppColors.textMuted)),
              ],
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: isSales ? AppColors.textPrimary : AppColors.dangerText,
            ),
          ),
        ],
      ),
    );
  }
}
