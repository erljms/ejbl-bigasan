import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:printing/printing.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/input_validator.dart';
import '../../core/utils/store_backup_builder.dart';
import '../../models/login_audit_model.dart';
import '../../models/user_profile.dart';
import '../../models/void_audit_model.dart';
import '../../providers/app_providers.dart';
import '../../widgets/app_header.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  final VoidCallback onLogout;

  const ProfileScreen({
    super.key,
    required this.onLogout,
  });

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _notificationsEnabled = true;
  String? _editedName;
  String? _editedPhone;
  String? _editedAddress;

  void _showEditDetailsDialog(UserProfile user) {
    final nameController =
        TextEditingController(text: _editedName ?? user.fullName);
    final phoneController =
        TextEditingController(text: _editedPhone ?? user.phone);
    final addressController =
        TextEditingController(text: _editedAddress ?? user.storeAddress);

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Edit Personal Details',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: phoneController,
                decoration: const InputDecoration(labelText: 'Mobile Number'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: addressController,
                maxLines: 2,
                decoration: const InputDecoration(labelText: 'Store Address'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final validationErr = InputValidator.validateName(
                    nameController.text,
                    fieldName: 'Full name',
                  ) ??
                  InputValidator.validatePhone(
                    phoneController.text,
                    required: true,
                  ) ??
                  InputValidator.validateText(
                    addressController.text,
                    fieldName: 'Store address',
                    minLength: 5,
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
              setState(() {
                _editedName = nameController.text.trim();
                _editedPhone = phoneController.text.trim();
                _editedAddress = addressController.text.trim();
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Details updated.'),
                  backgroundColor: AppColors.green,
                ),
              );
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  void _showAddUserDialog() {
    final nameController = TextEditingController();
    final emailController = TextEditingController();
    UserRole selectedRole = UserRole.staff;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('Add Team Account',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: const InputDecoration(labelText: 'Full Name'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address'),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<UserRole>(
                initialValue: selectedRole,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(
                      value: UserRole.staff, child: Text('Employee / Staff')),
                  DropdownMenuItem(
                      value: UserRole.manager, child: Text('Store Manager')),
                ],
                onChanged: (val) {
                  if (val != null) setDialogState(() => selectedRole = val);
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final validationErr = InputValidator.validateName(
                      nameController.text,
                      fieldName: 'Full name',
                    ) ??
                    InputValidator.validateEmail(emailController.text);
                if (validationErr != null) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(validationErr),
                      backgroundColor: AppColors.dangerText,
                    ),
                  );
                  return;
                }
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'Account created for ${nameController.text.trim()} (${selectedRole.name}).'),
                    backgroundColor: AppColors.green,
                  ),
                );
              },
              child: const Text('Create Account'),
            ),
          ],
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final newPassController = TextEditingController();
    final confirmPassController = TextEditingController();
    bool obscureNew = true;
    bool obscureConfirm = true;
    String? errorText;
    bool isSaving = false;

    showDialog(
      context: context,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              title: const Text(
                'Change Password',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter a new password (at least 6 characters).',
                    style: TextStyle(fontSize: 13, color: AppColors.textMuted),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: newPassController,
                    obscureText: obscureNew,
                    decoration: InputDecoration(
                      labelText: 'New password',
                      suffixIcon: IconButton(
                        icon: Icon(obscureNew
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () =>
                            setDialogState(() => obscureNew = !obscureNew),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: confirmPassController,
                    obscureText: obscureConfirm,
                    decoration: InputDecoration(
                      labelText: 'Confirm password',
                      suffixIcon: IconButton(
                        icon: Icon(obscureConfirm
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined),
                        onPressed: () => setDialogState(
                            () => obscureConfirm = !obscureConfirm),
                      ),
                    ),
                  ),
                  if (errorText != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.dangerText,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
              actions: [
                TextButton(
                  onPressed: isSaving ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: isSaving
                      ? null
                      : () async {
                          final newPass = newPassController.text.trim();
                          final confirm = confirmPassController.text.trim();
                          if (newPass.length < 6) {
                            setDialogState(() => errorText =
                                'Password must be at least 6 characters.');
                            return;
                          }
                          if (newPass != confirm) {
                            setDialogState(
                                () => errorText = 'Passwords do not match.');
                            return;
                          }
                          setDialogState(() {
                            isSaving = true;
                            errorText = null;
                          });
                          try {
                            await ref
                                .read(currentUserProvider.notifier)
                                .changePassword(newPass);
                            if (ctx.mounted) Navigator.pop(ctx);
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content:
                                      Text('Password updated successfully.'),
                                  backgroundColor: AppColors.primaryDark,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() {
                              isSaving = false;
                              errorText = e.toString().replaceFirst(
                                  'Exception: ', '');
                            });
                          }
                        },
                  child: isSaving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Text('Update Password'),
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
    final user = ref.watch(currentUserProvider);

    return Scaffold(
      appBar: const AppHeader(title: 'Profile'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Access Card matching Figma 21 Profile
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.accessCardBg,
                borderRadius: BorderRadius.circular(13),
                border: Border.all(color: AppColors.accessCardBorder),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: AppColors.accessIconBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.verified_user_outlined,
                      size: 19,
                      color: Color(0xFF7B6A31),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user.isAdmin
                              ? 'FULL ACCESS'
                              : user.isManager
                                  ? 'MANAGER ACCESS'
                                  : 'STAFF ACCESS',
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                            color: Color(0xFF7B6A31),
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          user.isAdmin
                              ? 'Owner permissions'
                              : user.isManager
                                  ? 'Manager permissions'
                                  : 'Staff permissions',
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            color: AppColors.ink,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          user.isAdmin
                              ? 'You can manage inventory, books, users, and archived data.'
                              : user.isManager
                                  ? 'You can record transactions, manage stock, and view records.'
                                  : 'You can record sales and expenses and view stock levels.',
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            // Section 1: Personal Details
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'PERSONAL DETAILS',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.0,
                    color: Color(0xFF7C8780),
                  ),
                ),
                Row(
                  children: [
                    InkWell(
                      onTap: () => _showEditDetailsDialog(user),
                      borderRadius: BorderRadius.circular(7),
                      child: Container(
                        height: 27,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(7),
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'Edit',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: AppColors.green,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Profile info card
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
                side: const BorderSide(color: AppColors.line),
              ),
              child: Column(
                children: [
                  _buildProfileRow(
                    icon: Icons.person_outline_rounded,
                    label: 'FULL NAME',
                    value: _editedName ?? user.fullName,
                  ),
                  const Divider(height: 1, color: Color(0xFFEDF0EE)),
                  _buildProfileRow(
                    icon: Icons.mail_outline_rounded,
                    label: 'EMAIL',
                    value: user.email.isNotEmpty ? user.email : 'user@ejbl.ph',
                  ),
                  const Divider(height: 1, color: Color(0xFFEDF0EE)),
                  _buildProfileRow(
                    icon: Icons.phone_outlined,
                    label: 'MOBILE',
                    value: _editedPhone ?? user.phone,
                  ),
                  const Divider(height: 1, color: Color(0xFFEDF0EE)),
                  _buildProfileRow(
                    icon: Icons.location_on_outlined,
                    label: 'ADDRESS',
                    value: _editedAddress ?? user.storeAddress,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Section 2: Account
            const Text(
              'ACCOUNT',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: Color(0xFF7C8780),
              ),
            ),
            const SizedBox(height: 10),
            Material(
              color: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(13),
                side: const BorderSide(color: AppColors.line),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.greenTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.lock_outline_rounded,
                          size: 19, color: AppColors.green),
                    ),
                    title: const Text('Change password',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    subtitle: const Text('Update your sign-in credentials',
                        style: TextStyle(fontSize: 11, color: AppColors.muted)),
                    trailing: const Icon(Icons.chevron_right,
                        size: 18, color: AppColors.muted),
                    onTap: _showChangePasswordDialog,
                  ),
                  const Divider(height: 1, color: Color(0xFFEDF0EE)),
                  ListTile(
                    leading: Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: AppColors.greenTint,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.notifications_none_rounded,
                          size: 19, color: AppColors.green),
                    ),
                    title: const Text('Notifications',
                        style: TextStyle(
                            fontSize: 13, fontWeight: FontWeight.w700)),
                    subtitle: const Text('Low stock and activity alerts',
                        style: TextStyle(fontSize: 11, color: AppColors.muted)),
                    trailing: Switch(
                      value: _notificationsEnabled,
                      activeThumbColor: AppColors.green,
                      onChanged: (val) =>
                          setState(() => _notificationsEnabled = val),
                    ),
                  ),
                ],
              ),
            ),

            if (user.isAdmin) ...[
              const SizedBox(height: 20),
              const Text(
                'MANAGE ROLES AND DATA',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: Color(0xFF7C8780),
                ),
              ),
              const SizedBox(height: 10),
              Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(13),
                  side: const BorderSide(color: AppColors.line),
                ),
                child: Column(
                  children: [
                    ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.group_outlined,
                            size: 19, color: AppColors.green),
                      ),
                      title: const Text('Manage users',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'View accounts and switch access on or off',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.muted),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const _UsersScreen()),
                        );
                      },
                    ),
                    const Divider(height: 1, color: Color(0xFFEDF0EE)),
                    ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.add_rounded,
                            size: 19, color: AppColors.green),
                      ),
                      title: const Text('Add user',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text('Create a Staff or Manager account',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.muted),
                      onTap: _showAddUserDialog,
                    ),
                    const Divider(height: 1, color: Color(0xFFEDF0EE)),
                    ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.history_rounded,
                            size: 19, color: AppColors.green),
                      ),
                      title: const Text('Activity & Audit Trail',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'Login activity (who, when, where) and void logs',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.muted),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const _AuditTrailScreen()),
                        );
                      },
                    ),
                    const Divider(height: 1, color: Color(0xFFEDF0EE)),
                    ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.cloud_download_outlined,
                            size: 19, color: AppColors.green),
                      ),
                      title: const Text('Backup store data',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'Download JSON backup or printable backup PDF',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.muted),
                      onTap: () => _showBackupDataDialog(user),
                    ),
                    const Divider(height: 1, color: Color(0xFFEDF0EE)),
                    ListTile(
                      leading: Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.amberBg,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.inventory_2_outlined,
                            size: 19, color: AppColors.amberText),
                      ),
                      title: const Text('Archive',
                          style: TextStyle(
                              fontSize: 13, fontWeight: FontWeight.w700)),
                      subtitle: const Text(
                          'Archived products, records, and users',
                          style:
                              TextStyle(fontSize: 11, color: AppColors.muted)),
                      trailing: const Icon(Icons.chevron_right,
                          size: 18, color: AppColors.muted),
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const _ArchiveScreen()),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),

            // Log out button
            InkWell(
              onTap: widget.onLogout,
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 48,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.dangerOutline),
                ),
                alignment: Alignment.center,
                child: const Text(
                  'Log out',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.red,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  void _showBackupDataDialog(UserProfile user) {
    final repo = ref.read(ejblRepoProvider);
    final varieties = ref.read(riceVarietiesProvider);
    final batches = ref.read(activeStockBatchesProvider);
    final clients = ref.read(consignmentClientsProvider);
    final sales = ref.read(salesProvider);
    final expenses = ref.read(expensesProvider);
    final capitalEntries = ref.read(capitalEntriesProvider);
    final birEntries = repo.getAllBirEntries();
    final voidLogs = ref.read(voidAuditLogsProvider);
    final loginLogs = ref.read(loginAuditLogsProvider);
    final dateStamp = DateFormat('yyyyMMdd_HHmm').format(DateTime.now());
    final exporter = user.fullName.isNotEmpty ? user.fullName : 'EJBL Owner';

    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.cloud_download_outlined, color: AppColors.green),
            SizedBox(width: 8),
            Text('Backup Store Data',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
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
                  'Export a complete snapshot of your live EJBL Bigasan inventory, sales, expenses, BIR ledgers, and audit trail.',
                  style: TextStyle(fontSize: 12, color: AppColors.muted),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.accentMint.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Column(
                    children: [
                      _backupCountRow('Rice Varieties & Batches',
                          '${varieties.length} / ${batches.length}'),
                      const SizedBox(height: 4),
                      _backupCountRow('Sales & Expenses',
                          '${sales.length} / ${expenses.length}'),
                      const SizedBox(height: 4),
                      _backupCountRow('Consignment Clients & Capital',
                          '${clients.length} / ${capitalEntries.length}'),
                      const SizedBox(height: 4),
                      _backupCountRow('BIR Ledger Entries',
                          '${birEntries.length} rows'),
                      const SizedBox(height: 4),
                      _backupCountRow('Login & Void Audit Logs',
                          '${loginLogs.length} / ${voidLogs.length}'),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                OutlinedButton.icon(
                  onPressed: () async {
                    final jsonStr = StoreBackupBuilder.buildBackupJson(
                      exportedBy: exporter,
                      riceVarieties: varieties,
                      stockBatches: batches,
                      suppliers: repo.suppliers,
                      consignmentClients: clients,
                      sales: sales,
                      expenses: expenses,
                      capitalEntries: capitalEntries,
                      birEntries: birEntries,
                      voidAuditLogs: voidLogs,
                      loginAuditLogs: loginLogs,
                    );
                    await Clipboard.setData(ClipboardData(text: jsonStr));
                    if (ctx.mounted) {
                      Navigator.pop(ctx);
                    }
                    if (!mounted) return;
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content:
                            Text('Full store JSON backup copied to clipboard.'),
                        backgroundColor: AppColors.green,
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                    side: const BorderSide(color: AppColors.line),
                  ),
                  icon: const Icon(Icons.copy_rounded, size: 17),
                  label: const Text('Copy JSON Backup'),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    final jsonStr = StoreBackupBuilder.buildBackupJson(
                      exportedBy: exporter,
                      riceVarieties: varieties,
                      stockBatches: batches,
                      suppliers: repo.suppliers,
                      consignmentClients: clients,
                      sales: sales,
                      expenses: expenses,
                      capitalEntries: capitalEntries,
                      birEntries: birEntries,
                      voidAuditLogs: voidLogs,
                      loginAuditLogs: loginLogs,
                    );
                    Navigator.pop(ctx);
                    await Printing.sharePdf(
                      bytes: Uint8List.fromList(utf8.encode(jsonStr)),
                      filename: 'EJBL_Backup_$dateStamp.json',
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                    side: const BorderSide(color: AppColors.line),
                  ),
                  icon: const Icon(Icons.download_rounded, size: 17),
                  label: const Text('Download JSON File'),
                ),
                const SizedBox(height: 8),
                ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(ctx);
                    await Printing.layoutPdf(
                      name: 'EJBL_Store_Backup_$dateStamp.pdf',
                      onLayout: (_) async =>
                          StoreBackupBuilder.buildBackupPdfBytes(
                        exportedBy: exporter,
                        cashBoxBalance: repo.cashBoxBalance,
                        gcashBalance: repo.gcashBalance,
                        riceVarieties: varieties,
                        stockBatches: batches,
                        consignmentClients: clients,
                        sales: sales,
                        expenses: expenses,
                        capitalEntries: capitalEntries,
                        birEntries: birEntries,
                        voidAuditLogs: voidLogs,
                        loginAuditLogs: loginLogs,
                      ),
                    );
                  },
                  style: ElevatedButton.styleFrom(
                    minimumSize: const Size.fromHeight(42),
                    backgroundColor: AppColors.green,
                    foregroundColor: Colors.white,
                  ),
                  icon: const Icon(Icons.picture_as_pdf_outlined, size: 17),
                  label: const Text('Export Backup PDF'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Widget _backupCountRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: AppColors.muted)),
        Text(value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: AppColors.ink)),
      ],
    );
  }

  Widget _buildProfileRow({
    required IconData icon,
    required String label,
    required String value,
    String? trailingBadge,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: AppColors.accentMint,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 19, color: AppColors.green),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.7,
                      color: Color(0xFF8A948E)),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.ink),
                ),
              ],
            ),
          ),
          if (trailingBadge != null)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppColors.badgeGreenBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Text(
                trailingBadge,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: AppColors.badgeGreenText),
              ),
            ),
        ],
      ),
    );
  }
}

class _UsersScreen extends StatefulWidget {
  const _UsersScreen();

  @override
  State<_UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends State<_UsersScreen> {
  final List<Map<String, dynamic>> _accounts = [
    {
      'initials': 'AO',
      'name': 'Admin Owner',
      'email': 'admin@ejbl.ph',
      'active': true,
    },
    {
      'initials': 'MS',
      'name': 'Maria Santos',
      'email': 'maria@ejbl.ph',
      'active': true,
    },
    {
      'initials': 'DH',
      'name': 'Delivery Helper',
      'email': 'helper@ejbl.ph',
      'active': true,
    },
  ];

  void _showAddAccountDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Add user',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Full Name'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: emailCtrl,
              decoration: const InputDecoration(labelText: 'Email'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameCtrl.text.trim();
              final email = emailCtrl.text.trim();
              final validationErr = InputValidator.validateName(
                    name,
                    fieldName: 'Full name',
                  ) ??
                  InputValidator.validateEmail(email);
              if (validationErr != null) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(validationErr),
                    backgroundColor: AppColors.dangerText,
                  ),
                );
                return;
              }
              final parts = name.split(RegExp(r'\s+'));
              final initials = parts.length >= 2
                  ? '${parts[0][0]}${parts[1][0]}'.toUpperCase()
                  : name.substring(0, name.length >= 2 ? 2 : 1).toUpperCase();
              setState(() {
                _accounts.add({
                  'initials': initials,
                  'name': name,
                  'email': email,
                  'active': true,
                });
              });
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Account created for $name.'),
                  backgroundColor: AppColors.green,
                ),
              );
            },
            child: const Text('Add'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(title: 'Users'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'TEAM ACCOUNTS',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.greenDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Users',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'View the internal accounts registered for EJBL personnel.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text(
                'Back to Profile',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 10),
            ElevatedButton(
              onPressed: _showAddAccountDialog,
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AppColors.green,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text('+ Add user',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ),
            const SizedBox(height: 16),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.line),
              ),
              child: Column(
                children: _accounts.asMap().entries.map((entry) {
                  final idx = entry.key;
                  final acc = entry.value;
                  return Column(
                    children: [
                      if (idx > 0)
                        const Divider(height: 1, color: Color(0xFFEDF0EE)),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        child: Row(
                          children: [
                            Container(
                              width: 38,
                              height: 38,
                              decoration: BoxDecoration(
                                color: AppColors.greenTint,
                                borderRadius: BorderRadius.circular(10),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                acc['initials'] as String,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.green,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    acc['name'] as String,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.ink,
                                    ),
                                  ),
                                  Text(
                                    acc['email'] as String,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Switch(
                              value: acc['active'] as bool,
                              activeThumbColor: AppColors.green,
                              onChanged: (val) =>
                                  setState(() => acc['active'] = val),
                            ),
                          ],
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ArchiveScreen extends ConsumerStatefulWidget {
  const _ArchiveScreen();

  @override
  ConsumerState<_ArchiveScreen> createState() => _ArchiveScreenState();
}

class _ArchiveScreenState extends ConsumerState<_ArchiveScreen> {
  String _filter = 'All';
  String _search = '';

  @override
  Widget build(BuildContext context) {
    final inactiveProducts = ref
        .watch(riceVarietiesProvider)
        .where((r) => !r.isActive)
        .map((r) => {
              'type': 'Product',
              'title': '${r.code} · ${r.name}',
              'subtitle':
                  '${r.currentStockKg.toInt()} kg stock · ₱${r.retailKgPrice.toStringAsFixed(2)}/kg',
            });
    final voidedRecords = ref.watch(salesProvider).where((s) => s.isVoided).map(
          (s) => {
            'type': 'Record',
            'title': s.invoiceNo,
            'subtitle': 'Voided sale · ₱${s.totalAmount.toStringAsFixed(2)}',
          },
        );

    final items = [
      ...inactiveProducts,
      ...voidedRecords,
    ].where((item) {
      final matchesType = _filter == 'All' || item['type'] == _filter;
      final q = _search.toLowerCase();
      final matchesSearch = q.isEmpty ||
          item['title']!.toLowerCase().contains(q) ||
          item['subtitle']!.toLowerCase().contains(q);
      return matchesType && matchesSearch;
    }).toList();

    return Scaffold(
      appBar: const AppHeader(title: 'Profile'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'OWNER ONLY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.greenDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Archive',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Archived products, business data, and user accounts remain available here.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text(
                'Back to Profile',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              onChanged: (val) => setState(() => _search = val),
              decoration: const InputDecoration(
                hintText: 'Search archived items',
                prefixIcon: Icon(Icons.search, size: 18, color: AppColors.muted),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.switchBg,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Row(
                children: ['All', 'Product', 'Record', 'User'].map((tab) {
                  final selected = _filter == tab;
                  return Expanded(
                    child: InkWell(
                      onTap: () => setState(() => _filter = tab),
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : Colors.transparent,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          tab,
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: selected ? AppColors.green : AppColors.muted,
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),
            if (items.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: Center(
                  child: Text('No archived items found.',
                      style: TextStyle(color: AppColors.muted)),
                ),
              )
            else
              ...items.map(
                (item) => Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(13),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.greenTint,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.inventory_2_outlined,
                            size: 18, color: AppColors.green),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['type']!.toUpperCase(),
                              style: const TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.8,
                                color: AppColors.greenDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              item['title']!,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.ink,
                              ),
                            ),
                            Text(
                              item['subtitle']!,
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _AuditTrailScreen extends ConsumerStatefulWidget {
  const _AuditTrailScreen();

  @override
  ConsumerState<_AuditTrailScreen> createState() => _AuditTrailScreenState();
}

class _AuditTrailScreenState extends ConsumerState<_AuditTrailScreen> {
  int _tabIndex = 0; // 0: Login Activity, 1: Void Audit

  @override
  Widget build(BuildContext context) {
    final loginLogs = ref.watch(loginAuditLogsProvider);
    final voidLogs = ref.watch(voidAuditLogsProvider);
    final timeFmt = DateFormat('MMM dd, yyyy h:mm a');

    return Scaffold(
      appBar: const AppHeader(title: 'Activity & Audit Trail'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'SECURITY & ACCOUNTABILITY',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
                color: AppColors.greenDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Activity & Audit Trail',
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.w800,
                color: AppColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Tracks who signed in, exact timestamp, platform/origin, and preserved voided transactions.',
              style: TextStyle(fontSize: 12, color: AppColors.muted),
            ),
            const SizedBox(height: 16),
            OutlinedButton(
              onPressed: () => Navigator.pop(context),
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(44),
                backgroundColor: Colors.white,
                side: const BorderSide(color: AppColors.line),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text(
                'Back to Profile',
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFF4F6F5),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              child: Row(
                children: [
                  _buildTabChip('Login Activity (${loginLogs.length})', 0),
                  _buildTabChip('Void Audit (${voidLogs.length})', 1),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_tabIndex == 0)
              _buildLoginLogsList(loginLogs, timeFmt)
            else
              _buildVoidLogsList(voidLogs, timeFmt),
          ],
        ),
      ),
    );
  }

  Widget _buildTabChip(String label, int index) {
    final active = _tabIndex == index;
    return Expanded(
      child: InkWell(
        onTap: () => setState(() => _tabIndex = index),
        borderRadius: BorderRadius.circular(8),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? Colors.white : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: active ? AppColors.ink : AppColors.muted,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginLogsList(
      List<LoginAuditModel> logs, DateFormat timeFmt) {
    if (logs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.line),
        ),
        child: const Text(
          'No login activity recorded yet. Ensure Migration 005 (005_login_audit_logs.sql) is applied and sign in to log who, when, and where.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      );
    }

    return Column(
      children: logs.map((log) {
        final isLogin = log.isLogin;
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Text(
                      '${log.userFullName} (${log.userRole.toUpperCase()})',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: isLogin
                          ? AppColors.badgeGreenBg
                          : AppColors.amberBg,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      isLogin ? 'SIGNED IN' : 'SIGNED OUT',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: isLogin
                            ? AppColors.badgeGreenText
                            : AppColors.amberText,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                log.userEmail,
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
              const SizedBox(height: 6),
              Row(
                children: [
                  const Icon(Icons.access_time_rounded,
                      size: 13, color: AppColors.green),
                  const SizedBox(width: 5),
                  Text(
                    timeFmt.format(log.loggedAt.toLocal()),
                    style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: AppColors.ink),
                  ),
                ],
              ),
              const SizedBox(height: 3),
              Row(
                children: [
                  const Icon(Icons.devices_rounded,
                      size: 13, color: AppColors.green),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '${log.platform} · ${log.locationLabel}'
                      '${log.deviceInfo != null && log.deviceInfo!.isNotEmpty ? ' · ${log.deviceInfo}' : ''}',
                      style: const TextStyle(
                          fontSize: 11, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  Widget _buildVoidLogsList(
      List<VoidAuditModel> logs, DateFormat timeFmt) {
    if (logs.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(13),
          border: Border.all(color: AppColors.line),
        ),
        child: const Text(
          'No voided sales or expenses recorded.',
          style: TextStyle(fontSize: 12, color: AppColors.muted),
        ),
      );
    }

    return Column(
      children: logs.map((v) {
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'VOID ${v.recordType.toUpperCase()}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: AppColors.red,
                    ),
                  ),
                  Text(
                    timeFmt.format(v.voidedAt.toLocal()),
                    style:
                        const TextStyle(fontSize: 11, color: AppColors.muted),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                v.reason,
                style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.ink),
              ),
              const SizedBox(height: 4),
              Text(
                'Voided by: ${v.voidedByName}',
                style: const TextStyle(fontSize: 11, color: AppColors.muted),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}
