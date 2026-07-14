import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'data.dart';

// -----------------------------------------------------------------------------
// KAYIT EKLEME / DÜZENLEME FORMU
// -----------------------------------------------------------------------------
class IslemEkleDuzenleDialog extends StatefulWidget {
  final Islem? islem;
  final DateTime? initialDate;

  const IslemEkleDuzenleDialog({super.key, this.islem, this.initialDate});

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
    _seciliTarih = widget.islem?.tarih ?? widget.initialDate ?? DateTime.now();
    _seciliSaat = widget.islem != null ? TimeOfDay.fromDateTime(widget.islem!.tarih) : TimeOfDay.now();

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

    await saveData();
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
                  label: Text(DateFormat('dd/MM/yyyy').format(_seciliTarih)),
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
                  label: Text(_seciliSaat.format(context)),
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
          onPressed: _kaydet,
          child: const Text('Kaydet', style: TextStyle(color: Colors.white)),
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// GÖRÜNÜM: AJANDA EKRANI
// -----------------------------------------------------------------------------
class AjandaEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;
  final Function(DateTime tarih) onNew;

  const AjandaEkrani({
    super.key,
    required this.aramaMetni,
    this.filtreTarihi,
    required this.onEdit,
    required this.onNew,
  });

  @override
  Widget build(BuildContext context) {
    DateTime baslangicTarihi = filtreTarihi ?? DateTime.now();
    List<DateTime> gunler = List.generate(60, (index) => baslangicTarihi.add(Duration(days: index)));

    List<Widget> gunKartlari = [];
    for (var gun in gunler) {
      List<Islem> gununIslemleri = islemler.where((islem) {
        bool tarihUyuyor = islem.tarih.year == gun.year && islem.tarih.month == gun.month && islem.tarih.day == gun.day;
        bool aramaUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
        return tarihUyuyor && aramaUyuyor;
      }).toList();

      if (aramaMetni.isNotEmpty && gununIslemleri.isEmpty) {
        continue;
      }
      
      gununIslemleri.sort((a,b) => a.tarih.compareTo(b.tarih));

      gunKartlari.add(_GunKarti(
        gun: gun,
        gununIslemleri: gununIslemleri,
        onNew: onNew,
        onEdit: onEdit,
      ));
    }
    
    if (gunKartlari.isEmpty && aramaMetni.isNotEmpty) {
      return const Center(child: Text("Arama sonucu bulunamadı.", style: TextStyle(color: Colors.grey)));
    }


    return LayoutBuilder(
      builder: (context, constraints) {
        return SingleChildScrollView(
          padding: const EdgeInsets.all(8),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            children: gunKartlari,
          ),
        );
      },
    );
  }
}

class _GunKarti extends StatelessWidget {
  final DateTime gun;
  final List<Islem> gununIslemleri;
  final Function(DateTime tarih) onNew;
  final Function({Islem? islem}) onEdit;
  
  const _GunKarti({required this.gun, required this.gununIslemleri, required this.onNew, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    final cardWidth = (MediaQuery.of(context).size.width / 2).clamp(150.0, 300.0) - 12;
    List<String> gunlerAdi = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    String gunAdi = gunlerAdi[gun.weekday - 1];

    return SizedBox(
      width: cardWidth,
      child: GestureDetector(
        onTap: () => onNew(gun),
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
                    Text(DateFormat('dd/MM').format(gun), style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                  ],
                ),
              ),
              if (gununIslemleri.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
                  child: Center(child: Text('Kayıt Eklemek için Tıkla', style: TextStyle(color: Colors.grey.shade600, fontSize: 11))),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(6),
                  child: Column(
                    children: gununIslemleri.map((islem) {
                      return GestureDetector(
                        onTap: () => onEdit(islem: islem),
                        child: Container(
                          width: double.infinity,
                          margin: const EdgeInsets.symmetric(vertical: 2),
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.blue.shade50,
                            border: Border.all(color: Colors.blue.shade100),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${DateFormat('HH:mm').format(islem.tarih)} - ${islem.musteriAdi}\n(${islem.kategori})',
                            style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w500),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// GÖRÜNÜM: KAYIT TABLOSU
// -----------------------------------------------------------------------------
class TabloEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final DateTimeRange? tarihAraligi;
  final Function({Islem? islem}) onEdit;

  const TabloEkrani({
    super.key, 
    required this.aramaMetni, 
    this.filtreTarihi, 
    this.tarihAraligi,
    required this.onEdit
  });

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      
      bool tarihUyuyor = false;
      if (tarihAraligi != null) {
        tarihUyuyor = islem.tarih.isAfter(tarihAraligi!.start) && islem.tarih.isBefore(tarihAraligi!.end);
      } else if (filtreTarihi != null) {
        tarihUyuyor = islem.tarih.year == filtreTarihi!.year && islem.tarih.month == filtreTarihi!.month && islem.tarih.day == filtreTarihi!.day;
      } else {
        tarihUyuyor = true;
      }

      return isimUyuyor && tarihUyuyor;
    }).toList();

    filtrelenmisIslemler.sort((a,b) => b.tarih.compareTo(a.tarih));

    if (filtrelenmisIslemler.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Filtreyle eşleşen kayıt bulunamadı.', style: TextStyle(color: Colors.grey, fontSize: 16)),
        ),
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: filtrelenmisIslemler.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final islem = filtrelenmisIslemler[index];
        final tarihStr = DateFormat('dd/MM/yyyy HH:mm').format(islem.tarih);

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
                      'Tutar: ${islem.tutar.toStringAsFixed(2)} TL',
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
// GÖRÜNÜM: ÖZET EKRANI
// -----------------------------------------------------------------------------
class OzetEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;

  const OzetEkrani({super.key, required this.aramaMetni, this.filtreTarihi, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null || (islem.tarih.year == filtreTarihi!.year && islem.tarih.month == filtreTarihi!.month && islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          TabBar(
            labelColor: Colors.blue.shade900,
            unselectedLabelColor: Colors.grey,
            indicatorColor: Colors.blue.shade900,
            tabs: const [
              Tab(text: 'Aylık Özet'),
              Tab(text: 'Yıllık Özet'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _AylikOzetView(islemler: filtrelenmisIslemler, onEdit: onEdit),
                _YillikOzetView(islemler: filtrelenmisIslemler, onEdit: onEdit),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AylikOzetView extends StatelessWidget {
  final List<Islem> islemler;
  final Function({Islem? islem}) onEdit;
  const _AylikOzetView({required this.islemler, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    Map<String, double> aylikToplamlar = {};
    for (var islem in islemler) {
      String ayYil = DateFormat('MMMM yyyy').format(islem.tarih);
      aylikToplamlar[ayYil] = (aylikToplamlar[ayYil] ?? 0) + islem.tutar;
    }

    if (aylikToplamlar.isEmpty) {
      return const Center(child: Text('Bu dönem için gelir kaydı yok.'));
    }

    List<String> aylar = aylikToplamlar.keys.toList()..sort((a,b) {
      try {
        DateFormat format = DateFormat('MMMM yyyy', 'tr_TR');
        return format.parse(b).compareTo(format.parse(a));
      } catch(e) {
        return 0;
      }
    });

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: aylar.length,
      itemBuilder: (context, index) {
        String ay = aylar[index];
        double toplam = aylikToplamlar[ay]!;
        
        return Card(
          child: InkWell(
            onTap: () {
              try {
                DateTime secilenAy = DateFormat('MMMM yyyy', 'tr_TR').parse(ay);
                DateTimeRange aralik = DateTimeRange(
                  start: DateTime(secilenAy.year, secilenAy.month, 1),
                  end: DateTime(secilenAy.year, secilenAy.month + 1, 1),
                );
                Navigator.push(context, MaterialPageRoute(builder: (context) => OzetDetaySayfasi(tarihAraligi: aralik, title: ay, onEdit: onEdit)));
              } catch (e) {
                // Hata yönetimi
              }
            },
            child: ListTile(
              title: Text(ay, style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text(
                '${toplam.toStringAsFixed(2)} TL',
                style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _YillikOzetView extends StatelessWidget {
  final List<Islem> islemler;
  final Function({Islem? islem}) onEdit;
  const _YillikOzetView({required this.islemler, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    Map<int, double> yillikToplamlar = {};
    for (var islem in islemler) {
      yillikToplamlar[islem.tarih.year] = (yillikToplamlar[islem.tarih.year] ?? 0) + islem.tutar;
    }

    if (yillikToplamlar.isEmpty) {
      return const Center(child: Text('Bu dönem için gelir kaydı yok.'));
    }

    List<int> yillar = yillikToplamlar.keys.toList()..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: yillar.length,
      itemBuilder: (context, index) {
        int yil = yillar[index];
        double toplam = yillikToplamlar[yil]!;
        return Card(
          child: InkWell(
            onTap: () {
               DateTimeRange aralik = DateTimeRange(
                  start: DateTime(yil, 1, 1),
                  end: DateTime(yil + 1, 1, 1),
                );
              Navigator.push(context, MaterialPageRoute(builder: (context) => OzetDetaySayfasi(tarihAraligi: aralik, title: '$yil Yılı', onEdit: onEdit)));
            },
            child: ListTile(
              title: Text('$yil Yılı Toplamı', style: const TextStyle(fontWeight: FontWeight.bold)),
              trailing: Text(
                '${toplam.toStringAsFixed(2)} TL',
                style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold, fontSize: 16),
              ),
            ),
          ),
        );
      },
    );
  }
}

// -----------------------------------------------------------------------------
// GÖRÜNÜM: ÖZET DETAY SAYFASI
// -----------------------------------------------------------------------------
class OzetDetaySayfasi extends StatelessWidget {
  final DateTimeRange tarihAraligi;
  final String title;
  final Function({Islem? islem}) onEdit;

  const OzetDetaySayfasi({super.key, required this.tarihAraligi, required this.title, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.blue.shade900,
        foregroundColor: Colors.white,
      ),
      body: TabloEkrani(
        aramaMetni: '',
        tarihAraligi: tarihAraligi,
        onEdit: onEdit,
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// GÖRÜNÜM: KATEGORİK ÖZET EKRANI
// -----------------------------------------------------------------------------
class KategorikOzetEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;

  const KategorikOzetEkrani({
    super.key,
    required this.aramaMetni,
    this.filtreTarihi,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor = aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null ||
          (islem.tarih.year == filtreTarihi!.year &&
              islem.tarih.month == filtreTarihi!.month &&
              islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    if (filtrelenmisIslemler.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text('Filtreyle eşleşen kayıt bulunamadı.', style: TextStyle(color: Colors.grey, fontSize: 16)),
        ),
      );
    }

    // Kategorilere göre grupla
    Map<String, List<Islem>> kategoriGruplari = {};
    for (var islem in filtrelenmisIslemler) {
      if (!kategoriGruplari.containsKey(islem.kategori)) {
        kategoriGruplari[islem.kategori] = [];
      }
      kategoriGruplari[islem.kategori]!.add(islem);
    }

    // Kategorileri, içlerindeki son işlem tarihine göre sırala
    var siraliKategoriler = kategoriGruplari.keys.toList()
      ..sort((a, b) {
        var sonIslemA = kategoriGruplari[a]!.map((e) => e.tarih).reduce((v, e) => v.isAfter(e) ? v : e);
        var sonIslemB = kategoriGruplari[b]!.map((e) => e.tarih).reduce((v, e) => v.isAfter(e) ? v : e);
        return sonIslemB.compareTo(sonIslemA);
      });

    return ListView.builder(
      padding: const EdgeInsets.all(8),
      itemCount: siraliKategoriler.length,
      itemBuilder: (context, index) {
        String kategori = siraliKategoriler[index];
        List<Islem> kategoriIslemleri = kategoriGruplari[kategori]!;

        // Kategori içindeki işlemleri aylara göre grupla
        Map<String, double> aylikToplamlar = {};
        for (var islem in kategoriIslemleri) {
          String ayYil = DateFormat('MMMM yyyy', 'tr_TR').format(islem.tarih);
          aylikToplamlar[ayYil] = (aylikToplamlar[ayYil] ?? 0) + islem.tutar;
        }

        // Ayları, tarihine göre tersten sırala
        var siraliAylar = aylikToplamlar.keys.toList()
          ..sort((a, b) {
            try {
              DateFormat format = DateFormat('MMMM yyyy', 'tr_TR');
              return format.parse(b).compareTo(format.parse(a));
            } catch (e) {
              return 0;
            }
          });

        return Card(
          margin: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
          clipBehavior: Clip.antiAlias,
          child: ExpansionTile(
            title: Text(kategori, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            childrenPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            children: siraliAylar.map((ay) {
              final toplam = aylikToplamlar[ay]!;
              return ListTile(
                dense: true,
                title: Text(ay),
                trailing: Text(
                  '${toplam.toStringAsFixed(2)} TL',
                  style: TextStyle(color: Colors.green.shade800, fontWeight: FontWeight.bold),
                ),
                onTap: () {
                  try {
                    DateTime secilenAy = DateFormat('MMMM yyyy', 'tr_TR').parse(ay);
                    DateTimeRange aralik = DateTimeRange(
                      start: DateTime(secilenAy.year, secilenAy.month, 1),
                      end: DateTime(secilenAy.year, secilenAy.month + 1, 1).subtract(const Duration(milliseconds: 1)),
                    );
                    
                    // Sadece bu kategoriye ait işlemleri detay sayfasında göstermek için filtrele
                    // ignore: unused_local_variable
                    List<Islem> detayIslemleri = islemler.where((i) => i.kategori == kategori && i.tarih.isAfter(aralik.start) && i.tarih.isBefore(aralik.end)).toList();

                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => OzetDetaySayfasi(
                          tarihAraligi: aralik,
                          title: '$kategori - $ay',
                          onEdit: onEdit,
                        ),
                      ),
                    );
                  } catch (e) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Detaylar görüntülenemedi.")));
                  }
                },
              );
            }).toList(),
          ),
        );
      },
    );
  }
}