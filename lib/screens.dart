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
  bool _isPopping = false;

  void _saveAndClose() {
    if (_isPopping) return;
    _isPopping = true;
    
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

    // Fire and forget save
    saveData();
    
    // Close screen
    if (mounted) {
      Navigator.of(context).pop();
    }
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
    String tarihStr = DateFormat('dd MMMM yyyy', 'tr_TR').format(widget.gun);

    return PopScope(
      canPop: true,
      onPopInvokedWithResult: (didPop, result) {
        if (didPop) return;
      },
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          backgroundColor: AppColors.primaryDark,
          foregroundColor: Colors.white,
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: () => _saveAndClose(),
          ),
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
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              margin: const EdgeInsets.only(right: 8),
                              decoration: BoxDecoration(
                                color: entry.kategori.isNotEmpty
                                    ? AppColors.primaryLight.withValues(alpha: 0.1)
                                    : Colors.orange.withValues(alpha: 0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (entry.kategori.isEmpty)
                                    const Padding(
                                      padding: EdgeInsets.only(right: 4),
                                      child: Icon(Icons.warning_amber_rounded, size: 12, color: Colors.orange),
                                    ),
                                  Text(
                                    entry.kategori.isNotEmpty ? entry.kategori : 'Diğer',
                                    style: TextStyle(
                                      fontSize: 10,
                                      color: entry.kategori.isNotEmpty ? AppColors.primary : Colors.orange.shade700,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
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

  IconData _getKategoriIcon(String kategori) {
    String lower = kategori.toLowerCase();
    if (lower.contains('cam')) return Icons.cleaning_services_rounded;
    if (lower.contains('koltuk') || lower.contains('yatak')) return Icons.chair_rounded;
    if (lower.contains('daire') || lower.contains('ev')) return Icons.home_rounded;
    if (lower.contains('tekne')) return Icons.directions_boat_rounded;
    if (lower.contains('yıkama') || lower.contains('yikama')) return Icons.water_drop_rounded;
    if (lower.contains('ilaçlama') || lower.contains('ilaclama')) return Icons.bug_report_rounded;
    if (lower.contains('bakım') || lower.contains('bakim')) return Icons.build_rounded;
    return Icons.category_rounded;
  }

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
    double genelToplam = 0;
    for (var islem in filtrelenmisIslemler) {
      String kategori = islem.kategori.isEmpty ? 'Diğer' : islem.kategori;
      if (!kategoriGruplari.containsKey(kategori)) {
        kategoriGruplari[kategori] = [];
      }
      kategoriGruplari[kategori]!.add(islem);
      genelToplam += islem.tutar;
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

    return Column(
      children: [
        // Summary Header
        Container(
          padding: const EdgeInsets.all(16),
          decoration: const BoxDecoration(
            color: AppColors.primaryDark,
            boxShadow: [
              BoxShadow(
                  color: AppColors.cardShadow,
                  blurRadius: 4,
                  offset: Offset(0, 2)),
            ],
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Toplam Kayıt',
                      style: TextStyle(color: Colors.white70, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text('${filtrelenmisIslemler.length} İşlem',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold)),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.success.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.success.withValues(alpha: 0.3)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('Genel Toplam',
                        style: TextStyle(
                            color: Color(0xFF81C784),
                            fontSize: 12,
                            fontWeight: FontWeight.w500)),
                    Text(
                      '${genelToplam.toStringAsFixed(0)} ₺',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        // List of Categories
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: siraliKategoriler.length,
            itemBuilder: (context, index) {
              String kategori = siraliKategoriler[index];
              List<Islem> kategoriIslemleri = kategoriGruplari[kategori]!;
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
                margin: const EdgeInsets.only(bottom: 12),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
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
                    tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    leading: Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.primaryLight.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(_getKategoriIcon(kategori),
                          color: AppColors.primary, size: 24),
                    ),
                    title: Row(
                      children: [
                        Expanded(
                          child: Text(kategori,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                        ),
                        Text(
                          '${kategoriToplam.toStringAsFixed(0)} ₺',
                          style: const TextStyle(
                              color: AppColors.success,
                              fontWeight: FontWeight.w900,
                              fontSize: 16),
                        ),
                      ],
                    ),
                    subtitle: Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        '${kategoriIslemleri.length} işlem',
                        style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13,
                            fontWeight: FontWeight.w500),
                      ),
                    ),
                    childrenPadding:
                        const EdgeInsets.only(left: 16, right: 16, bottom: 12),
                    children: siraliAylar.map((ay) {
                      final toplam = aylikToplamlar[ay]!;
                      final sayi = aylikSayilar[ay]!;
                      return Container(
                        margin: const EdgeInsets.only(top: 6),
                        decoration: BoxDecoration(
                          color: AppColors.background,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: InkWell(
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
                          borderRadius: BorderRadius.circular(10),
                          child: Padding(
                            padding:
                                const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(ay,
                                          style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                              color: AppColors.textPrimary)),
                                      const SizedBox(height: 2),
                                      Text('$sayi işlem',
                                          style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textSecondary,
                                              fontWeight: FontWeight.w500)),
                                    ],
                                  ),
                                ),
                                Text(
                                  '${toplam.toStringAsFixed(0)} ₺',
                                  style: const TextStyle(
                                      color: AppColors.success,
                                      fontWeight: FontWeight.w700,
                                      fontSize: 15),
                                ),
                                const SizedBox(width: 8),
                                Icon(Icons.arrow_forward_ios_rounded,
                                    size: 14, color: Colors.grey.shade400),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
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
