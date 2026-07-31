import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'firebase_options.dart';

import 'data.dart';
import 'login_page.dart';
import 'kategori_yonetim.dart';
import 'screens.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  Intl.defaultLocale = 'tr_TR';
  runApp(const TemizlikApp());
}

class TemizlikApp extends StatelessWidget {
  const TemizlikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bolat Temizlik',
      debugShowCheckedModeBanner: false,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: const [
        Locale('tr', 'TR'),
      ],
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: AppColors.primaryDark,
          brightness: Brightness.light,
        ),
        useMaterial3: true,
        scaffoldBackgroundColor: AppColors.background,
        appBarTheme: const AppBarTheme(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        dividerColor: AppColors.border,
      ),
      home: const AuthWrapper(),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: AppColors.background,
            body: Center(child: CircularProgressIndicator(color: AppColors.primaryLight)),
          );
        }

        if (snapshot.hasData) {
          // User is logged in, initialize data and show main app
          return FutureBuilder(
            future: loadData(),
            builder: (context, dataSnapshot) {
              if (dataSnapshot.connectionState == ConnectionState.waiting) {
                return const Scaffold(
                  backgroundColor: AppColors.background,
                  body: Center(child: CircularProgressIndicator(color: AppColors.primaryLight)),
                );
              }
              return const AnaSayfa();
            }
          );
        }

        // User is NOT logged in
        return const LoginPage();
      },
    );
  }
}

// -----------------------------------------------------------------------------
// ANA SAYFA VE TAB NAVİGASYONU
// -----------------------------------------------------------------------------
class AnaSayfa extends StatefulWidget {
  const AnaSayfa({super.key});

  @override
  State<AnaSayfa> createState() => _AnaSayfaState();
}

class _AnaSayfaState extends State<AnaSayfa> {
  int _seciliSekme = 0;
  bool _aramaAktif = false;
  String _aramaMetni = '';
  DateTime? _filtreTarihi;

  void _islemDuzenle({Islem? islem}) async {
    if (islem != null) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => GunDetaySayfasi(gun: islem.tarih)),
      );
      setState(() {});
    }
  }

  void _tarihFiltresiSec() async {
    DateTime? secilen = await showDatePicker(
      context: context,
      initialDate: _filtreTarihi ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
      helpText: 'FİLTRELEMEK İÇİN TARİH SEÇİN',
    );
    if (secilen != null) {
      setState(() {
        _filtreTarihi = secilen;
      });
    }
  }

  void _kategoriYonetimSayfasiniAc() async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const KategoriYonetimSayfasi()),
    );
    setState(() {});
  }

  Widget _sayfaGetir() {
    switch (_seciliSekme) {
      case 0:
        return AjandaEkrani(
          aramaMetni: _aramaMetni,
          filtreTarihi: _filtreTarihi,
          onDataChanged: () => setState(() {}),
        );
      case 1:
        return KategorikOzetEkrani(
            aramaMetni: _aramaMetni,
            filtreTarihi: _filtreTarihi,
            onEdit: _islemDuzenle);
      case 2:
        return OzetEkrani(
            aramaMetni: _aramaMetni,
            filtreTarihi: _filtreTarihi,
            onEdit: _islemDuzenle);
      default:
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: _aramaAktif
            ? TextField(
                decoration: const InputDecoration(
                  hintText: 'Müşteri Ara...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white54),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 16),
                autofocus: true,
                onChanged: (deger) {
                  setState(() {
                    _aramaMetni = deger.toLowerCase();
                  });
                },
              )
            : const Text('Bolat Temizlik'),
        actions: [
          if (_filtreTarihi != null)
            IconButton(
              icon: const Icon(Icons.clear, color: Colors.redAccent),
              tooltip: 'Tarih Filtresini Temizle',
              onPressed: () => setState(() => _filtreTarihi = null),
            ),
          IconButton(
            icon: Icon(Icons.calendar_month,
                color:
                    _filtreTarihi != null ? Colors.amber : Colors.white),
            tooltip: 'Tarihe Göre Filtrele',
            onPressed: _tarihFiltresiSec,
          ),
          IconButton(
            icon: Icon(_aramaAktif ? Icons.close : Icons.search),
            onPressed: () {
              setState(() {
                _aramaAktif = !_aramaAktif;
                if (!_aramaAktif) _aramaMetni = '';
              });
            },
          ),
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'kategoriler') {
                _kategoriYonetimSayfasiniAc();
              } else if (value == 'cikis_yap') {
                await FirebaseAuth.instance.signOut();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'kategoriler',
                child: Text('Kategorileri Yönet'),
              ),
              const PopupMenuDivider(),
              const PopupMenuItem<String>(
                value: 'cikis_yap',
                child: Text('Çıkış Yap', style: TextStyle(color: Colors.red)),
              ),
            ],
          ),
        ],
      ),
      body: _sayfaGetir(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seciliSekme,
        onDestinationSelected: (index) => setState(() => _seciliSekme = index),
        backgroundColor: Colors.white,
        indicatorColor: AppColors.primaryDark.withValues(alpha: 0.08),
        elevation: 1,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.view_agenda_outlined),
              selectedIcon: Icon(Icons.view_agenda, color: AppColors.primaryDark),
              label: 'Ajanda'),
          NavigationDestination(
              icon: Icon(Icons.table_chart_outlined),
              selectedIcon: Icon(Icons.table_chart, color: AppColors.primaryDark),
              label: 'Kayıtlar'),
          NavigationDestination(
              icon: Icon(Icons.pie_chart_outline),
              selectedIcon: Icon(Icons.pie_chart, color: AppColors.primaryDark),
              label: 'Özet'),
        ],
      ),
    );
  }
}