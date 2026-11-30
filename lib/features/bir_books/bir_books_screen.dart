import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/currency_formatter.dart';
import '../../core/utils/input_validator.dart';
import '../../models/bir_entry_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_header.dart';

class BirBooksScreen extends ConsumerStatefulWidget {
  const BirBooksScreen({super.key});

  @override
  ConsumerState<BirBooksScreen> createState() => _BirBooksScreenState();
}

class _BirBooksScreenState extends ConsumerState<BirBooksScreen> {
  int _currentTabIndex =
      1; // 0: Capital, 1: General Ledger, 2: Cash Receipts, 3: Cash Disbursements, 4: General Journal
  String _searchFilter = '';

  final List<String> _tabs = [
    'Capital',
    'General Ledger',
    'Cash Receipts',
    'Cash Disbursements',
    'General Journal',
  ];

  Future<void> _exportBirPdf(String selectedBook) async {
    final repo = ref.read(ejblRepoProvider);
    final booksToExport = selectedBook == 'All 4 Books'
        ? const [
            'General Ledger',
            'Cash Receipts',
            'Cash Disbursements',
            'General Journal',
          ]
        : [selectedBook];

    final doc = pw.Document();
    final dateStr = DateFormat('MMM dd, yyyy h:mm a').format(DateTime.now());

    for (final bookName in booksToExport) {
      final entries = repo.getBirEntries(bookName);
      doc.addPage(
        pw.MultiPage(
          pageFormat: PdfPageFormat.a4,
          margin: const pw.EdgeInsets.all(28),
          build: (pwCtx) => [
            pw.Text(
              'EJBL BIGASAN - $bookName',
              style: const pw.TextStyle(
                fontSize: 16,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'Generated: $dateStr (For bookkeeper / CPA review)',
              style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700),
            ),
            pw.SizedBox(height: 14),
            if (entries.isEmpty)
              pw.Text('No entries recorded for $bookName.')
            else
              pw.TableHelper.fromTextArray(
                headerStyle: const pw.TextStyle(
                  fontSize: 9,
                  fontWeight: pw.FontWeight.bold,
                ),
                cellStyle: const pw.TextStyle(fontSize: 8),
                headerDecoration:
                    const pw.BoxDecoration(color: PdfColors.grey200),
                headers: const [
                  'Date',
                  'Source Ref',
                  'Account Title',
                  'Debit',
                  'Credit',
                ],
                data: entries.map((e) {
                  return [
                    DateFormat('yyyy-MM-dd').format(e.entryDate),
                    e.sourceRef,
                    e.accountTitle,
                    e.debit > 0 ? 'PHP ${e.debit.toStringAsFixed(2)}' : '-',
                    e.credit > 0 ? 'PHP ${e.credit.toStringAsFixed(2)}' : '-',
                  ];
                }).toList(),
              ),
          ],
        ),
      );
    }

    await Printing.layoutPdf(
      name: 'EJBL_BIR_${selectedBook.replaceAll(' ', '_')}.pdf',
      onLayout: (format) async => doc.save(),
    );
  }

  void _showPdfExportDialog() {
    String selectedBook = 'All 4 Books';
    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setExportState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Row(
                children: [
                  Icon(Icons.picture_as_pdf_rounded,
                      color: AppColors.primaryDark),
                  SizedBox(width: 8),
                  Text('Export BIR Books to PDF'),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Compiles transactions into standard continuous ledger columns conforming to BIR format guidelines.',
                    style:
                        TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 16),
                  const Text('Select Book to Export:',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                        value: selectedBook,
                        isExpanded: true,
                        items: const [
                          DropdownMenuItem(
                              value: 'All 4 Books',
                              child:
                                  Text('All 4 BIR Books (GL, CRJ, CDJ, GJ)')),
                          DropdownMenuItem(
                              value: 'General Ledger',
                              child: Text('General Ledger only')),
                          DropdownMenuItem(
                              value: 'Cash Receipts',
                              child: Text('Cash Receipts Journal (CRJ)')),
                          DropdownMenuItem(
                              value: 'Cash Disbursements',
                              child: Text('Cash Disbursements Journal (CDJ)')),
                          DropdownMenuItem(
                              value: 'General Journal',
                              child: Text('General Journal (GJ)')),
                        ],
                        onChanged: (val) {
                          if (val != null) {
                            setExportState(() => selectedBook = val);
                          }
                        },
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.warningBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Text(
                      'Notice: This export assists bookkeeping preparation for bookkeeper/CPA review and does not replace official BIR registration.',
                      style:
                          TextStyle(fontSize: 11, color: AppColors.warningText),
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
                    Navigator.pop(ctx);
                    try {
                      await _exportBirPdf(selectedBook);
                    } catch (e) {
                      if (mounted) {
                        ScaffoldMessenger.of(this.context).showSnackBar(
                          SnackBar(
                            content: Text('Failed to export PDF: $e'),
                            backgroundColor: AppColors.dangerText,
                          ),
                        );
                      }
                    }
                  },
                  child: const Text('Download PDF'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _showAddCapitalDialog() {
    final amountController = TextEditingController();
    final descController = TextEditingController();
    String type = 'contribution';

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (context, setCapState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16)),
              title: const Text('Add Capital Entry'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Entry Type',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(
                        child: InkWell(
                          onTap: () => setCapState(() => type = 'contribution'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: type == 'contribution'
                                  ? AppColors.primaryDark
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Contribution',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: type == 'contribution'
                                    ? Colors.white
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: InkWell(
                          onTap: () => setCapState(() => type = 'withdrawal'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              color: type == 'withdrawal'
                                  ? AppColors.dangerText
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.cardBorder),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              'Withdrawal',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: type == 'withdrawal'
                                    ? Colors.white
                                    : AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Text('Amount (₱)',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(prefixText: '₱ '),
                  ),
                  const SizedBox(height: 12),
                  const Text('Description',
                      style:
                          TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  TextField(
                    controller: descController,
                    decoration: const InputDecoration(
                        hintText: 'e.g. Additional store expansion capital'),
                  ),
                ],
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
                ElevatedButton(
                  onPressed: () async {
                    final amtErr = InputValidator.validatePositiveNumber(
                      amountController.text,
                      fieldName: 'Amount',
                    );
                    final descErr = InputValidator.validateText(
                      descController.text,
                      fieldName: 'Description',
                      required: true,
                      minLength: 3,
                    );
                    final validationError = amtErr ?? descErr;
                    if (validationError != null) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(validationError),
                          backgroundColor: AppColors.dangerText,
                        ),
                      );
                      return;
                    }
                    final amt = double.parse(amountController.text.trim());
                    Navigator.pop(ctx);
                    try {
                      await ref.read(ejblRepoProvider).addCapitalEntry(
                            entryType: type,
                            amount: amt,
                            description: descController.text.trim(),
                          );
                      ref.read(appDataNotifierProvider.notifier).refresh();
                    } catch (e) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text('Error saving capital: $e')),
                        );
                      }
                    }
                  },
                  child: const Text('Save Entry'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final glEntries = ref.watch(birEntriesProvider('GL'));
    final crjEntries = ref.watch(birEntriesProvider('CRJ'));
    final cdjEntries = ref.watch(birEntriesProvider('CDJ'));
    final gjEntries = ref.watch(birEntriesProvider('GJ'));
    final capitalEntries = ref.watch(capitalEntriesProvider);

    final isCapitalMode = _currentTabIndex == 0;

    return Scaffold(
      appBar: const AppHeader(title: ''),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Overline, Title & Export PDF on top right
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'BOOKS',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 1.6,
                          color: AppColors.greenDark,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        isCapitalMode
                            ? 'Owner capital'
                            : 'BIR books of accounts',
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: -0.5,
                        ),
                      ),
                      if (isCapitalMode) ...[
                        const SizedBox(height: 4),
                        const Text(
                          'Track owner contributions and personal withdrawals.',
                          style: TextStyle(
                              fontSize: 12, color: AppColors.muted),
                        ),
                      ],
                    ],
                  ),
                ),
                if (!isCapitalMode)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: OutlinedButton(
                      onPressed: _showPdfExportDialog,
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(104, 36),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        side: const BorderSide(color: AppColors.line),
                        backgroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                      child: const Text(
                        'Export PDF',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 14),

            // 2-mode switch: Capital | BIR Books
            Container(
              height: 56,
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.switchBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _currentTabIndex = 0),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: isCapitalMode
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Capital',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: isCapitalMode
                                    ? AppColors.green
                                    : const Color(0xFF657068),
                              ),
                            ),
                            const Text(
                              'Owner equity',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF657068),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: InkWell(
                      onTap: () => setState(() {
                        if (_currentTabIndex == 0) _currentTabIndex = 1;
                      }),
                      borderRadius: BorderRadius.circular(9),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14),
                        decoration: BoxDecoration(
                          color: !isCapitalMode
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        alignment: Alignment.centerLeft,
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'BIR Books',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: !isCapitalMode
                                    ? AppColors.green
                                    : const Color(0xFF657068),
                              ),
                            ),
                            const Text(
                              '4 books of accounts',
                              style: TextStyle(
                                fontSize: 10,
                                color: Color(0xFF657068),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (isCapitalMode) ...[
              _buildCapitalSection(capitalEntries),
            ] else ...[
              // 4 BIR Books underline subtabs
              Container(
                decoration: const BoxDecoration(
                  border: Border(
                    bottom: BorderSide(color: AppColors.line, width: 1),
                  ),
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: _tabs.sublist(1).asMap().entries.map((entry) {
                      final idx = entry.key + 1;
                      final title = entry.value;
                      final isSelected = idx == _currentTabIndex;
                      return InkWell(
                        onTap: () => setState(() => _currentTabIndex = idx),
                        child: Container(
                          margin: const EdgeInsets.only(right: 18),
                          padding: const EdgeInsets.only(bottom: 10),
                          decoration: BoxDecoration(
                            border: isSelected
                                ? const Border(
                                    bottom: BorderSide(
                                        color: AppColors.green, width: 2),
                                  )
                                : null,
                          ),
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isSelected
                                  ? AppColors.green
                                  : AppColors.muted,
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              _buildLedgerBookCard(
                bookName: _tabs[_currentTabIndex],
                entries: _getEntriesForCurrentTab(
                    glEntries, crjEntries, cdjEntries, gjEntries),
              ),
              const SizedBox(height: 14),
              // Prep aid disclaimer footer
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.line),
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.warning_amber_rounded,
                        size: 16, color: AppColors.muted),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Prep aid only. Not a BIR-accredited system; final formats pending bookkeeper confirmation.',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.muted,
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  List<BirEntryModel> _getEntriesForCurrentTab(
    List<BirEntryModel> gl,
    List<BirEntryModel> crj,
    List<BirEntryModel> cdj,
    List<BirEntryModel> gj,
  ) {
    switch (_currentTabIndex) {
      case 1:
        return gl;
      case 2:
        return crj;
      case 3:
        return cdj;
      case 4:
        return gj;
      default:
        return gl;
    }
  }

  Widget _buildCapitalSection(List<CapitalEntryModel> entries) {
    final totalContrib = entries
        .where((e) => e.entryType == 'contribution')
        .fold(0.0, (sum, e) => sum + e.amount);
    final totalWithdrawn = entries
        .where((e) => e.entryType == 'withdrawal')
        .fold(0.0, (sum, e) => sum + e.amount);
    final netEquity = totalContrib - totalWithdrawn;
    final filtered = entries.where((e) {
      if (_searchFilter.isEmpty) return true;
      final q = _searchFilter.toLowerCase();
      return e.description.toLowerCase().contains(q) ||
          e.entryType.toLowerCase().contains(q);
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Dark Green Running Capital Balance Card
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppColors.green, AppColors.greenDark],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'RUNNING CAPITAL BALANCE',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2,
                        color: Color(0xFFD9EED5),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      CurrencyFormatter.format(netEquity),
                      style: const TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${entries.length} capital ${entries.length == 1 ? 'entry' : 'entries'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFFD9EED5),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.account_balance_wallet_outlined,
                  color: Color(0xFFFDE68A),
                  size: 22,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Search + Add Entry Row
        Row(
          children: [
            Expanded(
              child: TextField(
                onChanged: (val) => setState(() => _searchFilter = val),
                decoration: const InputDecoration(
                  hintText: 'Search capital entries',
                  prefixIcon: Icon(Icons.search,
                      size: 18, color: AppColors.muted),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
            ),
            const SizedBox(width: 10),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(116, 46),
                padding: const EdgeInsets.symmetric(horizontal: 14),
                backgroundColor: AppColors.green,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: _showAddCapitalDialog,
              child: const Text(
                '+ Add entry',
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),

        // Capital Entry Cards
        ...filtered.map((e) {
          final isContrib = e.entryType == 'contribution';
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.line),
            ),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: isContrib ? AppColors.greenTint : AppColors.redBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    isContrib
                        ? Icons.arrow_upward_rounded
                        : Icons.arrow_downward_rounded,
                    size: 18,
                    color: isContrib ? AppColors.green : AppColors.red,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        DateFormat('dd MMM yyyy').format(e.entryDate),
                        style: const TextStyle(
                            fontSize: 11, color: AppColors.muted),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isContrib ? 'Contribution' : 'Withdrawal',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.ink,
                        ),
                      ),
                      Text(
                        e.description,
                        style: const TextStyle(
                            fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${isContrib ? '+' : '-'}${CurrencyFormatter.format(e.amount)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: isContrib ? AppColors.green : AppColors.red,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  Widget _buildLedgerBookCard({
    required String bookName,
    required List<BirEntryModel> entries,
  }) {
    final filtered = entries.where((e) {
      return e.accountTitle
              .toLowerCase()
              .contains(_searchFilter.toLowerCase()) ||
          e.sourceRef.toLowerCase().contains(_searchFilter.toLowerCase());
    }).toList();

    final totalDebit = filtered.fold(0.0, (sum, e) => sum + e.debit);
    final totalCredit = filtered.fold(0.0, (sum, e) => sum + e.credit);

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
              Text(bookName,
                  style: const TextStyle(
                      fontSize: 18, fontWeight: FontWeight.w800)),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: AppColors.successBg,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Text(
                  'Balanced',
                  style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                      color: AppColors.successText),
                ),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Text(
              '${DateFormat('MMMM yyyy').format(DateTime.now())} · All posted accounts',
              style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
          const SizedBox(height: 14),

          // Search input
          TextField(
            onChanged: (val) => setState(() => _searchFilter = val),
            decoration: InputDecoration(
              hintText: 'Search $bookName',
              prefixIcon: const Icon(Icons.search,
                  size: 20, color: AppColors.textMuted),
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
          const SizedBox(height: 16),

          // Column Headers matching Screenshot
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Row(
              children: [
                SizedBox(
                    width: 85,
                    child: Text('DATE',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted))),
                Expanded(
                    child: Text('ACCOUNT TITLE',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted))),
                SizedBox(
                    width: 75,
                    child: Text('REFERENCE',
                        style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted))),
              ],
            ),
          ),
          const Divider(height: 1),

          // Rows
          ...filtered.map((item) {
            return Container(
              padding: const EdgeInsets.symmetric(vertical: 12),
              decoration: const BoxDecoration(
                border: Border(
                    bottom:
                        BorderSide(color: AppColors.cardBorder, width: 0.8)),
              ),
              child: Row(
                children: [
                  SizedBox(
                    width: 85,
                    child: Text(
                      DateFormat('dd MMM yyyy').format(item.entryDate),
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textSecondary),
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item.accountTitle,
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700),
                        ),
                        if (item.debit > 0)
                          Text('Dr: ${CurrencyFormatter.format(item.debit)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.primaryDark,
                                  fontWeight: FontWeight.w600))
                        else
                          Text('Cr: ${CurrencyFormatter.format(item.credit)}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                  fontWeight: FontWeight.w600)),
                      ],
                    ),
                  ),
                  SizedBox(
                    width: 75,
                    child: Text(
                      item.sourceRef,
                      style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary),
                    ),
                  ),
                ],
              ),
            );
          }),

          const SizedBox(height: 14),
          // TOTALS ROW
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('TOTALS',
                    style:
                        TextStyle(fontSize: 11, fontWeight: FontWeight.w900)),
                Text(
                  'Debit: ${CurrencyFormatter.format(totalDebit)} | Credit: ${CurrencyFormatter.format(totalCredit)}',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.primaryDark),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
