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
import 'muhasebe_ekrani.dart';
import 'ajanda_ekrani.dart';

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
    return ValueListenableBuilder<bool>(
      valueListenable: AppColors.isDarkMode,
      builder: (context, isDark, child) {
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
              brightness: isDark ? Brightness.dark : Brightness.light,
            ),
            useMaterial3: true,
            scaffoldBackgroundColor: AppColors.background,
            appBarTheme: AppBarTheme(
              backgroundColor: AppColors.primaryDark,
              foregroundColor: Colors.white,
          elevation: 0,
          centerTitle: false,
          titleTextStyle: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        dividerColor: AppColors.border,
      ),
      home: const AuthWrapper(),
    );
      },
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
          return Scaffold(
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
                return Scaffold(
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
      showDialog(
        context: context,
        builder: (context) {
          return AlertDialog(
            title: const Text('Kayıt Detayı'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Müşteri: ${islem.musteriAdi}', style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Text('Kategori: ${islem.kategori.isEmpty ? 'Diğer' : islem.kategori}'),
                const SizedBox(height: 8),
                Text('Tutar: ${islem.tutar.toStringAsFixed(0)} ₺'),
                const SizedBox(height: 8),
                Text('Tarih: ${DateFormat('dd MMMM yyyy HH:mm', 'tr_TR').format(islem.tarih)}'),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text('İptal'),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    islemler.removeWhere((i) => i.id == islem.id);
                  });
                  saveData();
                  Navigator.pop(context);
                },
                child: const Text('Kaydı Sil', style: TextStyle(color: Colors.red)),
              ),
            ],
          );
        },
      );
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
        return MuhasebeEkrani(
          aramaMetni: _aramaMetni,
          filtreTarihi: _filtreTarihi,
        );
      case 2:
        return MusterilerEkrani(
          aramaMetni: _aramaMetni,
          filtreTarihi: _filtreTarihi,
          onEdit: _islemDuzenle,
        );
      default:
        return const SizedBox();
    }
  }

  void _yeniKayitEkle() {
    DateTime seciliTarih = DateTime.now();
    String hamMetin = '';
    List<ParsedEntry> onizlemeListesi = [];
    final TextEditingController textController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            void parseInput(String text) {
              hamMetin = text;
              setModalState(() {
                if (text.trim().isEmpty) {
                  onizlemeListesi = [];
                } else {
                  // We split by newline if user pastes multiple lines, and flatMap the results
                  List<String> lines = text.split('\n');
                  onizlemeListesi = lines
                      .where((line) => line.trim().isNotEmpty)
                      .expand((line) => parseLine(line, isPreview: true))
                      .toList();
                }
              });
            }

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
                left: 16,
                right: 16,
                top: 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Akıllı Kayıt Ekle',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  
                  // Tarih Seçimi
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Tarih'),
                    subtitle: Text(DateFormat('dd MMMM yyyy', 'tr_TR').format(seciliTarih)),
                    trailing: Icon(Icons.calendar_today, color: AppColors.primary),
                    onTap: () async {
                      DateTime? picked = await showDatePicker(
                        context: context,
                        initialDate: seciliTarih,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                      if (picked != null) {
                        setModalState(() {
                          seciliTarih = picked;
                        });
                      }
                    },
                  ),
                  const Divider(),

                  TextField(
                    controller: textController,
                    maxLines: 3,
                    minLines: 1,
                    decoration: InputDecoration(
                      labelText: 'İşlemi Yazın',
                      hintText: 'Örn: Ali Bey cam temizliği 500',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                    ),
                    onChanged: parseInput,
                  ),
                  const SizedBox(height: 16),

                  if (onizlemeListesi.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Algılanan Kayıtlar:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AppColors.primaryDark)),
                          const SizedBox(height: 8),
                          ...onizlemeListesi.map((entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(
                                    child: Text(
                                      '${entry.musteriAdi} (${entry.kategori.isEmpty ? 'Diğer' : entry.kategori})${entry.saat.isNotEmpty ? ' - ${entry.saat}' : ''}',
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                ),
                                Text('${entry.tutar.toStringAsFixed(0)} ₺', style: TextStyle(fontWeight: FontWeight.bold, color: AppColors.success)),
                              ],
                            ),
                          )),
                        ],
                      ),
                    ),

                  const SizedBox(height: 24),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    onPressed: onizlemeListesi.isEmpty ? null : () {
                      setState(() {
                        // Trigger DB saves for new phones and categories
                        List<String> lines = hamMetin.split('\n');
                        for (String line in lines) {
                          if (line.trim().isNotEmpty) {
                            parseLine(line, isPreview: false);
                          }
                        }

                        int index = 0;
                        for (var parsed in onizlemeListesi) {
                          DateTime islemTarihi = seciliTarih;
                          if (parsed.saat.isNotEmpty) {
                            List<String> saatParca = parsed.saat.split(':');
                            if (saatParca.length == 2) {
                              int saat = int.tryParse(saatParca[0]) ?? 0;
                              int dakika = int.tryParse(saatParca[1]) ?? 0;
                              islemTarihi = DateTime(seciliTarih.year, seciliTarih.month, seciliTarih.day, saat, dakika);
                            }
                          }
                          islemler.add(Islem(
                            id: '${DateTime.now().millisecondsSinceEpoch}_$index',
                            tarih: islemTarihi,
                            musteriAdi: parsed.musteriAdi,
                            kategori: parsed.kategori,
                            tutar: parsed.tutar,
                            rawText: hamMetin,
                          ));
                          index++;
                        }
                      });
                      saveData();
                      Navigator.pop(context);
                    },
                    child: const Text('Kayıtları Ekle'),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        );
      },
    );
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
          IconButton(
            icon: ValueListenableBuilder<bool>(
              valueListenable: AppColors.isDarkMode,
              builder: (context, isDark, _) {
                return Icon(isDark ? Icons.light_mode : Icons.dark_mode, color: Colors.white);
              },
            ),
            onPressed: () {
              AppColors.isDarkMode.value = !AppColors.isDarkMode.value;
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
      floatingActionButton: _seciliSekme != 0
          ? FloatingActionButton(
              onPressed: _yeniKayitEkle,
              backgroundColor: AppColors.primary,
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _seciliSekme,
        onDestinationSelected: (index) => setState(() => _seciliSekme = index),
        backgroundColor: AppColors.surface,
        indicatorColor: AppColors.primary.withValues(alpha: 0.2),
        elevation: 1,
        height: 64,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: [
          NavigationDestination(
              icon: Icon(Icons.view_agenda_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.view_agenda, color: AppColors.primaryLight),
              label: 'Ajanda'),
          NavigationDestination(
              icon: Icon(Icons.table_chart_outlined, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.table_chart, color: AppColors.primaryLight),
              label: 'Muhasebe'),
          NavigationDestination(
              icon: Icon(Icons.people_outline, color: AppColors.textSecondary),
              selectedIcon: Icon(Icons.people, color: AppColors.primaryLight),
              label: 'Müşteriler'),
        ],
      ),
    );
  }
}