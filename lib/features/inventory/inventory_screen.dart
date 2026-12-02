// ignore_for_file: prefer_const_constructors, use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/fifo_insights.dart';
import '../../core/utils/input_validator.dart';
import '../../models/user_profile.dart';
import '../../models/rice_variety.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_header.dart';

class InventoryScreen extends ConsumerStatefulWidget {
  const InventoryScreen({super.key});

  @override
  ConsumerState<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends ConsumerState<InventoryScreen> {
  int _selectedTab = 0; // 0: Products, 1: Price Guide
  String _searchQuery = '';

  void _showAddProductModal() {
    final codeController = TextEditingController();
    final nameController = TextEditingController();
    final sackWeightController = TextEditingController(text: '25');
    final retailKgController = TextEditingController();
    final retailSackController = TextEditingController();
    final wholesaleSackController = TextEditingController();
    final orderingPointController = TextEditingController(text: '100');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        String? errorText;
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Add Rice Product',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Code',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: codeController,
                                textCapitalization:
                                    TextCapitalization.characters,
                                decoration:
                                    const InputDecoration(hintText: 'e.g. SIN'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Variety Name',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: nameController,
                                decoration: const InputDecoration(
                                    hintText: 'e.g. Sinandomeng'),
                              ),
                            ],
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
                              const Text('Sack Weight (kg)',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: sackWeightController,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(suffixText: 'kg'),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Ordering Point (kg)',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: orderingPointController,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(suffixText: 'kg'),
                              ),
                            ],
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
                              const Text('Retail / kg',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: retailKgController,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(prefixText: '₱ '),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Retail / sack',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: retailSackController,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(prefixText: '₱ '),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Wholesale / sack',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: wholesaleSackController,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(prefixText: '₱ '),
                    ),
                    if (errorText != null) ...[
                      const SizedBox(height: 10),
                      Text(
                        errorText!,
                        style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.dangerText,
                            fontWeight: FontWeight.w600),
                      ),
                    ],
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        final code = codeController.text.trim();
                        final name = nameController.text.trim();
                        final validationErr = InputValidator.validateCode(
                              code,
                              fieldName: 'Rice code',
                              minLength: 2,
                              maxLength: 12,
                            ) ??
                            InputValidator.validateName(
                              name,
                              fieldName: 'Rice variety name',
                            ) ??
                            InputValidator.validatePositiveNumber(
                              sackWeightController.text,
                              fieldName: 'Sack weight (kg)',
                            ) ??
                            InputValidator.validatePositiveNumber(
                              retailKgController.text,
                              fieldName: 'Retail price per kg',
                            ) ??
                            InputValidator.validatePositiveNumber(
                              wholesaleSackController.text,
                              fieldName: 'Wholesale sack price',
                            ) ??
                            (retailSackController.text.trim().isNotEmpty
                                ? InputValidator.validatePositiveNumber(
                                    retailSackController.text,
                                    fieldName: 'Retail sack price',
                                  )
                                : null) ??
                            InputValidator.validateNonNegativeNumber(
                              orderingPointController.text,
                              fieldName: 'Ordering point (kg)',
                              required: false,
                            );

                        if (validationErr != null) {
                          setModalState(() {
                            errorText = validationErr;
                          });
                          return;
                        }

                        final sackWt =
                            double.parse(sackWeightController.text.trim());
                        final retailKg =
                            double.parse(retailKgController.text.trim());
                        final wholesaleSack =
                            double.parse(wholesaleSackController.text.trim());
                        final retailSack =
                            double.tryParse(retailSackController.text.trim()) ??
                                (retailKg * sackWt);
                        final orderingPt = double.tryParse(
                                orderingPointController.text.trim()) ??
                            100;

                        Navigator.pop(ctx);
                        try {
                          await ref.read(ejblRepoProvider).addRiceVariety(
                                code: code,
                                name: name,
                                sackWeightKg: sackWt,
                                retailKgPrice: retailKg,
                                retailSackPrice: retailSack,
                                wholesaleSackPrice: wholesaleSack,
                                orderingPointKg: orderingPt,
                              );
                          ref.read(appDataNotifierProvider.notifier).refresh();
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content:
                                    Text('Added $name ($code) to inventory.'),
                                backgroundColor: AppColors.primaryDark,
                              ),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Error adding product: $e'),
                                backgroundColor: AppColors.dangerText,
                              ),
                            );
                          }
                        }
                      },
                      child: const Text('Save Rice Product'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showReceiveStockModal(List<RiceVariety> varieties) {
    if (varieties.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No rice varieties available.')),
      );
      return;
    }
    String selectedRiceId = varieties.first.id;
    final qtyController = TextEditingController(text: '50');
    final costController = TextEditingController(text: '44.00');
    final supplierController =
        TextEditingController(text: 'Central Luzon Grains Trading');
    String paymentMethod = 'cash';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final qty = double.tryParse(qtyController.text) ?? 0.0;
            final cost = double.tryParse(costController.text) ?? 0.0;
            final totalCost = qty * cost;

            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Receive Rice Stock',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(ctx),
                        ),
                      ],
                    ),
                    const Text(
                      'Adds a new FIFO batch with unit acquisition cost (puhunan/kg) and auto-creates a COGS expense record.',
                      style: TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                    const SizedBox(height: 16),
                    const Text('Rice Variety',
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
                          value: selectedRiceId,
                          isExpanded: true,
                          items: varieties.map((r) {
                            return DropdownMenuItem(
                                value: r.id,
                                child: Text('${r.code} - ${r.name}'));
                          }).toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setModalState(() => selectedRiceId = val);
                            }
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
                              const Text('Quantity (kg)',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: qtyController,
                                keyboardType: TextInputType.number,
                                decoration:
                                    const InputDecoration(hintText: 'e.g. 50'),
                                onChanged: (_) => setModalState(() {}),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Puhunan / kg',
                                  style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              const SizedBox(height: 6),
                              TextField(
                                controller: costController,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                    prefixText: '₱ ', hintText: 'e.g. 44.00'),
                                onChanged: (_) => setModalState(() {}),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    const Text('Supplier',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: supplierController,
                      decoration:
                          const InputDecoration(hintText: 'Supplier Name'),
                    ),
                    const SizedBox(height: 12),
                    const Text('Payment Method',
                        style: TextStyle(
                            fontSize: 12, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        _buildModalPill('Cash', 'cash', paymentMethod,
                            (v) => setModalState(() => paymentMethod = v)),
                        const SizedBox(width: 8),
                        _buildModalPill('Bank/GCash', 'bank', paymentMethod,
                            (v) => setModalState(() => paymentMethod = v)),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('Total Restock COGS:',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                          Text(
                            CurrencyFormatter.format(totalCost),
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.primaryDark),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () async {
                        final validationErr =
                            InputValidator.validatePositiveNumber(
                                  qtyController.text,
                                  fieldName: 'Quantity (kg)',
                                ) ??
                                InputValidator.validatePositiveNumber(
                                  costController.text,
                                  fieldName: 'Unit cost (puhunan/kg)',
                                ) ??
                                InputValidator.validateName(
                                  supplierController.text,
                                  fieldName: 'Supplier name',
                                );
                        if (validationErr != null) {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text(validationErr),
                              backgroundColor: AppColors.dangerText,
                            ),
                          );
                          return;
                        }
                        Navigator.pop(ctx);
                        final repo = ref.read(ejblRepoProvider);
                        try {
                          await repo.receiveStock(
                            riceVarietyId: selectedRiceId,
                            initialKg: qty,
                            unitCostPerKg: cost,
                            supplierName: supplierController.text.trim(),
                            paymentMethod: paymentMethod,
                          );
                          ref.read(appDataNotifierProvider.notifier).refresh();
                          if (!mounted) return;
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'Stock received! FIFO batch created and COGS expense recorded.'),
                              backgroundColor: AppColors.primaryDark,
                            ),
                          );
                        } catch (e) {
                          if (!mounted) return;
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            SnackBar(
                              content: Text('Error receiving stock: $e'),
                              backgroundColor: AppColors.dangerText,
                            ),
                          );
                        }
                      },
                      child: const Text('Confirm Restock & Auto COGS'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildModalPill(
      String label, String val, String current, Function(String) onSelect) {
    final isSelected = val == current;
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
            label,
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

  void _showFifoBatchesSheet(RiceVariety rice) {
    final repo = ref.read(ejblRepoProvider);
    final batches = repo.getStockBatches(rice.id);

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'FIFO Batches · ${rice.name}',
                      style: const TextStyle(
                          fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(ctx),
                    ),
                  ],
                ),
                Text(
                  'Sales deduct sequentially from the oldest batch first.',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textSecondary),
                ),
                const SizedBox(height: 16),
                if (batches.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 24),
                    child: Center(
                        child: Text('No active batches for this variety.')),
                  )
                else
                  ...batches.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final batch = entry.value;
                    final ageDays = DateTime.now()
                        .difference(batch.receivedDate)
                        .inDays
                        .clamp(0, 9999);
                    final ageTier = classifyBatchAge(ageDays);
                    return Container(
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.cardBorder),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: idx == 0
                                  ? AppColors.primaryDark
                                  : AppColors.textMuted,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              idx == 0 ? '1st OUT' : '#${idx + 1}',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  batch.batchNo,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold),
                                ),
                                Text(
                                  'Received: ${DateFormat('MMM dd, yyyy').format(batch.receivedDate)} · ${batchAgeLabel(ageDays)}',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: ageTier == BatchAgeTier.prioritySell
                                        ? AppColors.dangerText
                                        : ageTier == BatchAgeTier.aging
                                            ? AppColors.warningText
                                            : AppColors.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '${batch.remainingKg} kg left',
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w700),
                              ),
                              Text(
                                'Cost: ${CurrencyFormatter.format(batch.unitCostPerKg)}/kg',
                                style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.primaryDark,
                                    fontWeight: FontWeight.w600),
                              ),
                            ],
                          ),
                        ],
                      ),
                    );
                  }),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(currentUserProvider);
    final riceVarieties = ref.watch(riceVarietiesProvider);
    final lowStock = ref.watch(lowStockVarietiesProvider);
    final varietyInsights = ref.watch(varietyInsightsMapProvider);
    final storeInsight = ref.watch(storeProfitInsightProvider);

    final filteredProducts = riceVarieties.where((r) {
      return r.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
          r.code.toLowerCase().contains(_searchQuery.toLowerCase());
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
              'FIFO INVENTORY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Stock overview',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Live stock levels and price guides across all rice varieties.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),

            // Top action buttons (Manager & Admin only!)
            if (user.canReceiveStock) ...[
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _showAddProductModal,
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        side: const BorderSide(color: AppColors.cardBorder),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.add,
                              size: 16, color: AppColors.textPrimary),
                          SizedBox(width: 6),
                          Text('Add product',
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary)),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => _showReceiveStockModal(riceVarieties),
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        backgroundColor: AppColors.primaryDark,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: const [
                          Icon(Icons.system_update_alt_rounded, size: 16),
                          SizedBox(width: 6),
                          Text('Receive stock',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.w700)),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
            ],

            // Tabs: Products | Price Guide
            Row(
              children: [
                _buildSubTab('Products', 0),
                const SizedBox(width: 20),
                _buildSubTab('Price Guide', 1),
              ],
            ),
            const Divider(height: 16),

            // Search bar
            TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: const InputDecoration(
                hintText: 'Search products',
                prefixIcon:
                    Icon(Icons.search, size: 20, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 14),

            // Low Stock Alert Banner (Shown in screenshot)
            if (lowStock.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.warningBg,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.warningBorder),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: AppColors.warningText, size: 22),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${lowStock.length} ${lowStock.length == 1 ? 'variety is' : 'varieties are'} running low',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w800,
                              color: AppColors.warningText,
                            ),
                          ),
                          Text(
                            '${lowStock.first.name} is below its ${lowStock.first.orderingPointKg.toInt()} kg ordering point.',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.warningText),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // Aging & Margin Alert Banner (FIFO Rotation & Puhunan Guard)
            if (storeInsight.agingVarieties.isNotEmpty ||
                (user.canReceiveStock &&
                    storeInsight.lowMarginVarieties.isNotEmpty))
              Container(
                margin: const EdgeInsets.only(bottom: 16),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: storeInsight.lowMarginVarieties.isNotEmpty &&
                          user.canReceiveStock
                      ? AppColors.dangerBg
                      : AppColors.accentMint,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: storeInsight.lowMarginVarieties.isNotEmpty &&
                            user.canReceiveStock
                        ? AppColors.dangerText.withValues(alpha: 0.25)
                        : AppColors.cardBorder,
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.insights_rounded,
                      size: 20,
                      color: storeInsight.lowMarginVarieties.isNotEmpty &&
                              user.canReceiveStock
                          ? AppColors.dangerText
                          : AppColors.primaryDark,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (storeInsight.agingVarieties.isNotEmpty)
                            Text(
                              'Batch rotation: ${storeInsight.agingVarieties.length} ${storeInsight.agingVarieties.length == 1 ? 'variety has' : 'varieties have'} stock aged 15+ days (oldest: ${storeInsight.agingVarieties.first.name}, ${storeInsight.agingVarieties.first.oldestBatchAgeDays}d).',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          if (user.canReceiveStock &&
                              storeInsight.lowMarginVarieties.isNotEmpty) ...[
                            if (storeInsight.agingVarieties.isNotEmpty)
                              const SizedBox(height: 4),
                            Text(
                              'Margin protector: ${storeInsight.lowMarginVarieties.first.name} margin is ${storeInsight.lowMarginVarieties.first.retailMarginPct?.toStringAsFixed(1)}% vs latest puhunan (suggest ${CurrencyFormatter.format(storeInsight.lowMarginVarieties.first.suggestedRetailKgPrice ?? 0)}/kg).',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: AppColors.dangerText,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            // PRODUCT LIST OR PRICE GUIDE
            if (_selectedTab == 0) ...[
              ...filteredProducts.map((rice) => _buildProductCard(
                    rice,
                    varietyInsights[rice.id],
                    user,
                  )),
            ] else ...[
              _buildPriceGuideView(riceVarieties, user),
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
            Container(height: 2, width: 44, color: AppColors.primaryDark),
        ],
      ),
    );
  }

  Widget _buildProductCard(
    RiceVariety rice,
    VarietyInsight? insight,
    UserProfile user,
  ) {
    const maxRef = 200.0;
    final progress = (rice.currentStockKg / maxRef).clamp(0.05, 1.0);
    final ageDays = insight?.oldestBatchAgeDays;
    final ageTier = insight?.ageTier;

    return Container(
      margin: const EdgeInsets.only(bottom: 14),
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
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.accentMint,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(Icons.spa_rounded,
                        color: AppColors.primaryDark, size: 20),
                  ),
                  const SizedBox(width: 10),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rice.code,
                        style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted),
                      ),
                      Text(
                        rice.name,
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary),
                      ),
                    ],
                  ),
                ],
              ),
              Wrap(
                spacing: 6,
                children: [
                  if (ageDays != null && ageTier != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: ageTier == BatchAgeTier.prioritySell
                            ? AppColors.dangerBg
                            : ageTier == BatchAgeTier.aging
                                ? AppColors.warningBg
                                : AppColors.accentMint,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        batchAgeLabel(ageDays),
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: ageTier == BatchAgeTier.prioritySell
                              ? AppColors.dangerText
                              : ageTier == BatchAgeTier.aging
                                  ? AppColors.warningText
                                  : AppColors.primaryDark,
                        ),
                      ),
                    ),
                  if (rice.isLowStock)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 3),
                      decoration: BoxDecoration(
                        color: AppColors.warningBg,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.warningBorder),
                      ),
                      child: const Text(
                        'Reorder soon',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.warningText),
                      ),
                    ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 14),

          // Stock numbers
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                rice.currentStockKg.toInt().toString(),
                style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.w900,
                    color: AppColors.textPrimary),
              ),
              const SizedBox(width: 6),
              const Text(
                'kg on hand',
                style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textMuted,
                    fontWeight: FontWeight.w500),
              ),
            ],
          ),
          Text(
            CurrencyFormatter.formatSacks(rice.currentStockKg),
            style: const TextStyle(fontSize: 11, color: AppColors.textMuted),
          ),
          const SizedBox(height: 10),

          // Stock bar
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 5,
              backgroundColor: AppColors.background,
              color: rice.isLowStock ? Colors.amber : AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 14),

          // Pricing row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('RETAIL / KG',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.format(rice.retailKgPrice),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('WHOLESALE / SACK',
                      style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textMuted)),
                  const SizedBox(height: 2),
                  Text(
                    CurrencyFormatter.format(rice.wholesaleSackPrice),
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.w800),
                  ),
                ],
              ),
            ],
          ),
          if (insight != null &&
              (insight.estimatedDaysLeft != null ||
                  (user.canReceiveStock &&
                      insight.latestUnitCostPerKg != null))) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: (user.canReceiveStock && insight.isLowMargin)
                    ? AppColors.dangerBg
                    : AppColors.background,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: (user.canReceiveStock && insight.isLowMargin)
                      ? AppColors.dangerText.withValues(alpha: 0.2)
                      : AppColors.cardBorder,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (insight.estimatedDaysLeft != null)
                    Text(
                      insight.suggestedRestockSacks > 0
                          ? 'Forecast: ~${insight.estimatedDaysLeft!.toStringAsFixed(1)} days left · Restock ~${insight.suggestedRestockSacks} sacks'
                          : 'Forecast: ~${insight.estimatedDaysLeft!.toStringAsFixed(1)} days of stock at ${insight.avgDailyKgSold.toStringAsFixed(1)} kg/day',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: insight.estimatedDaysLeft! < 7.0
                            ? AppColors.warningText
                            : AppColors.textSecondary,
                      ),
                    ),
                  if (user.canReceiveStock &&
                      insight.latestUnitCostPerKg != null) ...[
                    if (insight.estimatedDaysLeft != null)
                      const SizedBox(height: 2),
                    Text(
                      insight.isLowMargin
                          ? 'Puhunan ${CurrencyFormatter.format(insight.latestUnitCostPerKg!)}/kg · Margin ${insight.retailMarginPct!.toStringAsFixed(1)}% · Suggest ${CurrencyFormatter.format(insight.suggestedRetailKgPrice ?? rice.retailKgPrice)}/kg'
                          : insight.costDeltaPerKg != null &&
                                  insight.costDeltaPerKg != 0
                              ? 'Puhunan ${CurrencyFormatter.format(insight.latestUnitCostPerKg!)}/kg (${insight.costDeltaPerKg! > 0 ? '+' : ''}${CurrencyFormatter.format(insight.costDeltaPerKg!)}) · Margin ${insight.retailMarginPct!.toStringAsFixed(1)}%'
                              : 'Puhunan ${CurrencyFormatter.format(insight.latestUnitCostPerKg!)}/kg · Margin ${insight.retailMarginPct!.toStringAsFixed(1)}%',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: insight.isLowMargin
                            ? AppColors.dangerText
                            : AppColors.primaryDark,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),

          // View FIFO batches link
          InkWell(
            onTap: () => _showFifoBatchesSheet(rice),
            child: Row(
              children: const [
                Text(
                  'View FIFO batches',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primaryDark),
                ),
                SizedBox(width: 4),
                Icon(Icons.chevron_right,
                    size: 16, color: AppColors.primaryDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _showEditPriceDialog(RiceVariety rice) {
    final retailKgCtrl =
        TextEditingController(text: rice.retailKgPrice.toStringAsFixed(2));
    final wholesaleSackCtrl =
        TextEditingController(text: rice.wholesaleSackPrice.toStringAsFixed(2));
    final orderingPtCtrl =
        TextEditingController(text: rice.orderingPointKg.toStringAsFixed(0));

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Edit Price · ${rice.code}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: retailKgCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Retail Price / kg',
                prefixText: '₱ ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: wholesaleSackCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Wholesale Price / sack',
                prefixText: '₱ ',
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: orderingPtCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Ordering Point (kg)',
              ),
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
              final validationErr = InputValidator.validatePositiveNumber(
                    retailKgCtrl.text,
                    fieldName: 'Retail price per kg',
                  ) ??
                  InputValidator.validatePositiveNumber(
                    wholesaleSackCtrl.text,
                    fieldName: 'Wholesale price per sack',
                  ) ??
                  InputValidator.validateNonNegativeNumber(
                    orderingPtCtrl.text,
                    fieldName: 'Ordering point (kg)',
                    required: true,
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
              final rKg = double.parse(retailKgCtrl.text.trim());
              final wSack = double.parse(wholesaleSackCtrl.text.trim());
              final ordPt = double.parse(orderingPtCtrl.text.trim());
              Navigator.pop(ctx);
              try {
                await ref.read(ejblRepoProvider).updateRicePrices(
                      riceVarietyId: rice.id,
                      retailKgPrice: rKg,
                      wholesaleSackPrice: wSack,
                      orderingPointKg: ordPt,
                    );
                ref.read(appDataNotifierProvider.notifier).refresh();
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('Updated price guide for ${rice.code}.'),
                    backgroundColor: AppColors.primaryDark,
                  ),
                );
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text('Error updating prices: $e')),
                );
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget _buildPriceGuideView(List<RiceVariety> varieties, UserProfile user) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.cardBorder),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: const [
                Text('Rice Code / Variety',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted)),
                Text('Retail (kg) / Sack',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: AppColors.textMuted)),
              ],
            ),
          ),
          const Divider(height: 1),
          ...varieties.map((r) {
            return ListTile(
              onTap: user.canOverridePrice
                  ? () => _showEditPriceDialog(r)
                  : null,
              title: Text('${r.code} - ${r.name}',
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700)),
              subtitle: Text('Ordering Point: ${r.orderingPointKg.toInt()} kg',
                  style: const TextStyle(
                      fontSize: 12, color: AppColors.textMuted)),
              trailing: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text('${CurrencyFormatter.format(r.retailKgPrice)} / kg',
                      style: const TextStyle(
                          fontSize: 13, fontWeight: FontWeight.w700)),
                  Text(
                      '${CurrencyFormatter.format(r.wholesaleSackPrice)} / sack',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.textMuted)),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}
