import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

const String _islemDepoDosyaAdi = 'islemler.json';

Future<File> _depoDosyasiniAl() async {
  final dizin = await getApplicationDocumentsDirectory();
  return File('${dizin.path}/$_islemDepoDosyaAdi');
}

Future<void> _islemleriYukle() async {
  final dosya = await _depoDosyasiniAl();
  if (!await dosya.exists()) {
    islemler = [];
    return;
  }

  final icerik = await dosya.readAsString();
  if (icerik.trim().isEmpty) {
    islemler = [];
    return;
  }

  final decoded = jsonDecode(icerik);
  if (decoded is! List) {
    islemler = [];
    return;
  }

  islemler = decoded
      .map((item) => Islem.fromJson(Map<String, dynamic>.from(item as Map)))
      .toList();
}

Future<void> _islemleriKaydet() async {
  final dosya = await _depoDosyasiniAl();
  final sayfa = jsonEncode(islemler.map((islem) => islem.toJson()).toList());
  await dosya.writeAsString(sayfa, flush: true);
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _islemleriYukle();
  runApp(const TemizlikApp());
}

class TemizlikApp extends StatelessWidget {
  const TemizlikApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'İş Takip',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue.shade900, brightness: Brightness.light),
        useMaterial3: true,
      ),
      home: const AnaSayfa(),
    );
  }
}

// -----------------------------------------------------------------------------
// 1. VERİ MODELİ (Sadece Ücret Odaklı)
// -----------------------------------------------------------------------------
class Islem {
  final String id;
  DateTime tarih;
  String musteriAdi;
  String kategori;
  double tutar;

  Islem({
    required this.id,
    required this.tarih,
    required this.musteriAdi,
    required this.kategori,
    required this.tutar,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'tarih': tarih.toIso8601String(),
        'musteriAdi': musteriAdi,
        'kategori': kategori,
        'tutar': tutar,
      };

  factory Islem.fromJson(Map<String, dynamic> json) {
    return Islem(
      id: json['id'] as String,
      tarih: DateTime.parse(json['tarih'] as String),
      musteriAdi: json['musteriAdi'] as String,
      kategori: json['kategori'] as String,
      tutar: (json['tutar'] as num).toDouble(),
    );
  }
}

// Global veri listemiz ve kategorilerimiz (Gider kaldırıldı)
List<Islem> islemler = [];
List<String> kategoriler = ['Cam Temizliği', 'Koltuk Yıkama', 'Daire Temizlik'];

// -----------------------------------------------------------------------------
// 2. ANA SAYFA VE TAB NAVİGASYONU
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
  DateTime? _filtreTarihi; // Tarih filtresi için değişken

  // Ekleme veya Düzenleme formunu açan fonksiyon
  void _kayitDialogGoster({Islem? islem}) async {
    bool? degisiklikYapildi = await showDialog(
      context: context,
      builder: (context) => IslemEkleDuzenleDialog(islem: islem),
    );

    if (degisiklikYapildi == true) {
      setState(() {});
    }
  }

  // Tarih seçici dialog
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

  // Seçili sekmeye göre doğru sayfayı ve filtreleri gönderen fonksiyon
  Widget _sayfaGetir() {
    switch (_seciliSekme) {
      case 0:
        return AjandaEkrani(aramaMetni: _aramaMetni, filtreTarihi: _filtreTarihi, onEdit: _kayitDialogGoster);
      case 1:
        return TabloEkrani(aramaMetni: _aramaMetni, filtreTarihi: _filtreTarihi, onEdit: _kayitDialogGoster);
      case 2:
        return OzetEkrani(aramaMetni: _aramaMetni, filtreTarihi: _filtreTarihi);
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
            : const Text('İş Takip', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
        actions: [
          // Tarih filtresi aktifse iptal etme butonu (Kırmızı çarpı)
          if (_filtreTarihi != null)
            IconButton(
              icon: const Icon(Icons.clear, color: Colors.redAccent),
              tooltip: 'Tarih Filtresini Temizle',
              onPressed: () => setState(() => _filtreTarihi = null),
            ),
          // Tarih Seçme İkonu
          IconButton(
            icon: Icon(Icons.calendar_month, color: _filtreTarihi != null ? Colors.blue.shade900 : Colors.black),
            tooltip: 'Tarihe Göre Filtrele',
            onPressed: _tarihFiltresiSec,
          ),
          // İsim Arama İkonu
          IconButton(
            icon: Icon(_aramaAktif ? Icons.close : Icons.search, color: Colors.black),
            onPressed: () {
              setState(() {
                _aramaAktif = !_aramaAktif;
                if (!_aramaAktif) _aramaMetni = ''; 
              });
            },
          )
        ],
      ),
      body: _sayfaGetir(),
      floatingActionButton: _seciliSekme != 2
          ? FloatingActionButton(
              backgroundColor: Colors.blue.shade900,
              onPressed: () => _kayitDialogGoster(), // Yeni Kayıt
              child: const Icon(Icons.add, color: Colors.white),
            )
          : null,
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

// -----------------------------------------------------------------------------
// 3. KAYIT EKLEME / DÜZENLEME FORMU
// -----------------------------------------------------------------------------
class IslemEkleDuzenleDialog extends StatefulWidget {
  final Islem? islem;

  const IslemEkleDuzenleDialog({super.key, this.islem});

  @override
  State<IslemEkleDuzenleDialog> createState() => _IslemEkleDuzenleDialogState();
}

class _IslemEkleDuzenleDialogState extends State<IslemEkleDuzenleDialog> {
  late TextEditingController _musteriController;
  late TextEditingController _tutarController;
  late DateTime _seciliTarih;
  late TimeOfDay _seciliSaat;
  late String _seciliKategori;

  @override
  void initState() {
    super.initState();
    _musteriController = TextEditingController(text: widget.islem?.musteriAdi ?? '');
    _tutarController = TextEditingController(text: widget.islem?.tutar.toString() ?? '');
    _seciliTarih = widget.islem?.tarih ?? DateTime.now();
    _seciliSaat = widget.islem != null ? TimeOfDay.fromDateTime(widget.islem!.tarih) : TimeOfDay.now();
    
    // Eğer kategori listede yoksa varsayılanı seç (hata önleme)
    _seciliKategori = kategoriler.contains(widget.islem?.kategori) 
        ? widget.islem!.kategori 
        : kategoriler.first;
  }

  @override
  void dispose() {
    _musteriController.dispose();
    _tutarController.dispose();
    super.dispose();
  }

  Future<void> _kaydet() async {
    if (_musteriController.text.isEmpty || _tutarController.text.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Lütfen isim ve tutar giriniz!')));
      return;
    }

    DateTime birlesikTarih = DateTime(
      _seciliTarih.year,
      _seciliTarih.month,
      _seciliTarih.day,
      _seciliSaat.hour,
      _seciliSaat.minute,
    );

    if (widget.islem == null) {
      islemler.add(Islem(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        tarih: birlesikTarih,
        musteriAdi: _musteriController.text,
        kategori: _seciliKategori,
        tutar: double.tryParse(_tutarController.text) ?? 0,
      ));
    } else {
      widget.islem!.musteriAdi = _musteriController.text;
      widget.islem!.tutar = double.tryParse(_tutarController.text) ?? 0;
      widget.islem!.tarih = birlesikTarih;
      widget.islem!.kategori = _seciliKategori;
    }

    await _islemleriKaydet();
    if (!mounted) return;
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.islem == null ? 'Yeni Kayıt' : 'Kaydı Düzenle'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _musteriController,
              decoration: const InputDecoration(labelText: 'Müşteri Adı / Açıklama'),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _seciliKategori,
              decoration: const InputDecoration(labelText: 'Bölüm'),
              items: kategoriler.map((kat) => DropdownMenuItem(value: kat, child: Text(kat))).toList(),
              onChanged: (deger) => setState(() => _seciliKategori = deger!),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _tutarController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Tutar (TL)'),
            ),
            const Divider(height: 30),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  icon: const Icon(Icons.calendar_today),
                  label: Text('${_seciliTarih.day}/${_seciliTarih.month}/${_seciliTarih.year}'),
                  onPressed: () async {
                    DateTime? secilen = await showDatePicker(
                      context: context,
                      initialDate: _seciliTarih,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                    );
                    if (secilen != null) setState(() => _seciliTarih = secilen);
                  },
                ),
                TextButton.icon(
                  icon: const Icon(Icons.access_time),
                  label: Text('${_seciliSaat.hour.toString().padLeft(2, '0')}:${_seciliSaat.minute.toString().padLeft(2, '0')}'),
                  onPressed: () async {
                    TimeOfDay? secilen = await showTimePicker(
                      context: context,
                      initialTime: _seciliSaat,
                    );
                    if (secilen != null) setState(() => _seciliSaat = secilen);
                  },
                ),
              ],
            )
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('İptal')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade900),
          onPressed: () async {
            await _kaydet();
          },
          child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// 4. GÖRÜNÜM: AJANDA EKRANI
// -----------------------------------------------------------------------------
class AjandaEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;

  const AjandaEkrani({super.key, required this.aramaMetni, this.filtreTarihi, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    DateTime baslangicTarihi = filtreTarihi ?? DateTime.now();

    List<DateTime> gunler = List.generate(15, (index) {
      DateTime gun = DateTime(baslangicTarihi.year, baslangicTarihi.month, baslangicTarihi.day + index);
      return gun;
    });

    List<String> gunlerAdi = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

    return LayoutBuilder(
      builder: (context, constraints) {
        final availableWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 360.0;
        final cardWidth = ((availableWidth - 24) / 2).clamp(0.0, double.infinity);

        return SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List.generate(gunler.length, (index) {
              DateTime gun = gunler[index];

              List<Islem> gununIslemleri = islemler.where((islem) {
                bool tarihUyuyor = islem.tarih.year == gun.year && islem.tarih.month == gun.month && islem.tarih.day == gun.day;
                bool aramaUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
                return tarihUyuyor && aramaUyuyor;
              }).toList();

              String gunAdi = gunlerAdi[gun.weekday - 1];
              bool bosGun = gununIslemleri.isEmpty;

              return SizedBox(
                width: cardWidth,
                child: Card(
                  color: Colors.white,
                  elevation: 1,
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: Colors.blue.shade200, width: 1.2),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: double.infinity,
                        color: Colors.blue.shade900,
                        padding: const EdgeInsets.all(8),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(gunAdi, style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                            Text('${gun.day}/${gun.month}', style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                          ],
                        ),
                      ),
                      if (bosGun)
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: Text('—', style: TextStyle(color: Colors.grey.shade600, fontSize: 13)),
                        )
                      else
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                          child: ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: gununIslemleri.length,
                            separatorBuilder: (_, __) => const SizedBox(height: 4),
                            itemBuilder: (context, itemIndex) {
                              final islem = gununIslemleri[itemIndex];
                              return GestureDetector(
                                onTap: () => onEdit(islem: islem),
                                child: Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.all(6),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.shade50,
                                    border: Border.all(color: Colors.blue.shade100),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${islem.tarih.hour.toString().padLeft(2, '0')}:${islem.tarih.minute.toString().padLeft(2, '0')} - ${islem.musteriAdi}\n(${islem.kategori})',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// 5. GÖRÜNÜM: KAYIT TABLOSU
// -----------------------------------------------------------------------------
class TabloEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;

  const TabloEkrani({super.key, required this.aramaMetni, this.filtreTarihi, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null || (islem.tarih.year == filtreTarihi!.year && islem.tarih.month == filtreTarihi!.month && islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    if (filtrelenmisIslemler.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Henüz kayıt yok.', style: TextStyle(color: Colors.grey, fontSize: 16)),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: filtrelenmisIslemler.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final islem = filtrelenmisIslemler[index];
        final tarihStr = '${islem.tarih.day}/${islem.tarih.month} ${islem.tarih.hour.toString().padLeft(2, '0')}:${islem.tarih.minute.toString().padLeft(2, '0')}';

        return Card(
          shape: RoundedRectangleBorder(
            side: BorderSide(color: Colors.blue.shade100, width: 1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        islem.musteriAdi,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.edit, color: Colors.blue, size: 20),
                      onPressed: () => onEdit(islem: islem),
                      tooltip: 'Düzenle',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 12,
                  runSpacing: 6,
                  children: [
                    Text('Tarih/Saat: $tarihStr', style: const TextStyle(fontSize: 13)),
                    Text('Bölüm: ${islem.kategori}', style: const TextStyle(fontSize: 13)),
                    Text(
                      'Tutar: ${islem.tutar} TL',
                      style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// 6. GÖRÜNÜM: AY SONU ÖZET HESAPLAMA
// -----------------------------------------------------------------------------
class OzetEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;

  const OzetEkrani({super.key, required this.aramaMetni, this.filtreTarihi});

  @override
  Widget build(BuildContext context) {
    Map<String, double> kategoriToplami = {};
    double toplamGelir = 0;

    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null || (islem.tarih.year == filtreTarihi!.year && islem.tarih.month == filtreTarihi!.month && islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    for (var islem in filtrelenmisIslemler) {
      kategoriToplami[islem.kategori] = (kategoriToplami[islem.kategori] ?? 0) + islem.tutar;
      toplamGelir += islem.tutar;
    }

    String tarihBilgisi = filtreTarihi != null 
        ? '${filtreTarihi!.day}/${filtreTarihi!.month}/${filtreTarihi!.year} Tarihli Kazanç' 
        : 'Toplam Kazanılan Ücret';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (aramaMetni.isNotEmpty || filtreTarihi != null) 
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Text(
              'Arama/Tarih Sonuçlarına Göre Filtrelendi', 
              style: TextStyle(color: Colors.blue.shade800, fontWeight: FontWeight.bold)
            ),
          ),
        Card(
          color: Colors.green.shade50,
          child: ListTile(
            title: Text(tarihBilgisi, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
            trailing: Text(
              '$toplamGelir TL', 
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20, color: Colors.green.shade900)
            ),
          ),
        ),
        const SizedBox(height: 15),
        const Text('Bölüm Bazlı Detay', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: Colors.blue)),
        const Divider(),
        ...kategoriToplami.entries.map((e) => ListTile(
          title: Text(e.key),
          leading: const Icon(Icons.check_circle_outline, color: Colors.green),
          trailing: Text('${e.value} TL', style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 15)),
        )),
      ],
    );
  }
}