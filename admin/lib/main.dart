import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'core.dart';
import 'pages/book_reviews_page.dart';
import 'pages/reports_page.dart';
import 'pages/claims_page.dart';
import 'pages/dashboard_page.dart';
import 'pages/notifications.dart';
import 'pages/questions_page.dart';
import 'pages/rewards_page.dart';
import 'pages/settings_page.dart';
import 'pages/users_page.dart';
import 'responsive.dart';
import 'shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('tr_TR');
  try {
    await initFirebase();
  } on StateError catch (e) {
    // Ortam koruması (firebase_target.dart) paneli açmayı reddetti: sonsuz yükleme yerine nedeni göster.
    runApp(ConfigErrorApp(message: e.message));
    return;
  }
  runApp(const AdminApp());
}

/// Yanlış ortam/derleme yapılandırmasında gösterilen tek ekran (Firebase'e hiç bağlanılmaz).
class ConfigErrorApp extends StatelessWidget {
  const ConfigErrorApp({super.key, required this.message});
  final String message;
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Eko Okur Yönetim',
        debugShowCheckedModeBanner: false,
        theme: adminTheme(),
        home: Scaffold(
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 520),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(28),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.error_outline, size: 56, color: C.danger),
                      const SizedBox(height: 12),
                      const Text('Panel bu yapılandırmayla açılamaz',
                          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
                      const SizedBox(height: 12),
                      SelectableText(message, textAlign: TextAlign.center),
                    ]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class AdminApp extends StatelessWidget {
  const AdminApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Eko Okur Yönetim',
        debugShowCheckedModeBanner: false,
        theme: adminTheme(),
        locale: const Locale('tr', 'TR'),
        supportedLocales: const [Locale('tr', 'TR')],
        localizationsDelegates: const [
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        home: const AdminGate(),
        // Debug/profile derlemesi CANLI Firebase'e bağlıysa her ekranda görünür uyarı şeridi.
        // Telefon/tablette dokunmatik yoğunluk + dar pencere kenar boşlukları (bilgisayarda tema aynı). Theme her
        // zaman sarılır: pencere boyutu değişince ağaç yapısı değişmez, açık sayfa ve form durumu korunur.
        builder: (context, child) {
          final themed = adaptiveThemeBuilder(context, child);
          return showLiveBanner
              ? Banner(
                  message: 'CANLI',
                  location: BannerLocation.topEnd,
                  color: const Color(0xFFC62828),
                  textDirection: TextDirection.ltr,
                  layoutDirection: TextDirection.ltr,
                  child: themed,
                )
              : themed;
        },
      );
}

/// Yalnızca `admin` custom claim'i olan kullanıcılar paneli görebilir.
/// (Arayüz kontrolü kolaylık içindir; asıl koruma Firestore kuralları ve Cloud Functions'tadır.)
class AdminGate extends StatelessWidget {
  const AdminGate({super.key});
  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.idTokenChanges(),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        final user = snap.data;
        if (user == null) return const LoginPage();
        return FutureBuilder<IdTokenResult>(
          future: user.getIdTokenResult(true),
          builder: (context, t) {
            if (!t.hasData) return const Scaffold(body: Center(child: CircularProgressIndicator()));
            if (t.data!.claims?['admin'] != true) {
              return Scaffold(
                body: Center(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.all(24),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      const Icon(Icons.block, size: 64, color: C.danger),
                      const SizedBox(height: 12),
                      Text('${user.email} hesabının yönetici yetkisi yok.', textAlign: TextAlign.center),
                      const SizedBox(height: 12),
                      FilledButton(onPressed: () => FirebaseAuth.instance.signOut(), child: const Text('Çıkış yap')),
                    ]),
                  ),
                ),
              );
            }
            return const AdminShell();
          },
        );
      },
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});
  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _email = TextEditingController();
  final _pw = TextEditingController();
  bool _busy = false;

  Future<void> _login() async {
    setState(() => _busy = true);
    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(email: _email.text.trim(), password: _pw.text);
    } on FirebaseAuthException catch (e) {
      if (mounted) snack(context, e.message ?? e.code, error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final compact = screenClassOf(context).isCompact;
    // Telefonda kart ekran genişliğine sığar (kenarlarda 16 px) ve sayfa kaydırılabilir: klavye açılınca alanlar ve
    // "Giriş" düğmesi erişilebilir kalır. Bilgisayarda görünüm aynı (380 px kart, ortada).
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          key: const Key('login-scroll'),
          padding: const EdgeInsets.all(16),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 380),
            child: Card(
              child: Padding(
                padding: EdgeInsets.all(compact ? 22 : 28),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  const Icon(Icons.admin_panel_settings, size: 56, color: C.accent),
                  const SizedBox(height: 8),
                  Text('Eko Okur Yönetim', style: Theme.of(context).textTheme.headlineSmall),
                  if (useEmulator) const Text('EMULATOR MODU', style: TextStyle(color: C.warning)),
                  const SizedBox(height: 20),
                  TextField(
                    key: const Key('login-email'),
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(labelText: 'E-posta'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('login-password'),
                    controller: _pw,
                    obscureText: true,
                    autofillHints: const [AutofillHints.password],
                    textInputAction: TextInputAction.done,
                    decoration: const InputDecoration(labelText: 'Şifre'),
                    onSubmitted: (_) => _login(),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    height: compact ? minTouchTarget : null,
                    child: FilledButton(
                        key: const Key('login-submit'), onPressed: _busy ? null : _login, child: const Text('Giriş')),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminShell extends StatefulWidget {
  const AdminShell({super.key});
  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  int _i = 0;
  late final _pages = <Widget>[
    const DashboardPage(),
    const UsersPage(),
    BookReviewsPage(onChanged: _refreshPendingBooks),
    const ReportsPage(),
    const QuestionsPage(),
    const RewardsPage(),
    const ClaimsPage(),
    const SettingsPage(),
  ];

  /// Bekleyen kitap sayısı (menüdeki kırmızı rozet, 2026-11-28). Tek aggregate count çağrısı; panel açıkken dakikada
  /// bir ve her onay/ret sonrası yenilenir (gerçek zamanlı dinleyici yok → gereksiz okuma maliyeti oluşmaz).
  int _pendingBooks = 0;
  Timer? _pendingTimer;

  /// D4 (2026-11-28): yetkisi kaldırılan yöneticinin açık panel oturumu kapanır. Token zorla yenilenir: yenileme
  /// token'ları iptal edildiyse (adminSetRole) yenileme başarısız olur; talep kaldırıldıysa `admin` false gelir → çıkış.
  /// Sunucu tarafında yeni ayrıcalıklı işlemler zaten requireAdmin'in güncel talep denetimiyle reddedilir.
  Future<void> _checkAdminSession() async {
    final u = FirebaseAuth.instance.currentUser;
    if (u == null) return;
    try {
      final t = await u.getIdTokenResult(true);
      if (t.claims?['admin'] != true) await FirebaseAuth.instance.signOut();
    } on FirebaseAuthException catch (e) {
      if (const {'user-token-expired', 'user-disabled', 'user-not-found', 'invalid-user-token'}.contains(e.code)) {
        await FirebaseAuth.instance.signOut();
      }
    } catch (_) {
      // Ağ hatası: oturum korunur (yetki yine sunucuda denetlenir).
    }
  }

  Future<void> _refreshPendingBooks() async {
    try {
      final r = await AdminApi.call('adminBookSubmissionCount');
      final n = (r['pending'] as num?)?.toInt() ?? 0;
      if (mounted && n != _pendingBooks) setState(() => _pendingBooks = n);
    } catch (_) {
      // Sayaç alınamazsa rozet önceki değerinde kalır; panel kullanımını engellemez.
    }
  }

  @override
  void dispose() {
    _pendingTimer?.cancel();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _refreshPendingBooks();
    _pendingTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      _refreshPendingBooks();
      _checkAdminSession();
    });
    // Bildirimi eksik bekleyen siparişler (eski kayıtlar) için onarım; hata paneli engellemez.
    AdminApi.call('adminSyncNotifications').catchError((Object _) => <String, dynamic>{});
  }

  @override
  Widget build(BuildContext context) {
    return AdminScaffold(
      items: [
        const AdminNavItem(Icons.dashboard_outlined, 'Özet'),
        const AdminNavItem(Icons.people_outline, 'Kullanıcılar'),
        AdminNavItem(Icons.fact_check_outlined, 'Kitap Onayları',
            badge: _pendingBooks, badgeKey: const Key('pending-books-badge')),
        const AdminNavItem(Icons.flag_outlined, 'Şikâyetler'),
        const AdminNavItem(Icons.quiz_outlined, 'Sorular'),
        const AdminNavItem(Icons.storefront_outlined, 'Ödüller'),
        const AdminNavItem(Icons.receipt_long_outlined, 'Talepler'),
        const AdminNavItem(Icons.settings_outlined, 'Ayarlar'),
      ],
      pages: _pages,
      index: _i,
      onSelect: (i) => setState(() => _i = i),
      email: FirebaseAuth.instance.currentUser?.email ?? '',
      emulator: useEmulator,
      onSignOut: () => FirebaseAuth.instance.signOut(),
      bellBuilder: (open) => NotificationBell(onOpen: open),
      notificationPanel: const NotificationCenterPanel(),
    );
  }
}
