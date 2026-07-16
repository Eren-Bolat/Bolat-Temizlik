import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart';

import 'data.dart';
import 'kategori_yonetim.dart';
import 'screens.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Intl.defaultLocale = 'tr_TR';
  await loadData();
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
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue.shade900, brightness: Brightness.light),
        useMaterial3: true,
      ),
      home: const AnaSayfa(),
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

  void _kayitDialogGoster({Islem? islem, DateTime? tarih}) async {
    bool? degisiklikYapildi = await showDialog(
      context: context,
      builder: (context) => IslemEkleDuzenleDialog(islem: islem, initialDate: tarih),
    );

    if (degisiklikYapildi == true) {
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
          onEdit: _kayitDialogGoster,
          onNew: (tarih) => _kayitDialogGoster(tarih: tarih),
        );
      case 1:
        return KategorikOzetEkrani(aramaMetni: _aramaMetni, filtreTarihi: _filtreTarihi, onEdit: _kayitDialogGoster);
      case 2:
        return OzetEkrani(aramaMetni: _aramaMetni, filtreTarihi: _filtreTarihi, onEdit: _kayitDialogGoster);
      default:
        return const SizedBox();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
        title: _aramaAktif
            ? TextField(
                decoration: const InputDecoration(
                  hintText: 'Müşteri Ara...',
                  border: InputBorder.none,
                  hintStyle: TextStyle(color: Colors.white70),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 18),
                autofocus: true,
                onChanged: (deger) {
                  setState(() {
                    _aramaMetni = deger.toLowerCase();
                  });
                },
              )
            : const Text('Bolat Temizlik', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          if (_filtreTarihi != null)
            IconButton(
              icon: const Icon(Icons.clear, color: Colors.redAccent),
              tooltip: 'Tarih Filtresini Temizle',
              onPressed: () => setState(() => _filtreTarihi = null),
            ),
          IconButton(
            icon: Icon(Icons.calendar_month, color: _filtreTarihi != null ? Colors.amber : Colors.white),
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
            onSelected: (value) {
              if (value == 'kategoriler') {
                _kategoriYonetimSayfasiniAc();
              }
            },
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              const PopupMenuItem<String>(
                value: 'kategoriler',
                child: Text('Kategorileri Yönet'),
              ),
            ],
          ),
        ],
      ),
      body: _sayfaGetir(),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _seciliSekme,
        onTap: (index) => setState(() => _seciliSekme = index),
        selectedItemColor: Colors.blue.shade900,
        unselectedItemColor: Colors.grey,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.view_agenda), label: 'Ajanda'),
          BottomNavigationBarItem(icon: Icon(Icons.table_chart), label: 'Kayıtlar'),
          BottomNavigationBarItem(icon: Icon(Icons.pie_chart), label: 'Özet'),
        ],
      ),
    );
  }
}