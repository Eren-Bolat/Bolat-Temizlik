import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'data.dart';
import 'theme.dart';

class AjandaEkrani extends StatefulWidget {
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
  State<AjandaEkrani> createState() => _AjandaEkraniState();
}

class _AjandaEkraniState extends State<AjandaEkrani> {
  late ScrollController _scrollController;
  final int _todayIndex = 365;
  late List<DateTime> _days;

  @override
  void initState() {
    super.initState();
    _scrollController = ScrollController();
    DateTime today = DateTime.now();
    _days = List.generate(730, (index) => today.subtract(Duration(days: 365 - index)));
    
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients && mounted) {
        double screenWidth = MediaQuery.of(context).size.width - 16; // 8 padding on each side
        int crossAxisCount = (screenWidth / 220.0).ceil();
        // Ensure at least 1 column to avoid division by zero
        if (crossAxisCount < 1) crossAxisCount = 1;
        
        int rowIndex = _todayIndex ~/ crossAxisCount;
        double offset = rowIndex * (210.0 + 8.0); // mainAxisExtent + mainAxisSpacing
        _scrollController.jumpTo(offset);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 220,
        mainAxisSpacing: 8,
        crossAxisSpacing: 8,
        mainAxisExtent: 210,
      ),
      itemCount: _days.length,
      itemBuilder: (context, index) {
        DateTime day = _days[index];
        return _GunDefteri(
          gun: day,
          onDataChanged: widget.onDataChanged,
        );
      },
    );
  }
}

class _GunDefteri extends StatefulWidget {
  final DateTime gun;
  final VoidCallback onDataChanged;

  const _GunDefteri({required this.gun, required this.onDataChanged});

  @override
  State<_GunDefteri> createState() => _GunDefteriState();
}

class _GunDefteriState extends State<_GunDefteri> {
  late List<TextEditingController> _controllers;

  @override
  void initState() {
    super.initState();
    _controllers = List.generate(5, (_) => TextEditingController());
    _loadData();
  }

  void _loadData() {
    String dateKey = DateFormat('yyyy-MM-dd').format(widget.gun);
    if (ajandaNotlari.containsKey(dateKey)) {
      List<String> lines = (ajandaNotlari[dateKey] as String).split('\n');
      for (int i = 0; i < 5 && i < lines.length; i++) {
        _controllers[i].text = lines[i];
      }
    }
  }

  void _saveData() {
    String dateKey = DateFormat('yyyy-MM-dd').format(widget.gun);
    List<String> lines = _controllers.map((c) => c.text).toList();
    
    // Remove empty trailing lines
    while(lines.isNotEmpty && lines.last.isEmpty) {
      lines.removeLast();
    }
    
    if (lines.isEmpty) {
      ajandaNotlari.remove(dateKey);
    } else {
      ajandaNotlari[dateKey] = lines.join('\n');
    }
    saveData();
    widget.onDataChanged();
  }

  @override
  Widget build(BuildContext context) {
    String gunAdi = DateFormat('EEEE', 'tr_TR').format(widget.gun);
    String tarih = DateFormat('dd.MM.yyyy').format(widget.gun);
    
    bool isToday = widget.gun.year == DateTime.now().year && widget.gun.month == DateTime.now().month && widget.gun.day == DateTime.now().day;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: isToday ? AppColors.primaryLight : Colors.grey.shade600, width: isToday ? 2 : 1),
        boxShadow: [
          BoxShadow(color: AppColors.cardShadow, blurRadius: 4, offset: const Offset(0, 2))
        ]
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              color: isToday ? AppColors.primaryLight : AppColors.primaryDark,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(10)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(gunAdi, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
                Text(tarih, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w500, fontSize: 13)),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8, right: 8, bottom: 4),
            child: Column(
              children: List.generate(5, (index) {
                return TextField(
                  controller: _controllers[index],
                  style: TextStyle(color: AppColors.textPrimary, fontSize: 14),
                  decoration: InputDecoration(
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 6),
                    enabledBorder: UnderlineInputBorder(borderSide: BorderSide(color: Colors.grey.shade600, width: 1.5)),
                    focusedBorder: UnderlineInputBorder(borderSide: BorderSide(color: AppColors.primaryLight, width: 2)),
                  ),
                  onChanged: (_) => _saveData(),
                );
              }),
            ),
          )
        ],
      ),
    );
  }
}
