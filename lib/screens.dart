import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'data.dart';
import 'theme.dart';

// =============================================================================
// GUN DETAY SAYFASI — Notepad-style editor for a single day
// =============================================================================
class GunDetaySayfasi extends StatefulWidget {
  final DateTime gun;
  const GunDetaySayfasi({super.key, required this.gun});

  @override
  State<GunDetaySayfasi> createState() => _GunDetaySayfasiState();
}

class _GunDetaySayfasiState extends State<GunDetaySayfasi> {
  late TextEditingController _textController;
  final FocusNode _focusNode = FocusNode();
  List<ParsedEntry> _parsedEntries = [];

  @override
  void initState() {
    super.initState();

    // Load existing entries for this day
    final gunIslemleri = islemler
        .where((i) =>
            i.tarih.year == widget.gun.year &&
            i.tarih.month == widget.gun.month &&
            i.tarih.day == widget.gun.day)
        .toList()
      ..sort((a, b) => a.tarih.compareTo(b.tarih));

    // Reconstruct notepad text from existing entries
    List<String> lines = gunIslemleri.map((islem) {
      if (islem.rawText.isNotEmpty) return islem.rawText;
      // Backward compat: reconstruct from structured fields
      String line = islem.musteriAdi;
      if (islem.kategori.isNotEmpty &&
          !line.toLowerCase().contains(islem.kategori.toLowerCase())) {
        line += ' ${islem.kategori}';
      }
      if (islem.tutar > 0) line += ' ${islem.tutar.toStringAsFixed(0)}';
      return line;
    }).toList();

    _textController = TextEditingController(text: lines.join('\n'));
    _parseText();

    // Auto-focus keyboard if the day is empty
    if (gunIslemleri.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _focusNode.requestFocus();
      });
    }
  }

  void _parseText() {
    String text = _textController.text;
    List<String> lines = text.split('\n');
    setState(() {
      _parsedEntries = lines
          .where((line) => line.trim().isNotEmpty)
          .map((line) => parseLine(line))
          .toList();
    });
  }

  double get _toplam => _parsedEntries.fold(0.0, (sum, e) => sum + e.tutar);

  Future<void> _kaydet() async {
    // Remove old entries for this day
    islemler.removeWhere((i) =>
        i.tarih.year == widget.gun.year &&
        i.tarih.month == widget.gun.month &&
        i.tarih.day == widget.gun.day);

    // Parse each line and create structured entries
    String text = _textController.text;
    List<String> lines = text.split('\n');
    int lineIndex = 0;

    for (String line in lines) {
      if (line.trim().isEmpty) continue;

      var parsed = parseLine(line);
      islemler.add(Islem(
        id: '${widget.gun.millisecondsSinceEpoch}_$lineIndex',
        tarih: DateTime(
            widget.gun.year, widget.gun.month, widget.gun.day, 9, lineIndex),
        musteriAdi:
            parsed.musteriAdi.isNotEmpty ? parsed.musteriAdi : line.trim(),
        kategori: parsed.kategori,
        tutar: parsed.tutar,
        rawText: line.trim(),
      ));
      lineIndex++;
    }

    await saveData();
  }

  @override
  void dispose() {
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    List<String> gunlerAdi = [
      'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'
    ];
    String gunAdi = gunlerAdi[widget.gun.weekday - 1];
    String tarihStr = DateFormat('d MMMM yyyy', 'tr_TR').format(widget.gun);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          await _kaydet();
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gunAdi,
                  style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      color: Colors.white70)),
              Text(tarihStr,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            if (_parsedEntries.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_toplam.toStringAsFixed(0)} ₺',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF81C784),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: Column(
          children: [
            // ---- Notepad text area ----
            Expanded(
              child: Container(
                margin: EdgeInsets.fromLTRB(
                    12, 12, 12, _parsedEntries.isNotEmpty ? 0 : 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: _parsedEntries.isNotEmpty
                      ? const BorderRadius.vertical(top: Radius.circular(12))
                      : BorderRadius.circular(12),
                  border: Border.all(color: AppColors.border),
                  boxShadow: const [
                    BoxShadow(
                        color: AppColors.cardShadow,
                        blurRadius: 4,
                        offset: Offset(0, 1)),
                  ],
                ),
                child: TextField(
                  controller: _textController,
                  focusNode: _focusNode,
                  maxLines: null,
                  expands: true,
                  textAlignVertical: TextAlignVertical.top,
                  decoration: InputDecoration(
                    hintText:
                        'Her satıra bir kayıt yazın...\n\nÖrnek:\nAhmet Bey cam temizliği 500\nMehmet koltuk yıkama 300',
                    hintStyle: TextStyle(
                        color: Colors.grey.shade400,
                        fontSize: 14,
                        height: 1.6),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.all(16),
                  ),
                  style: const TextStyle(
                      fontSize: 15, height: 1.8, color: AppColors.textPrimary),
                  onChanged: (_) => _parseText(),
                ),
              ),
            ),

            // ---- Live parsed preview panel ----
            if (_parsedEntries.isNotEmpty)
              Container(
                margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark.withValues(alpha: 0.03),
                  borderRadius:
                      const BorderRadius.vertical(bottom: Radius.circular(12)),
                  border: Border.all(color: AppColors.border),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    ..._parsedEntries.map((entry) {
                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            if (entry.kategori.isNotEmpty)
                              Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 6, vertical: 2),
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight
                                      .withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(entry.kategori,
                                    style: const TextStyle(
                                        fontSize: 10,
                                        color: AppColors.primary,
                                        fontWeight: FontWeight.w500)),
                              ),
                            Expanded(
                              child: Text(
                                entry.musteriAdi,
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w500),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (entry.tutar > 0)
                              Text(
                                '${entry.tutar.toStringAsFixed(0)} ₺',
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success),
                              ),
                          ],
                        ),
                      );
                    }),
                    if (_parsedEntries.length > 1)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Container(
                          padding: const EdgeInsets.only(top: 6),
                          decoration: BoxDecoration(
                            border: Border(
                                top: BorderSide(color: Colors.grey.shade300)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('${_parsedEntries.length} kayıt',
                                  style: TextStyle(
                                      fontSize: 12,
                                      color: Colors.grey.shade500)),
                              Text(
                                  'Toplam: ${_toplam.toStringAsFixed(0)} ₺',
                                  style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

// =============================================================================
// GUN DETAY SAYFASI — Full-page notepad editor for a single day
// =============================================================================
class GunDetaySayfasi extends StatefulWidget {
  final DateTime gun;
  const GunDetaySayfasi({super.key, required this.gun});

  @override
  State<GunDetaySayfasi> createState() => _GunDetaySayfasiState();
}

class _GunDetaySayfasiState extends State<GunDetaySayfasi> {
  final List<_KayitVerisi> _kayitlar = [];
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  void _yukle() {
    final gunIslemleri = islemler
        .where((i) =>
            i.tarih.year == widget.gun.year &&
            i.tarih.month == widget.gun.month &&
            i.tarih.day == widget.gun.day)
        .toList()
      ..sort((a, b) => a.tarih.compareTo(b.tarih));

    for (var islem in gunIslemleri) {
      _kayitlar.add(_KayitVerisi(
        islem: islem,
        descController: TextEditingController(text: islem.musteriAdi),
        tutarController: TextEditingController(
          text: islem.tutar > 0 ? islem.tutar.toStringAsFixed(0) : '',
        ),
        saat: TimeOfDay.fromDateTime(islem.tarih),
        detectedKategori: islem.kategori,
      ));
    }
  }

  void _yeniKayitEkle() {
    final now = TimeOfDay.now();
    final yeniIslem = Islem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      tarih: DateTime(
          widget.gun.year, widget.gun.month, widget.gun.day, now.hour, now.minute),
      musteriAdi: '',
      kategori: '',
      tutar: 0,
    );
    islemler.add(yeniIslem);
    setState(() {
      _kayitlar.add(_KayitVerisi(
        islem: yeniIslem,
        descController: TextEditingController(),
        tutarController: TextEditingController(),
        saat: now,
      ));
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  void _kayitSil(int index) {
    final kayit = _kayitlar[index];
    final isim = kayit.descController.text.trim();

    // If entry is empty, delete without confirmation
    if (isim.isEmpty && (double.tryParse(kayit.tutarController.text) ?? 0) == 0) {
      setState(() {
        islemler.remove(kayit.islem);
        kayit.dispose();
        _kayitlar.removeAt(index);
      });
      saveData();
      return;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Kaydı Sil', style: TextStyle(fontWeight: FontWeight.w600)),
        content: Text(
          isim.isNotEmpty
              ? '"$isim" kaydını silmek istediğinizden emin misiniz?'
              : 'Bu kaydı silmek istediğinizden emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('İptal'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () {
              Navigator.pop(ctx);
              setState(() {
                islemler.remove(kayit.islem);
                kayit.dispose();
                _kayitlar.removeAt(index);
              });
              saveData();
            },
            child: const Text('Sil'),
          ),
        ],
      ),
    );
  }

  void _saatDegistir(int index) async {
    final secilen = await showTimePicker(
      context: context,
      initialTime: _kayitlar[index].saat,
    );
    if (secilen != null) {
      setState(() {
        _kayitlar[index].saat = secilen;
        _kayitlar[index].islem.tarih = DateTime(
          widget.gun.year,
          widget.gun.month,
          widget.gun.day,
          secilen.hour,
          secilen.minute,
        );
      });
    }
  }

  void _aciklamaGuncelle(int index, String value) {
    final kayit = _kayitlar[index];
    kayit.islem.musteriAdi = value.trim();
    final detected = autoDetectKategori(value);
    if (detected != kayit.detectedKategori) {
      setState(() {
        kayit.detectedKategori = detected;
        kayit.islem.kategori = detected;
      });
    } else {
      kayit.islem.kategori = detected;
    }
  }

  void _tutarGuncelle(int index, String value) {
    _kayitlar[index].islem.tutar = double.tryParse(value) ?? 0;
    setState(() {}); // Refresh total in app bar
  }

  Future<void> _kaydet() async {
    final bosKayitlar = <_KayitVerisi>[];
    for (var kayit in _kayitlar) {
      kayit.islem.musteriAdi = kayit.descController.text.trim();
      kayit.islem.tutar = double.tryParse(kayit.tutarController.text) ?? 0;
      kayit.islem.tarih = DateTime(
        widget.gun.year,
        widget.gun.month,
        widget.gun.day,
        kayit.saat.hour,
        kayit.saat.minute,
      );
      kayit.islem.kategori = autoDetectKategori(kayit.islem.musteriAdi);

      if (kayit.islem.musteriAdi.isEmpty && kayit.islem.tutar == 0) {
        bosKayitlar.add(kayit);
      }
    }

    for (var bos in bosKayitlar) {
      islemler.remove(bos.islem);
      _kayitlar.remove(bos);
    }

    await saveData();
  }

  @override
  void dispose() {
    for (var kayit in _kayitlar) {
      kayit.dispose();
    }
    _scrollController.dispose();
    super.dispose();
  }

  double get _gunlukToplam {
    double toplam = 0;
    for (var kayit in _kayitlar) {
      toplam += double.tryParse(kayit.tutarController.text) ?? 0;
    }
    return toplam;
  }

  @override
  Widget build(BuildContext context) {
    List<String> gunlerAdi = [
      'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'
    ];
    String gunAdi = gunlerAdi[widget.gun.weekday - 1];
    String tarihStr = DateFormat('d MMMM yyyy', 'tr_TR').format(widget.gun);

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          await _kaydet();
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(gunAdi,
                  style: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w400, color: Colors.white70)),
              Text(tarihStr,
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
            ],
          ),
          actions: [
            if (_kayitlar.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: Center(
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: AppColors.success.withValues(alpha: 0.15),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_gunlukToplam.toStringAsFixed(0)} TL',
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF81C784),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        body: _kayitlar.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.edit_note_rounded, size: 72, color: Colors.grey.shade300),
                    const SizedBox(height: 16),
                    Text(
                      'Henüz kayıt yok',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade500),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Yeni kayıt eklemek için aşağıdaki butona tıklayın',
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                    ),
                  ],
                ),
              )
            : ListView.builder(
                controller: _scrollController,
                padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                itemCount: _kayitlar.length,
                itemBuilder: (context, index) {
                  final kayit = _kayitlar[index];
                  return Container(
                    margin: const EdgeInsets.only(bottom: 8),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: AppColors.border),
                      boxShadow: const [
                        BoxShadow(
                            color: AppColors.cardShadow,
                            blurRadius: 4,
                            offset: Offset(0, 1)),
                      ],
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              // Time button
                              InkWell(
                                onTap: () => _saatDegistir(index),
                                borderRadius: BorderRadius.circular(8),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: AppColors.primaryDark.withValues(alpha: 0.07),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    kayit.saat.format(context),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.primaryDark,
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              // Description field
                              Expanded(
                                child: TextField(
                                  controller: kayit.descController,
                                  decoration: const InputDecoration(
                                    hintText: 'Müşteri adı ve işlem...',
                                    hintStyle: TextStyle(
                                        color: AppColors.textSecondary, fontSize: 14),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  style: const TextStyle(
                                      fontSize: 14, color: AppColors.textPrimary),
                                  onChanged: (value) => _aciklamaGuncelle(index, value),
                                ),
                              ),
                              const SizedBox(width: 8),
                              // Amount field
                              SizedBox(
                                width: 75,
                                child: TextField(
                                  controller: kayit.tutarController,
                                  keyboardType: TextInputType.number,
                                  textAlign: TextAlign.right,
                                  decoration: const InputDecoration(
                                    hintText: '0',
                                    hintStyle: TextStyle(color: AppColors.textSecondary),
                                    suffixText: '₺',
                                    suffixStyle: TextStyle(
                                      color: AppColors.success,
                                      fontSize: 14,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success,
                                  ),
                                  onChanged: (value) => _tutarGuncelle(index, value),
                                ),
                              ),
                              // Delete button
                              SizedBox(
                                width: 32,
                                height: 32,
                                child: IconButton(
                                  icon: Icon(Icons.close_rounded,
                                      size: 17, color: Colors.grey.shade400),
                                  onPressed: () => _kayitSil(index),
                                  padding: EdgeInsets.zero,
                                ),
                              ),
                            ],
                          ),
                          // Auto-detected category chip
                          if (kayit.detectedKategori.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 6, left: 2),
                              child: Container(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: AppColors.primaryLight.withValues(alpha: 0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  kayit.detectedKategori,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    color: AppColors.primary,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: _yeniKayitEkle,
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 2,
          icon: const Icon(Icons.add_rounded),
          label: const Text('Yeni Kayıt', style: TextStyle(fontWeight: FontWeight.w600)),
        ),
      ),
    );
  }
}

// =============================================================================
// AJANDA EKRANI — Calendar-style agenda view
// =============================================================================
class AjandaEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final VoidCallback onDataChanged;

  const AjandaEkrani({
    super.key,
    required this.aramaMetni,
    this.filtreTarihi,
    required this.onDataChanged,
  });

  @override
  Widget build(BuildContext context) {
    DateTime baslangicTarihi = filtreTarihi ?? DateTime.now();
    List<DateTime> gunler =
        List.generate(60, (index) => baslangicTarihi.add(Duration(days: index)));

    List<Widget> gunKartlari = [];
    for (var gun in gunler) {
      List<Islem> gununIslemleri = islemler.where((islem) {
        bool tarihUyuyor = islem.tarih.year == gun.year &&
            islem.tarih.month == gun.month &&
            islem.tarih.day == gun.day;
        bool aramaUyuyor =
            aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
        return tarihUyuyor && aramaUyuyor;
      }).toList();

      if (aramaMetni.isNotEmpty && gununIslemleri.isEmpty) continue;

      gununIslemleri.sort((a, b) => a.tarih.compareTo(b.tarih));

      gunKartlari.add(_GunKarti(
        gun: gun,
        gununIslemleri: gununIslemleri,
        onDataChanged: onDataChanged,
      ));
    }

    if (gunKartlari.isEmpty && aramaMetni.isNotEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.search_off_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'Arama sonucu bulunamadı.',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 15),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(8),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: gunKartlari,
      ),
    );
  }
}

// =============================================================================
// GUN KARTI — Individual day card in the agenda
// =============================================================================
class _GunKarti extends StatelessWidget {
  final DateTime gun;
  final List<Islem> gununIslemleri;
  final VoidCallback onDataChanged;

  const _GunKarti({
    required this.gun,
    required this.gununIslemleri,
    required this.onDataChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cardWidth =
        (MediaQuery.of(context).size.width / 2).clamp(150.0, 300.0) - 12;
    List<String> gunlerAdi = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
    String gunAdi = gunlerAdi[gun.weekday - 1];

    double toplam = gununIslemleri.fold(0.0, (sum, islem) => sum + islem.tutar);

    final now = DateTime.now();
    final bugunMu =
        gun.year == now.year && gun.month == now.month && gun.day == now.day;

    return SizedBox(
      width: cardWidth,
      child: GestureDetector(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => GunDetaySayfasi(gun: gun)),
          );
          onDataChanged();
        },
        child: Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: bugunMu ? AppColors.primaryLight : AppColors.border,
              width: bugunMu ? 2 : 1,
            ),
            boxShadow: const [
              BoxShadow(
                  color: AppColors.cardShadow,
                  blurRadius: 4,
                  offset: Offset(0, 1)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                color: bugunMu ? AppColors.primaryLight : AppColors.primaryDark,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(gunAdi,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            fontSize: 13)),
                    Text(DateFormat('dd/MM').format(gun),
                        style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                            fontSize: 13)),
                  ],
                ),
              ),
              // Content
              if (gununIslemleri.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 20),
                  child: Center(
                    child: Icon(Icons.add_rounded, size: 24, color: Colors.grey.shade300),
                  ),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(8),
                  child: Column(
                    children: [
                      ...gununIslemleri.map((islem) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: Row(
                            children: [
                              Text(
                                DateFormat('HH:mm').format(islem.tarih),
                                style: TextStyle(
                                    fontSize: 10,
                                    color: Colors.grey.shade500,
                                    fontWeight: FontWeight.w500),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: Text(
                                  islem.musteriAdi,
                                  style: const TextStyle(
                                      fontSize: 11, fontWeight: FontWeight.w500),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              Text(
                                '${islem.tutar.toStringAsFixed(0)}₺',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.success),
                              ),
                            ],
                          ),
                        );
                      }),
                      // Daily total
                      if (gununIslemleri.length > 1)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Container(
                            padding: const EdgeInsets.only(top: 4),
                            decoration: BoxDecoration(
                              border:
                                  Border(top: BorderSide(color: Colors.grey.shade200)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                Text(
                                  '${toplam.toStringAsFixed(0)}₺',
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: AppColors.success),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// =============================================================================
// KATEGORIK OZET EKRANI — Records grouped by auto-detected category
// =============================================================================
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
      bool isimUyuyor =
          aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null ||
          (islem.tarih.year == filtreTarihi!.year &&
              islem.tarih.month == filtreTarihi!.month &&
              islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    if (filtrelenmisIslemler.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Filtreyle eşleşen kayıt bulunamadı.',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
          ],
        ),
      );
    }

    // Group by category (entries with no category go under "Diğer")
    Map<String, List<Islem>> kategoriGruplari = {};
    for (var islem in filtrelenmisIslemler) {
      String kategori = islem.kategori.isEmpty ? 'Diğer' : islem.kategori;
      if (!kategoriGruplari.containsKey(kategori)) {
        kategoriGruplari[kategori] = [];
      }
      kategoriGruplari[kategori]!.add(islem);
    }

    // Sort categories by most recent entry
    var siraliKategoriler = kategoriGruplari.keys.toList()
      ..sort((a, b) {
        var sonIslemA = kategoriGruplari[a]!
            .map((e) => e.tarih)
            .reduce((v, e) => v.isAfter(e) ? v : e);
        var sonIslemB = kategoriGruplari[b]!
            .map((e) => e.tarih)
            .reduce((v, e) => v.isAfter(e) ? v : e);
        return sonIslemB.compareTo(sonIslemA);
      });

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: siraliKategoriler.length,
      itemBuilder: (context, index) {
        String kategori = siraliKategoriler[index];
        List<Islem> kategoriIslemleri = kategoriGruplari[kategori]!;

        // Total for this category
        double kategoriToplam =
            kategoriIslemleri.fold(0.0, (sum, i) => sum + i.tutar);

        // Group by month within category
        Map<String, double> aylikToplamlar = {};
        Map<String, int> aylikSayilar = {};
        for (var islem in kategoriIslemleri) {
          String ayYil = DateFormat('MMMM yyyy', 'tr_TR').format(islem.tarih);
          aylikToplamlar[ayYil] = (aylikToplamlar[ayYil] ?? 0) + islem.tutar;
          aylikSayilar[ayYil] = (aylikSayilar[ayYil] ?? 0) + 1;
        }

        var siraliAylar = aylikToplamlar.keys.toList()
          ..sort((a, b) {
            try {
              DateFormat format = DateFormat('MMMM yyyy', 'tr_TR');
              return format.parse(b).compareTo(format.parse(a));
            } catch (e) {
              return 0;
            }
          });

        return Container(
          margin: const EdgeInsets.only(bottom: 8),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
            boxShadow: const [
              BoxShadow(
                  color: AppColors.cardShadow,
                  blurRadius: 4,
                  offset: Offset(0, 1)),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              title: Row(
                children: [
                  Expanded(
                    child: Text(kategori,
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 15)),
                  ),
                  Text(
                    '${kategoriToplam.toStringAsFixed(0)} ₺',
                    style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.bold,
                        fontSize: 15),
                  ),
                ],
              ),
              subtitle: Text(
                '${kategoriIslemleri.length} kayıt',
                style: const TextStyle(
                    color: AppColors.textSecondary, fontSize: 12),
              ),
              childrenPadding:
                  const EdgeInsets.only(left: 16, right: 16, bottom: 8),
              children: siraliAylar.map((ay) {
                final toplam = aylikToplamlar[ay]!;
                final sayi = aylikSayilar[ay]!;
                return InkWell(
                  onTap: () {
                    try {
                      DateTime secilenAy =
                          DateFormat('MMMM yyyy', 'tr_TR').parse(ay);
                      DateTimeRange aralik = DateTimeRange(
                        start: DateTime(secilenAy.year, secilenAy.month, 1),
                        end: DateTime(secilenAy.year, secilenAy.month + 1, 1)
                            .subtract(const Duration(milliseconds: 1)),
                      );
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => OzetDetaySayfasi(
                            tarihAraligi: aralik,
                            title: '$kategori — $ay',
                            onEdit: onEdit,
                          ),
                        ),
                      );
                    } catch (e) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                          content: Text('Detaylar görüntülenemedi.')));
                    }
                  },
                  borderRadius: BorderRadius.circular(8),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(ay,
                                  style: const TextStyle(
                                      fontSize: 14, fontWeight: FontWeight.w500)),
                              Text('$sayi kayıt',
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textSecondary)),
                            ],
                          ),
                        ),
                        Text(
                          '${toplam.toStringAsFixed(0)} ₺',
                          style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w600,
                              fontSize: 14),
                        ),
                        const SizedBox(width: 4),
                        Icon(Icons.chevron_right_rounded,
                            size: 20, color: Colors.grey.shade400),
                      ],
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// TABLO EKRANI — List of individual records
// =============================================================================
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
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor =
          aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);

      bool tarihUyuyor = false;
      if (tarihAraligi != null) {
        tarihUyuyor = islem.tarih.isAfter(tarihAraligi!.start) &&
            islem.tarih.isBefore(tarihAraligi!.end);
      } else if (filtreTarihi != null) {
        tarihUyuyor = islem.tarih.year == filtreTarihi!.year &&
            islem.tarih.month == filtreTarihi!.month &&
            islem.tarih.day == filtreTarihi!.day;
      } else {
        tarihUyuyor = true;
      }

      return isimUyuyor && tarihUyuyor;
    }).toList();

    filtrelenmisIslemler.sort((a, b) => b.tarih.compareTo(a.tarih));

    if (filtrelenmisIslemler.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Filtreyle eşleşen kayıt bulunamadı.',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
          ],
        ),
      );
    }

    // Calculate total
    double toplam = filtrelenmisIslemler.fold(0.0, (sum, i) => sum + i.tutar);

    return Column(
      children: [
        // Total bar
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          decoration: const BoxDecoration(
            color: AppColors.surface,
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${filtrelenmisIslemler.length} kayıt',
                style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                    fontWeight: FontWeight.w500),
              ),
              Text(
                'Toplam: ${toplam.toStringAsFixed(0)} ₺',
                style: const TextStyle(
                    color: AppColors.success,
                    fontSize: 15,
                    fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.all(12),
            itemCount: filtrelenmisIslemler.length,
            separatorBuilder: (_, __) => const SizedBox(height: 6),
            itemBuilder: (context, index) {
              final islem = filtrelenmisIslemler[index];
              final tarihStr = DateFormat('dd/MM/yyyy HH:mm').format(islem.tarih);
              final kategoriStr =
                  islem.kategori.isNotEmpty ? islem.kategori : 'Diğer';

              return Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppColors.border),
                ),
                child: InkWell(
                  onTap: () => onEdit(islem: islem),
                  borderRadius: BorderRadius.circular(10),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                islem.musteriAdi,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w600, fontSize: 14),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  Icon(Icons.access_time_rounded,
                                      size: 13, color: Colors.grey.shade500),
                                  const SizedBox(width: 4),
                                  Text(tarihStr,
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade600)),
                                  const SizedBox(width: 12),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryLight
                                          .withValues(alpha: 0.1),
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(kategoriStr,
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: AppColors.primary,
                                            fontWeight: FontWeight.w500)),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${islem.tutar.toStringAsFixed(0)} ₺',
                          style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.bold,
                              fontSize: 15),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

// =============================================================================
// OZET EKRANI — Monthly and yearly revenue summaries
// =============================================================================
class OzetEkrani extends StatelessWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  final Function({Islem? islem}) onEdit;

  const OzetEkrani(
      {super.key, required this.aramaMetni, this.filtreTarihi, required this.onEdit});

  @override
  Widget build(BuildContext context) {
    List<Islem> filtrelenmisIslemler = islemler.where((islem) {
      bool isimUyuyor =
          aramaMetni.isEmpty || islem.musteriAdi.toLowerCase().contains(aramaMetni);
      bool tarihUyuyor = filtreTarihi == null ||
          (islem.tarih.year == filtreTarihi!.year &&
              islem.tarih.month == filtreTarihi!.month &&
              islem.tarih.day == filtreTarihi!.day);
      return isimUyuyor && tarihUyuyor;
    }).toList();

    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Container(
            color: AppColors.surface,
            child: const TabBar(
              labelColor: AppColors.primaryDark,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.primaryDark,
              indicatorWeight: 2.5,
              labelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
              unselectedLabelStyle:
                  const TextStyle(fontWeight: FontWeight.w400, fontSize: 14),
              tabs: const [
                Tab(text: 'Aylık Özet'),
                Tab(text: 'Yıllık Özet'),
              ],
            ),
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
    Map<String, int> aylikSayilar = {};
    for (var islem in islemler) {
      String ayYil = DateFormat('MMMM yyyy').format(islem.tarih);
      aylikToplamlar[ayYil] = (aylikToplamlar[ayYil] ?? 0) + islem.tutar;
      aylikSayilar[ayYil] = (aylikSayilar[ayYil] ?? 0) + 1;
    }

    if (aylikToplamlar.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bar_chart_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Bu dönem için gelir kaydı yok.',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
          ],
        ),
      );
    }

    List<String> aylar = aylikToplamlar.keys.toList()
      ..sort((a, b) {
        try {
          DateFormat format = DateFormat('MMMM yyyy', 'tr_TR');
          return format.parse(b).compareTo(format.parse(a));
        } catch (e) {
          return 0;
        }
      });

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: aylar.length,
      itemBuilder: (context, index) {
        String ay = aylar[index];
        double toplam = aylikToplamlar[ay]!;
        int sayi = aylikSayilar[ay]!;

        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: InkWell(
            onTap: () {
              try {
                DateTime secilenAy = DateFormat('MMMM yyyy', 'tr_TR').parse(ay);
                DateTimeRange aralik = DateTimeRange(
                  start: DateTime(secilenAy.year, secilenAy.month, 1),
                  end: DateTime(secilenAy.year, secilenAy.month + 1, 1),
                );
                Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (context) => OzetDetaySayfasi(
                            tarihAraligi: aralik, title: ay, onEdit: onEdit)));
              } catch (e) {
                // ignore
              }
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ay,
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('$sayi kayıt',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  Text(
                    '${toplam.toStringAsFixed(0)} ₺',
                    style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: Colors.grey.shade400),
                ],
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
    Map<int, int> yillikSayilar = {};
    for (var islem in islemler) {
      yillikToplamlar[islem.tarih.year] =
          (yillikToplamlar[islem.tarih.year] ?? 0) + islem.tutar;
      yillikSayilar[islem.tarih.year] =
          (yillikSayilar[islem.tarih.year] ?? 0) + 1;
    }

    if (yillikToplamlar.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.bar_chart_rounded, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text('Bu dönem için gelir kaydı yok.',
                style: TextStyle(color: Colors.grey.shade500, fontSize: 15)),
          ],
        ),
      );
    }

    List<int> yillar = yillikToplamlar.keys.toList()
      ..sort((a, b) => b.compareTo(a));

    return ListView.builder(
      padding: const EdgeInsets.all(10),
      itemCount: yillar.length,
      itemBuilder: (context, index) {
        int yil = yillar[index];
        double toplam = yillikToplamlar[yil]!;
        int sayi = yillikSayilar[yil]!;

        return Container(
          margin: const EdgeInsets.only(bottom: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: AppColors.border),
          ),
          child: InkWell(
            onTap: () {
              DateTimeRange aralik = DateTimeRange(
                start: DateTime(yil, 1, 1),
                end: DateTime(yil + 1, 1, 1),
              );
              Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => OzetDetaySayfasi(
                          tarihAraligi: aralik,
                          title: '$yil Yılı',
                          onEdit: onEdit)));
            },
            borderRadius: BorderRadius.circular(10),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('$yil Yılı',
                            style: const TextStyle(
                                fontWeight: FontWeight.w600, fontSize: 15)),
                        const SizedBox(height: 2),
                        Text('$sayi kayıt',
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textSecondary)),
                      ],
                    ),
                  ),
                  Text(
                    '${toplam.toStringAsFixed(0)} ₺',
                    style: const TextStyle(
                        color: AppColors.success,
                        fontWeight: FontWeight.bold,
                        fontSize: 16),
                  ),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      size: 20, color: Colors.grey.shade400),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

// =============================================================================
// OZET DETAY SAYFASI — Detail page for a date range
// =============================================================================
class OzetDetaySayfasi extends StatelessWidget {
  final DateTimeRange tarihAraligi;
  final String title;
  final Function({Islem? islem}) onEdit;

  const OzetDetaySayfasi(
      {super.key,
      required this.tarihAraligi,
      required this.title,
      required this.onEdit});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: AppColors.primaryDark,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: TabloEkrani(
        aramaMetni: '',
        tarihAraligi: tarihAraligi,
        onEdit: onEdit,
      ),
    );
  }
}