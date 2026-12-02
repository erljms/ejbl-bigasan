// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/input_validator.dart';
import '../../models/user_profile.dart';
import '../../models/rice_variety.dart';
import '../../models/sale_model.dart';
import '../../models/expense_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_header.dart';

class DailyLogScreen extends ConsumerStatefulWidget {
  const DailyLogScreen({super.key});

  @override
  ConsumerState<DailyLogScreen> createState() => _DailyLogScreenState();
}

class _DailyLogScreenState extends ConsumerState<DailyLogScreen> {
  // Tab 0: Add Sales, Tab 1: Add Expenses
  int _transactionMode = 0;

  // Sale form state
  String _invoiceType = 'SI'; // 'SI' or 'NSI'
  final DateTime _saleDate = DateTime.now();
  String _fulfillmentType = 'walk_in'; // 'walk_in' or 'delivery'
  final _deliveryFeeController = TextEditingController();

  // Items
  String? _selectedRiceId;
  String _selectedUnit = 'sack'; // 'sack' or 'kg'
  final _qtyController = TextEditingController();
  final _overriddenPriceController = TextEditingController();
  bool _isPriceOverridden = false;

  // Payment
  String _paymentMethod = 'cash'; // 'cash', 'gcash', 'others'
  String _otherPaymentOption = 'Bank Transfer';
  final _otherPaymentSpecifyController = TextEditingController();
  bool _isConsignment = false;
  String? _selectedConsignmentClientId;
  final _newConsigneeNameController = TextEditingController();
  final _newConsigneePhoneController = TextEditingController();
  final _refNoController = TextEditingController();

  // Expense form state
  String _expenseCategory = 'FUEL';
  final _expenseAmountController = TextEditingController();
  final _expenseDescController = TextEditingController();
  String _expensePaymentMethod = 'cash';
  String _expenseOtherOption = 'Bank Transfer';
  final _expenseOtherSpecifyController = TextEditingController();
  final _expenseInvoiceController = TextEditingController();

  // Log filter
  int _logSubTab = 0; // 0: Sales, 1: Expenses
  String _searchQuery = '';
  String _selectedStatusFilter = 'All status';

  @override
  void dispose() {
    _deliveryFeeController.dispose();
    _qtyController.dispose();
    _overriddenPriceController.dispose();
    _otherPaymentSpecifyController.dispose();
    _newConsigneeNameController.dispose();
    _newConsigneePhoneController.dispose();
    _refNoController.dispose();
    _expenseAmountController.dispose();
    _expenseDescController.dispose();
    _expenseOtherSpecifyController.dispose();
    _expenseInvoiceController.dispose();
    super.dispose();
  }

  double _calculateCurrentLineTotal(RiceVariety? rice) {
    if (rice == null) return 0.0;
    final qty = double.tryParse(_qtyController.text) ?? 0.0;
    return qty * _getCurrentUnitPrice(rice);
  }

  double _getCurrentUnitPrice(RiceVariety? rice) {
    if (rice == null) return 0.0;
    if (_isPriceOverridden) {
      return double.tryParse(_overriddenPriceController.text) ?? 0.0;
    }
    if (_selectedUnit == 'sack') {
      final qty = double.tryParse(_qtyController.text) ?? 1.0;
      final useWholesale = qty >= 3 || _fulfillmentType == 'walk_in';
      return useWholesale ? rice.wholesaleSackPrice : rice.retailSackPrice;
    }
    return rice.retailKgPrice;
  }

  Future<void> _handleSaveSale() async {
    final varieties = ref.read(riceVarietiesProvider);
    if (varieties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No rice varieties available.')),
      );
      return;
    }
    final rice = varieties.firstWhere(
      (r) => r.id == _selectedRiceId,
      orElse: () => varieties.first,
    );

    final qtyErr = InputValidator.validatePositiveNumber(
      _qtyController.text,
      fieldName: 'Quantity',
    );
    final deliveryErr = _fulfillmentType == 'delivery'
        ? InputValidator.validateNonNegativeNumber(
            _deliveryFeeController.text,
            fieldName: 'Delivery fee',
            required: false,
          )
        : null;
    final overrideErr = _isPriceOverridden
        ? InputValidator.validatePositiveNumber(
            _overriddenPriceController.text,
            fieldName: 'Overridden price',
          )
        : null;
    final consigneeNameErr =
        (_isConsignment && _selectedConsignmentClientId == '__OTHER__')
            ? InputValidator.validateName(
                _newConsigneeNameController.text,
                fieldName: 'Client / business name',
              )
            : null;
    final consigneePhoneErr =
        (_isConsignment && _selectedConsignmentClientId == '__OTHER__')
            ? InputValidator.validatePhone(
                _newConsigneePhoneController.text,
                required: false,
              )
            : null;
    final otherPaymentErr = _paymentMethod == 'others'
        ? InputValidator.validateText(
            _otherPaymentSpecifyController.text,
            fieldName: 'Payment details',
            required: false,
          )
        : null;
    final refErr = InputValidator.validateCode(
      _refNoController.text,
      fieldName: 'Reference number',
      required: false,
    );

    final saleValidationErr = qtyErr ??
        deliveryErr ??
        overrideErr ??
        consigneeNameErr ??
        consigneePhoneErr ??
        otherPaymentErr ??
        refErr;
    if (saleValidationErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(saleValidationErr),
          backgroundColor: AppColors.dangerText,
        ),
      );
      return;
    }

    final qty = double.parse(_qtyController.text.trim());
    final deliveryFee = _fulfillmentType == 'delivery'
        ? (double.tryParse(_deliveryFeeController.text.trim()) ?? 0.0)
        : 0.0;
    final unitPrice = _getCurrentUnitPrice(rice);

    final repo = ref.read(ejblRepoProvider);

    try {
      String? effectiveConsignmentId = _selectedConsignmentClientId;
      if (_isConsignment && _selectedConsignmentClientId == '__OTHER__') {
        final newName = _newConsigneeNameController.text.trim();
        if (newName.isEmpty) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
                content: Text('Please enter the new client / business name.')),
          );
          return;
        }
        final createdClient = await repo.addConsignmentClient(
          businessName: newName,
          phone: _newConsigneePhoneController.text.trim(),
        );
        effectiveConsignmentId = createdClient.id;
      }

      String? effectiveRefNo =
          _refNoController.text.isNotEmpty ? _refNoController.text.trim() : null;
      if (_paymentMethod == 'others') {
        final detail = _otherPaymentSpecifyController.text.trim();
        effectiveRefNo = detail.isNotEmpty
            ? '$_otherPaymentOption ($detail)'
            : _otherPaymentOption;
      }

      await repo.createSale(
        invoiceType: _invoiceType,
        fulfillmentType: _fulfillmentType,
        deliveryFee: deliveryFee,
        items: [
          {
            'rice_variety_id': rice.id,
            'unit': _selectedUnit,
            'qty_input': qty,
            'applied_price': unitPrice,
            'is_price_overridden': _isPriceOverridden,
          }
        ],
        paymentMethod: _paymentMethod,
        isConsignment: _isConsignment,
        consignmentClientId: effectiveConsignmentId,
        refNo: effectiveRefNo,
      );

      ref.read(appDataNotifierProvider.notifier).refresh();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
                'Sale saved successfully with continuous $_invoiceType numbering!'),
            backgroundColor: AppColors.primaryDark,
          ),
        );
      }

      // Reset form (keep inputs blank)
      setState(() {
        _qtyController.clear();
        _deliveryFeeController.clear();
        _isPriceOverridden = false;
        _overriddenPriceController.clear();
        _otherPaymentSpecifyController.clear();
        _newConsigneeNameController.clear();
        _newConsigneePhoneController.clear();
        _refNoController.clear();
        if (_selectedConsignmentClientId == '__OTHER__') {
          _selectedConsignmentClientId = null;
        }
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Error saving sale: $e'),
          backgroundColor: AppColors.dangerText,
        ),
      );
    }
  }

  Future<void> _handleSaveExpense() async {
    final validationErr = InputValidator.validatePositiveNumber(
          _expenseAmountController.text,
          fieldName: 'Expense amount',
        ) ??
        InputValidator.validateText(
          _expenseDescController.text,
          fieldName: 'Expense description',
          required: true,
          minLength: 3,
        ) ??
        InputValidator.validateText(
          _expenseOtherSpecifyController.text,
          fieldName: 'Other details',
          required: false,
        ) ??
        InputValidator.validateCode(
          _expenseInvoiceController.text,
          fieldName: 'Invoice / OR number',
          required: false,
        );
    if (validationErr != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(validationErr),
          backgroundColor: AppColors.dangerText,
        ),
      );
      return;
    }
    final amount = double.parse(_expenseAmountController.text.trim());

    final repo = ref.read(ejblRepoProvider);
    try {
      await repo.createExpense(
        category: _expenseCategory,
        description: _expenseDescController.text.trim(),
        paymentMethod: _expensePaymentMethod,
        amount: amount,
      );

      ref.read(appDataNotifierProvider.notifier).refresh();

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Expense logged and auto-posted to Cashbook & CDJ!'),
          backgroundColor: AppColors.primaryDark,
        ),
      );

      setState(() {
        _expenseAmountController.clear();
        _expenseDescController.clear();
      });
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error saving expense: $e')),
      );
    }
  }

  void _showVoidDialog(SaleModel sale) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Text(
            'Void ${sale.invoiceNo}?',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'This will restore inventory to the exact FIFO batches and create an immutable audit record visible to the Business Owner.',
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
                  hintText: 'e.g. Customer cancelled order before dispatch',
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
                  await repo.voidSale(
                    saleId: sale.id,
                    reason: reasonController.text.trim(),
                  );
                  ref.read(appDataNotifierProvider.notifier).refresh();
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(
                          '${sale.invoiceNo} voided and retained in Audit Log.'),
                      backgroundColor: AppColors.dangerText,
                    ),
                  );
                } catch (e) {
                  if (!mounted) return;
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(e.toString())),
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

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final riceVarieties = ref.watch(riceVarietiesProvider);
    final consignmentClients = ref.watch(consignmentClientsProvider);
    final sales = ref.watch(salesProvider);
    final expenses = ref.watch(expensesProvider);

    _selectedRiceId ??=
        riceVarieties.isNotEmpty ? riceVarieties.first.id : null;
    final currentRice = riceVarieties.isEmpty
        ? null
        : riceVarieties.firstWhere(
            (r) => r.id == _selectedRiceId,
            orElse: () => riceVarieties.first,
          );

    final lineTotal = _calculateCurrentLineTotal(currentRice);
    final deliveryFee = _fulfillmentType == 'delivery'
        ? (double.tryParse(_deliveryFeeController.text) ?? 0.0)
        : 0.0;
    final grandTotal = lineTotal + deliveryFee;

    // Filter sales
    final filteredSales = sales.where((s) {
      final matchesSearch =
          s.invoiceNo.toLowerCase().contains(_searchQuery.toLowerCase()) ||
              s.items.any((i) => i.riceVarietyName
                  .toLowerCase()
                  .contains(_searchQuery.toLowerCase()));
      if (_selectedStatusFilter == 'Active') {
        return matchesSearch && !s.isVoided;
      }
      if (_selectedStatusFilter == 'Voided') return matchesSearch && s.isVoided;
      return matchesSearch;
    }).toList();

    // Filter expenses
    final filteredExpenses = expenses.where((e) {
      return e.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.invoiceNo.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: const AppHeader(title: ''),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Overline & Subtitle
            const Text(
              'DAILY OPERATIONS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Record a transaction',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Sales and expenses automatically flow into your business records.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),

            // Top Toggle: + Add Sales vs - Add Expenses
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFECEFEA),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildTransactionToggle(
                      title: 'Add Sales',
                      subtitle: 'Record sale',
                      icon: Icons.add,
                      isSelected: _transactionMode == 0,
                      onTap: () => setState(() => _transactionMode = 0),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: _buildTransactionToggle(
                      title: 'Add Expenses',
                      subtitle: 'Record expense',
                      icon: Icons.remove,
                      isSelected: _transactionMode == 1,
                      onTap: () => setState(() => _transactionMode = 1),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // FORM SECTION
            if (_transactionMode == 0) ...[
              // 01 SALE DETAILS
              _buildSectionCard(
                stepNumber: '01',
                title: 'Sale details',
                headerAction: 'Choose type',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: _buildInvoiceTypeCard(
                            title: 'Sales Invoice',
                            desc: 'With physical receipt',
                            isSelected: _invoiceType == 'SI',
                            onTap: () => setState(() => _invoiceType = 'SI'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _buildInvoiceTypeCard(
                            title: 'Non-Sales Invoice',
                            desc: 'No Customer receipt',
                            isSelected: _invoiceType == 'NSI',
                            onTap: () => setState(() => _invoiceType = 'NSI'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text('Date',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.inputBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            DateFormat('MM/dd/yyyy').format(_saleDate),
                            style: const TextStyle(
                                fontSize: 14, fontWeight: FontWeight.w500),
                          ),
                          const Icon(Icons.calendar_today_outlined,
                              size: 18, color: AppColors.textMuted),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Fulfillment',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: _buildFulfillmentButton(
                            title: 'Walk-in',
                            isSelected: _fulfillmentType == 'walk_in',
                            onTap: () =>
                                setState(() => _fulfillmentType = 'walk_in'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _buildFulfillmentButton(
                            title: 'Delivery',
                            isSelected: _fulfillmentType == 'delivery',
                            onTap: () =>
                                setState(() => _fulfillmentType = 'delivery'),
                          ),
                        ),
                      ],
                    ),
                    if (_fulfillmentType == 'delivery') ...[
                      const SizedBox(height: 12),
                      const Text(
                        'Delivery Fee (Recorded as separate store income)',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.primaryDark),
                      ),
                      const SizedBox(height: 6),
                      TextField(
                        controller: _deliveryFeeController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          prefixText: '₱ ',
                          hintText: 'e.g. 50.00',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // 02 ORDER ITEMS
              _buildSectionCard(
                stepNumber: '02',
                title: 'Order items',
                headerAction: '+ Add item',
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.cardBorder),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 22,
                            height: 22,
                            decoration: const BoxDecoration(
                              color: AppColors.primaryDark,
                              shape: BoxShape.circle,
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              '1',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 8),
                          const Text('Rice variety',
                              style: TextStyle(
                                  fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.inputBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _selectedRiceId,
                            isExpanded: true,
                            items: riceVarieties.map((r) {
                              return DropdownMenuItem<String>(
                                value: r.id,
                                child: Text(
                                    '${r.code} - ${r.name} (${r.currentStockKg} kg left)'),
                              );
                            }).toList(),
                            onChanged: (val) {
                              setState(() {
                                _selectedRiceId = val;
                              });
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Unit',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                        color: AppColors.inputBorder),
                                  ),
                                  child: DropdownButtonHideUnderline(
                                    child: DropdownButton<String>(
                                      value: _selectedUnit,
                                      isExpanded: true,
                                      items: const [
                                        DropdownMenuItem(
                                            value: 'sack',
                                            child: Text('Sack (25kg)')),
                                        DropdownMenuItem(
                                            value: 'kg',
                                            child: Text('Kilogram (kg)')),
                                      ],
                                      onChanged: (val) {
                                        setState(() {
                                          _selectedUnit = val!;
                                        });
                                      },
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Quantity',
                                    style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600)),
                                const SizedBox(height: 6),
                                TextField(
                                  controller: _qtyController,
                                  keyboardType: TextInputType.number,
                                  decoration:
                                      const InputDecoration(hintText: 'e.g. 2'),
                                  onChanged: (_) => setState(() {}),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text('Unit price',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      if (!_isPriceOverridden)
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.inputBorder),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                CurrencyFormatter.format(
                                    _getCurrentUnitPrice(currentRice)),
                                style: const TextStyle(
                                    fontSize: 14, fontWeight: FontWeight.w700),
                              ),
                              const Icon(Icons.lock_outline_rounded,
                                  size: 16, color: AppColors.textMuted),
                            ],
                          ),
                        )
                      else
                        TextField(
                          controller: _overriddenPriceController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            prefixText: '₱ ',
                            hintText: 'Enter custom price',
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              const Text('Line total: ',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: AppColors.textSecondary)),
                              Text(
                                CurrencyFormatter.format(lineTotal),
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                          InkWell(
                            onTap: () {
                              if (!user.canOverridePrice) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text(
                                        'Staff role cannot override prices. Manager or Owner approval required.'),
                                  ),
                                );
                              } else {
                                setState(() {
                                  _isPriceOverridden = !_isPriceOverridden;
                                  if (_isPriceOverridden) {
                                    _overriddenPriceController.text =
                                        _getCurrentUnitPrice(currentRice)
                                            .toString();
                                  }
                                });
                              }
                            },
                            child: Text(
                              _isPriceOverridden
                                  ? 'Reset guide price'
                                  : 'Override price',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: user.canOverridePrice
                                    ? AppColors.primaryDark
                                    : AppColors.textMuted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),

              // 03 PAYMENT
              _buildSectionCard(
                stepNumber: '03',
                title: 'Payment',
                headerAction: '',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Payment method',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _buildPaymentMethodPill('Cash', 'cash'),
                        const SizedBox(width: 8),
                        _buildPaymentMethodPill('GCash', 'gcash'),
                        const SizedBox(width: 8),
                        _buildPaymentMethodPill('Others', 'others'),
                      ],
                    ),
                    if (_paymentMethod == 'others') ...[
                      const SizedBox(height: 12),
                      const Text('Specify Other Payment Option',
                          style: TextStyle(
                              fontSize: 12, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.inputBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _otherPaymentOption,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(
                                  value: 'Bank Transfer',
                                  child: Text('Bank Transfer')),
                              DropdownMenuItem(
                                  value: 'Maya', child: Text('Maya')),
                              DropdownMenuItem(
                                  value: 'Check', child: Text('Check')),
                              DropdownMenuItem(
                                  value: 'Credit / Card',
                                  child: Text('Credit / Card')),
                              DropdownMenuItem(
                                  value: 'Other (specify)',
                                  child: Text('Other (specify)')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _otherPaymentOption = val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _otherPaymentSpecifyController,
                        decoration: InputDecoration(
                          hintText: _otherPaymentOption == 'Other (specify)'
                              ? 'Enter payment method & reference'
                              : 'Reference / details (optional)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Checkbox(
                                value: _isConsignment,
                                activeColor: AppColors.primaryDark,
                                onChanged: (val) {
                                  setState(() {
                                    _isConsignment = val ?? false;
                                  });
                                },
                              ),
                              const Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Consignment sale',
                                      style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700),
                                    ),
                                    Text(
                                      'Payment will be collected later from a B2B client.',
                                      style: TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textMuted),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (_isConsignment) ...[
                            const Divider(height: 16),
                            const Align(
                              alignment: Alignment.centerLeft,
                              child: Text('Select B2B Consignee',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                            ),
                            const SizedBox(height: 6),
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border:
                                    Border.all(color: AppColors.inputBorder),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _selectedConsignmentClientId ??
                                      (consignmentClients.isNotEmpty
                                          ? consignmentClients.first.id
                                          : '__OTHER__'),
                                  isExpanded: true,
                                  items: [
                                    ...consignmentClients.map((c) {
                                      return DropdownMenuItem(
                                        value: c.id,
                                        child: Text(
                                            '${c.businessName} (Bal: ${CurrencyFormatter.format(c.totalBalance)})'),
                                      );
                                    }),
                                    const DropdownMenuItem(
                                      value: '__OTHER__',
                                      child: Text(
                                          '+ Other / New client (not in list)'),
                                    ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedConsignmentClientId = val;
                                    });
                                  },
                                ),
                              ),
                            ),
                            if ((_selectedConsignmentClientId ??
                                    (consignmentClients.isNotEmpty
                                        ? consignmentClients.first.id
                                        : '__OTHER__')) ==
                                '__OTHER__') ...[
                              const SizedBox(height: 10),
                              TextField(
                                controller: _newConsigneeNameController,
                                decoration: const InputDecoration(
                                  hintText: 'Client / business name',
                                ),
                              ),
                              const SizedBox(height: 8),
                              TextField(
                                controller: _newConsigneePhoneController,
                                keyboardType: TextInputType.phone,
                                decoration: const InputDecoration(
                                  hintText: 'Contact / mobile (optional)',
                                ),
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('Order total',
                                style: TextStyle(
                                    fontSize: 11, color: AppColors.textMuted)),
                            Text(
                              CurrencyFormatter.format(grandTotal),
                              style: const TextStyle(
                                  fontSize: 22,
                                  fontWeight: FontWeight.w900,
                                  color: AppColors.textPrimary),
                            ),
                          ],
                        ),
                        Flexible(
                          child: ElevatedButton(
                            onPressed: _handleSaveSale,
                            style: ElevatedButton.styleFrom(
                              minimumSize: const Size(0, 48),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 12),
                            ),
                            child: const FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text('Save sale',
                                      style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.bold)),
                                  SizedBox(width: 6),
                                  Icon(Icons.arrow_forward_rounded, size: 18),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ] else ...[
              // ADD EXPENSE FORM
              _buildSectionCard(
                stepNumber: '01',
                title: 'Expense details',
                headerAction: 'Record OPEX',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Category',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.inputBorder),
                      ),
                      child: DropdownButtonHideUnderline(
                        child: DropdownButton<String>(
                          value: _expenseCategory,
                          isExpanded: true,
                          items: const [
                            DropdownMenuItem(
                                value: 'FUEL',
                                child: Text('Fuel / Tricycle Delivery')),
                            DropdownMenuItem(
                                value: 'SUPPLIES',
                                child: Text('Store Supplies & Sacks')),
                            DropdownMenuItem(
                                value: 'UTILITIES',
                                child: Text('Electricity & Water')),
                            DropdownMenuItem(
                                value: 'PERMIT',
                                child: Text('Permits & Licensing')),
                            DropdownMenuItem(
                                value: 'MISC',
                                child: Text('Miscellaneous Operating')),
                            DropdownMenuItem(
                                value: 'DRAW',
                                child: Text('Owner Personal Drawing')),
                          ],
                          onChanged: (val) =>
                              setState(() => _expenseCategory = val!),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    const Text('Amount (₱)',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _expenseAmountController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                          prefixText: '₱ ', hintText: '0.00'),
                    ),
                    const SizedBox(height: 14),
                    const Text('Description',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _expenseDescController,
                      decoration: const InputDecoration(
                          hintText: 'e.g. Delivery fuel or store maintenance'),
                    ),
                    const SizedBox(height: 14),
                    const Text('Payment Method',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildExpensePaymentPill('Cash', 'cash'),
                        const SizedBox(width: 8),
                        _buildExpensePaymentPill('GCash', 'gcash'),
                        const SizedBox(width: 8),
                        _buildExpensePaymentPill('Others', 'others'),
                      ],
                    ),
                    if (_expensePaymentMethod == 'others') ...[
                      const SizedBox(height: 12),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: AppColors.inputBorder),
                        ),
                        child: DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _expenseOtherOption,
                            isExpanded: true,
                            items: const [
                              DropdownMenuItem(
                                  value: 'Bank Transfer',
                                  child: Text('Bank Transfer')),
                              DropdownMenuItem(
                                  value: 'Maya', child: Text('Maya')),
                              DropdownMenuItem(
                                  value: 'Check', child: Text('Check')),
                              DropdownMenuItem(
                                  value: 'Other (specify)',
                                  child: Text('Other (specify)')),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() => _expenseOtherOption = val);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _expenseOtherSpecifyController,
                        decoration: InputDecoration(
                          hintText: _expenseOtherOption == 'Other (specify)'
                              ? 'Enter payment method & reference'
                              : 'Reference / details (optional)',
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: _handleSaveExpense,
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text('Save expense',
                              style: TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.bold)),
                          SizedBox(width: 8),
                          Icon(Icons.arrow_forward_rounded, size: 18),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 28),

            // TODAY'S LOG LIST SECTION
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            "Today's log",
                            style: TextStyle(
                                fontSize: 18, fontWeight: FontWeight.w800),
                          ),
                          Text(
                            '${sales.length + expenses.length} transactions',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textMuted),
                          ),
                        ],
                      ),
                      PopupMenuButton<String>(
                        icon: const Icon(Icons.more_horiz_rounded,
                            color: AppColors.textMuted),
                        onSelected: (value) {
                          if (value == 'view_all') {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => _AllTransactionsScreen(
                                  initialTab: _logSubTab == 2 ? 0 : _logSubTab,
                                  onVoidSale: _showVoidDialog,
                                  onVoidExpense: _showVoidExpenseDialog,
                                ),
                              ),
                            );
                          } else if (value == 'refresh') {
                            ref
                                .read(appDataNotifierProvider.notifier)
                                .refresh();
                          } else if (value == 'clear') {
                            setState(() {
                              _searchQuery = '';
                              _selectedStatusFilter = 'All status';
                            });
                          }
                        },
                        itemBuilder: (ctx) => const [
                          PopupMenuItem(
                            value: 'view_all',
                            child: Text('View all transactions'),
                          ),
                          PopupMenuItem(
                            value: 'refresh',
                            child: Text('Refresh log'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Sales & Expenses Total Badges
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'SALES',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.format(
                                    ref.read(ejblRepoProvider).todaySalesTotal),
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'EXPENSES',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textMuted),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                CurrencyFormatter.format(ref
                                    .read(ejblRepoProvider)
                                    .todayExpensesTotal),
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w900,
                                    color: AppColors.textPrimary),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Subtabs: Sales (x) vs Expenses (y) vs Audit (z)
                  Row(
                    children: [
                      _buildLogSubTab('Sales', sales.length, 0),
                      const SizedBox(width: 16),
                      _buildLogSubTab('Expenses', expenses.length, 1),
                      if (user.canVoidTransactions) ...[
                        const SizedBox(width: 16),
                        _buildLogSubTab(
                          'Audit',
                          ref.watch(voidAuditLogsProvider).length,
                          2,
                        ),
                      ],
                    ],
                  ),
                  const Divider(height: 16),

                  // Search & Status filter
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          onChanged: (val) =>
                              setState(() => _searchQuery = val),
                          decoration: InputDecoration(
                            hintText: _logSubTab == 0
                                ? 'Search sales'
                                : _logSubTab == 1
                                    ? 'Search expenses'
                                    : 'Search voided records',
                            prefixIcon: const Icon(Icons.search,
                                size: 20, color: AppColors.textMuted),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 10),
                          ),
                        ),
                      ),
                      if (_logSubTab == 0) ...[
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
                              value: _selectedStatusFilter,
                              style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textPrimary,
                                  fontWeight: FontWeight.w600),
                              items: const [
                                DropdownMenuItem(
                                    value: 'All status',
                                    child: Text('All status')),
                                DropdownMenuItem(
                                    value: 'Active', child: Text('Active')),
                                DropdownMenuItem(
                                    value: 'Voided', child: Text('Voided')),
                              ],
                              onChanged: (val) =>
                                  setState(() => _selectedStatusFilter = val!),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 16),

                  // List items
                  if (_logSubTab == 0) ...[
                    ...filteredSales
                        .map((sale) => _buildSaleListItem(sale, user)),
                  ] else if (_logSubTab == 1) ...[
                    ...filteredExpenses
                        .map((exp) => _buildExpenseListItem(exp, user)),
                  ] else ...[
                    Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.verified_user_outlined,
                              size: 14, color: AppColors.muted),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              user.isAdmin
                                  ? 'Full review · every void is permanent and cannot be deleted.'
                                  : 'View own · every void is permanent and cannot be deleted.',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    ...ref
                        .watch(voidAuditLogsProvider)
                        .where((a) =>
                            _searchQuery.isEmpty ||
                            a.reason
                                .toLowerCase()
                                .contains(_searchQuery.toLowerCase()) ||
                            a.voidedByName
                                .toLowerCase()
                                .contains(_searchQuery.toLowerCase()))
                        .map((log) => Container(
                              margin: const EdgeInsets.only(bottom: 10),
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              decoration: const BoxDecoration(
                                border: Border(
                                  bottom: BorderSide(
                                      color: AppColors.cardBorder, width: 0.8),
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: AppColors.redBg,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: const Icon(
                                        Icons.verified_user_outlined,
                                        size: 16,
                                        color: AppColors.red),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Text(
                                              log.recordType.toUpperCase(),
                                              style: const TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.ink,
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.redBg,
                                                borderRadius:
                                                    BorderRadius.circular(20),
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
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          log.reason,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.ink,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Voided by ${log.voidedByName} · ${DateFormat('dd MMM yyyy · h:mm a').format(log.voidedAt)}',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.muted,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  InkWell(
                                    onTap: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) => AlertDialog(
                                          title: const Text(
                                            'Voided Record Snapshot',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 16),
                                          ),
                                          content: Text(
                                            log.originalSnapshot,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontFamily: 'monospace'),
                                          ),
                                          actions: [
                                            TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(ctx),
                                              child: const Text('Close'),
                                            ),
                                          ],
                                        ),
                                      );
                                    },
                                    child: const Padding(
                                      padding: EdgeInsets.only(top: 4),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'View snapshot',
                                            style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700,
                                              color: AppColors.green,
                                            ),
                                          ),
                                          Icon(Icons.chevron_right,
                                              size: 14, color: AppColors.green),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )),
                  ],

                  const SizedBox(height: 12),
                  Center(
                    child: TextButton(
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => _AllTransactionsScreen(
                              initialTab: _logSubTab,
                              onVoidSale: _showVoidDialog,
                              onVoidExpense: _showVoidExpenseDialog,
                            ),
                          ),
                        );
                      },
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('View all transactions',
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primaryDark)),
                          SizedBox(width: 4),
                          Icon(Icons.chevron_right,
                              size: 16, color: AppColors.primaryDark),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTransactionToggle({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
          boxShadow: isSelected
              ? [
                  const BoxShadow(
                      color: Color(0x0C000000),
                      blurRadius: 4,
                      offset: Offset(0, 2))
                ]
              : null,
        ),
        child: Row(
          children: [
            Icon(
              icon,
              size: 20,
              color: isSelected ? AppColors.primaryDark : AppColors.textMuted,
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                    color: isSelected
                        ? AppColors.textPrimary
                        : AppColors.textSecondary,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11,
                    color: isSelected
                        ? AppColors.textSecondary
                        : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionCard({
    required String stepNumber,
    required String title,
    required String headerAction,
    required Widget child,
  }) {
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
              Row(
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: AppColors.accentMint,
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      stepNumber,
                      style: const TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primaryDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
              if (headerAction.isNotEmpty)
                Text(
                  headerAction,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _buildInvoiceTypeCard({
    required String title,
    required String desc,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : AppColors.background,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? AppColors.primaryDark : AppColors.cardBorder,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                color:
                    isSelected ? AppColors.primaryDark : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              desc,
              style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFulfillmentButton({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? AppColors.accentMint : Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? AppColors.primaryDark : AppColors.cardBorder,
          ),
        ),
        alignment: Alignment.center,
        child: Text(
          title,
          style: TextStyle(
            fontSize: 13,
            fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
            color: isSelected ? AppColors.primaryDark : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }

  Widget _buildPaymentMethodPill(String title, String value) {
    final isSelected = _paymentMethod == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _paymentMethod = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryDark : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppColors.primaryDark : AppColors.cardBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildExpensePaymentPill(String title, String value) {
    final isSelected = _expensePaymentMethod == value;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _expensePaymentMethod = value),
        borderRadius: BorderRadius.circular(10),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: isSelected ? AppColors.primaryDark : Colors.white,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: isSelected ? AppColors.primaryDark : AppColors.cardBorder,
            ),
          ),
          alignment: Alignment.center,
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
              color: isSelected ? Colors.white : AppColors.textSecondary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogSubTab(String title, int count, int index) {
    final isSelected = _logSubTab == index;
    return InkWell(
      onTap: () => setState(() => _logSubTab = index),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
        child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
                  color: isSelected
                      ? AppColors.primaryDark
                      : AppColors.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: isSelected
                      ? AppColors.badgeGreenBg
                      : AppColors.background,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  count.toString(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: isSelected
                        ? AppColors.badgeGreenText
                        : AppColors.textMuted,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (isSelected)
            Container(height: 2, width: 40, color: AppColors.primaryDark),
        ],
      ),
      ),
    );
  }

  Widget _buildSaleListItem(SaleModel sale, UserProfile user) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border:
            Border(bottom: BorderSide(color: AppColors.cardBorder, width: 0.8)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(
            DateFormat('h:mm a').format(sale.saleDate),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(width: 10),
          // SI or NSI Badge
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
            decoration: BoxDecoration(
              color: AppColors.accentMint,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              sale.invoiceType,
              style: const TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      sale.invoiceNo,
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: sale.isVoided
                            ? AppColors.dangerBg
                            : AppColors.successBg,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        sale.isVoided ? 'Voided' : 'Active',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: sale.isVoided
                              ? AppColors.dangerText
                              : AppColors.successText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  sale.items.isNotEmpty
                      ? '${sale.items.first.riceVarietyCode} ${sale.items.first.riceVarietyName} · ${sale.items.first.totalKg} kg'
                      : 'Rice sale',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textSecondary),
                ),
                Text(
                  sale.paymentMethod.toUpperCase(),
                  style:
                      const TextStyle(fontSize: 10, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                CurrencyFormatter.format(sale.totalAmount),
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  decoration: sale.isVoided ? TextDecoration.lineThrough : null,
                  color: sale.isVoided
                      ? AppColors.textMuted
                      : AppColors.textPrimary,
                ),
              ),
              if (user.canVoidTransactions && !sale.isVoided)
                InkWell(
                  onTap: () => _showVoidDialog(sale),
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
  }

  Widget _buildExpenseListItem(ExpenseModel exp, UserProfile user) {
    final canVoidExpense = user.canVoidTransactions &&
        !exp.isVoided &&
        exp.category.toUpperCase() != 'COGS';
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: const BoxDecoration(
        border:
            Border(bottom: BorderSide(color: AppColors.cardBorder, width: 0.8)),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: exp.isVoided ? AppColors.background : AppColors.dangerBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(Icons.arrow_downward_rounded,
                size: 16,
                color:
                    exp.isVoided ? AppColors.textMuted : AppColors.dangerText),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        exp.description,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          decoration:
                              exp.isVoided ? TextDecoration.lineThrough : null,
                          color: exp.isVoided
                              ? AppColors.textMuted
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    if (exp.isVoided) ...[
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
                  '${exp.invoiceNo} · ${exp.category}',
                  style:
                      const TextStyle(fontSize: 11, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                '-${CurrencyFormatter.format(exp.amount)}',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  decoration: exp.isVoided ? TextDecoration.lineThrough : null,
                  color:
                      exp.isVoided ? AppColors.textMuted : AppColors.dangerText,
                ),
              ),
              if (canVoidExpense)
                InkWell(
                  onTap: () => _showVoidExpenseDialog(exp),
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
  }
}

class _AllTransactionsScreen extends ConsumerStatefulWidget {
  final int initialTab;
  final void Function(SaleModel sale) onVoidSale;
  final void Function(ExpenseModel exp) onVoidExpense;

  const _AllTransactionsScreen({
    required this.initialTab,
    required this.onVoidSale,
    required this.onVoidExpense,
  });

  @override
  ConsumerState<_AllTransactionsScreen> createState() =>
      _AllTransactionsScreenState();
}

class _AllTransactionsScreenState
    extends ConsumerState<_AllTransactionsScreen> {
  late int _tabIndex;
  String _searchQuery = '';
  String _statusFilter = 'All status';

  @override
  void initState() {
    super.initState();
    _tabIndex = widget.initialTab;
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final sales = ref.watch(salesProvider);
    final expenses = ref.watch(expensesProvider);

    final filteredSales = sales.where((s) {
      final itemsText = s.items
          .map((i) => '${i.riceVarietyName} ${i.qtyInput} ${i.unit}')
          .join(' ')
          .toLowerCase();
      final clientText = (s.consignmentClientName ?? 'Walk-in').toLowerCase();
      final q = _searchQuery.toLowerCase();
      final matchesSearch = q.isEmpty ||
          s.invoiceNo.toLowerCase().contains(q) ||
          itemsText.contains(q) ||
          clientText.contains(q);
      final matchesStatus = _statusFilter == 'All status' ||
          (_statusFilter == 'Active' && !s.isVoided) ||
          (_statusFilter == 'Voided' && s.isVoided);
      return matchesSearch && matchesStatus;
    }).toList();

    final filteredExpenses = expenses.where((e) {
      return _searchQuery.isEmpty ||
          e.description.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.invoiceNo.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          e.category.toLowerCase().contains(_searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'All Transactions',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                Row(
                  children: [
                    _buildTabChip('Sales (${sales.length})', 0),
                    const SizedBox(width: 8),
                    _buildTabChip('Expenses (${expenses.length})', 1),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        onChanged: (val) => setState(() => _searchQuery = val),
                        decoration: InputDecoration(
                          hintText: _tabIndex == 0
                              ? 'Search invoice, item, or customer'
                              : 'Search description, invoice, or category',
                          prefixIcon: const Icon(Icons.search,
                              size: 20, color: AppColors.textMuted),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 10),
                        ),
                      ),
                    ),
                    if (_tabIndex == 0) ...[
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
                            value: _statusFilter,
                            style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textPrimary,
                                fontWeight: FontWeight.w600),
                            items: const [
                              DropdownMenuItem(
                                  value: 'All status',
                                  child: Text('All status')),
                              DropdownMenuItem(
                                  value: 'Active', child: Text('Active')),
                              DropdownMenuItem(
                                  value: 'Voided', child: Text('Voided')),
                            ],
                            onChanged: (val) =>
                                setState(() => _statusFilter = val!),
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: _tabIndex == 0
                ? (filteredSales.isEmpty
                    ? const Center(
                        child: Text('No matching sales found.',
                            style: TextStyle(color: AppColors.textMuted)),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredSales.length,
                        itemBuilder: (ctx, idx) {
                          final sale = filteredSales[idx];
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: sale.isVoided
                                        ? AppColors.dangerBg
                                        : AppColors.accentMint,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                    sale.isVoided
                                        ? Icons.block_rounded
                                        : Icons.receipt_long_rounded,
                                    size: 16,
                                    color: sale.isVoided
                                        ? AppColors.dangerText
                                        : AppColors.primaryDark,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        sale.items.isNotEmpty
                                            ? sale.items
                                                .map((i) =>
                                                    '${i.riceVarietyName} (${i.qtyInput} ${i.unit})')
                                                .join(', ')
                                            : sale.invoiceNo,
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          decoration: sale.isVoided
                                              ? TextDecoration.lineThrough
                                              : null,
                                        ),
                                      ),
                                      Text(
                                        '${sale.invoiceNo} · ${sale.consignmentClientName ?? 'Walk-in'} · ${DateFormat('MMM dd, h:mm a').format(sale.saleDate)}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      CurrencyFormatter.format(
                                          sale.totalAmount),
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        decoration: sale.isVoided
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: sale.isVoided
                                            ? AppColors.textMuted
                                            : AppColors.textPrimary,
                                      ),
                                    ),
                                    if (user.canVoidTransactions &&
                                        !sale.isVoided)
                                      InkWell(
                                        onTap: () => widget.onVoidSale(sale),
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
                        },
                      ))
                : (filteredExpenses.isEmpty
                    ? const Center(
                        child: Text('No matching expenses found.',
                            style: TextStyle(color: AppColors.textMuted)),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredExpenses.length,
                        itemBuilder: (ctx, idx) {
                          final exp = filteredExpenses[idx];
                          final canVoidExpense = user.canVoidTransactions &&
                              !exp.isVoided &&
                              exp.category.toUpperCase() != 'COGS';
                          return Container(
                            margin: const EdgeInsets.only(bottom: 10),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: exp.isVoided
                                        ? AppColors.background
                                        : AppColors.dangerBg,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Icon(
                                      Icons.arrow_downward_rounded,
                                      size: 16,
                                      color: exp.isVoided
                                          ? AppColors.textMuted
                                          : AppColors.dangerText),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Flexible(
                                            child: Text(
                                              exp.description,
                                              style: TextStyle(
                                                fontSize: 13,
                                                fontWeight: FontWeight.w700,
                                                decoration: exp.isVoided
                                                    ? TextDecoration.lineThrough
                                                    : null,
                                                color: exp.isVoided
                                                    ? AppColors.textMuted
                                                    : AppColors.textPrimary,
                                              ),
                                            ),
                                          ),
                                          if (exp.isVoided) ...[
                                            const SizedBox(width: 6),
                                            Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 2),
                                              decoration: BoxDecoration(
                                                color: AppColors.redBg,
                                                borderRadius:
                                                    BorderRadius.circular(20),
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
                                        '${exp.invoiceNo} · ${exp.category} · ${DateFormat('MMM dd, h:mm a').format(exp.expenseDate)}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.textMuted),
                                      ),
                                    ],
                                  ),
                                ),
                                Column(
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    Text(
                                      '-${CurrencyFormatter.format(exp.amount)}',
                                      style: TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        decoration: exp.isVoided
                                            ? TextDecoration.lineThrough
                                            : null,
                                        color: exp.isVoided
                                            ? AppColors.textMuted
                                            : AppColors.dangerText,
                                      ),
                                    ),
                                    if (canVoidExpense)
                                      InkWell(
                                        onTap: () => widget.onVoidExpense(exp),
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
                        },
                      )),
          ),
        ],
      ),
    );
  }

  Widget _buildTabChip(String label, int index) {
    final isSelected = _tabIndex == index;
    return ChoiceChip(
      label: Text(
        label,
        style: TextStyle(
          fontWeight: FontWeight.w700,
          fontSize: 12,
          color: isSelected ? Colors.white : AppColors.textPrimary,
        ),
      ),
      selected: isSelected,
      selectedColor: AppColors.primaryDark,
      backgroundColor: Colors.white,
      onSelected: (_) => setState(() => _tabIndex = index),
    );
  }
}
