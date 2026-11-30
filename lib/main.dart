import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'core/supabase/supabase_config.dart';
import 'core/theme/app_theme.dart';
import 'providers/app_providers.dart';
import 'features/auth/login_screen.dart';
import 'features/daily_log/daily_log_screen.dart';
import 'features/inventory/inventory_screen.dart';
import 'features/business_records/business_records_screen.dart';
import 'features/bir_books/bir_books_screen.dart';
import 'features/profile/profile_screen.dart';
import 'widgets/custom_bottom_nav_bar.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  if (SupabaseConfig.isConfigured) {
    await Supabase.initialize(
      url: SupabaseConfig.url,
      publishableKey: SupabaseConfig.anonKey,
    );
  }

  runApp(
    const ProviderScope(
      child: EjblBigasanApp(),
    ),
  );
}

class EjblBigasanApp extends ConsumerStatefulWidget {
  const EjblBigasanApp({super.key});

  @override
  ConsumerState<EjblBigasanApp> createState() => _EjblBigasanAppState();
}

class _EjblBigasanAppState extends ConsumerState<EjblBigasanApp> {
  bool _isAuthenticated = false; // Always starts on Login screen
  bool _checkingSession = SupabaseConfig.isConfigured;

  @override
  void initState() {
    super.initState();
    if (SupabaseConfig.isConfigured) {
      _restoreExistingSession();
    }
  }

  Future<void> _restoreExistingSession() async {
    try {
      final restored =
          await ref.read(currentUserProvider.notifier).restoreSession();
      if (restored) {
        ref.read(appDataNotifierProvider.notifier).refresh();
      }
      if (mounted) {
        setState(() {
          _isAuthenticated = restored;
          _checkingSession = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _isAuthenticated = false;
          _checkingSession = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EJBL Bigasan',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      home: _checkingSession
          ? const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            )
          : _isAuthenticated
              ? MainShellScreen(
                  onLogout: () async {
                    await ref.read(currentUserProvider.notifier).signOut();
                    if (mounted) {
                      setState(() => _isAuthenticated = false);
                    }
                  },
                )
              : LoginScreen(
                  onLoginSuccess: () {
                    ref.read(appDataNotifierProvider.notifier).refresh();
                    setState(() => _isAuthenticated = true);
                  },
                ),
    );
  }
}

class MainShellScreen extends ConsumerWidget {
  final VoidCallback onLogout;

  const MainShellScreen({
    super.key,
    required this.onLogout,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final activeIndex = ref.watch(bottomNavIndexProvider);

    // Build available screens based on Role (Table 8 RBAC)
    final List<Widget> screens = [
      const DailyLogScreen(),
      const InventoryScreen(),
      if (user.canAccessBusinessRecords) const BusinessRecordsScreen(),
      if (user.canAccessBIRBooks) const BirBooksScreen(),
      ProfileScreen(onLogout: onLogout),
    ];

    final safeIndex = activeIndex >= screens.length ? 0 : activeIndex;

    return Scaffold(
      body: IndexedStack(
        index: safeIndex,
        children: screens,
      ),
      bottomNavigationBar: const CustomBottomNavBar(),
    );
  }
}
