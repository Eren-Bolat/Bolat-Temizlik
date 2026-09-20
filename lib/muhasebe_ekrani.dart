import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'data.dart';
import 'theme.dart';

class MuhasebeEkrani extends StatefulWidget {
  final String aramaMetni;
  final DateTime? filtreTarihi;
  
  const MuhasebeEkrani({super.key, required this.aramaMetni, this.filtreTarihi});
  
  @override
  State<MuhasebeEkrani> createState() => _MuhasebeEkraniState();
}

class _MuhasebeEkraniState extends State<MuhasebeEkrani> {
  DateTime _currentMonth = DateTime.now();
  List<String> _columns = ["Tarih", "Müşteri", "İşlem", "Tutar"];
  List<List<String>> _rows = [];

  String get _monthKey => '${_currentMonth.year}-${_currentMonth.month.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadMonthData();
  }

  void _loadMonthData() {
    int daysInMonth = DateTime(_currentMonth.year, _currentMonth.month + 1, 0).day;
    
    if (excelData.containsKey(_monthKey)) {
      var data = excelData[_monthKey] as Map;
      _columns = List<String>.from(data['columns'] ?? ["Tarih", "Müşteri", "İşlem", "Tutar"]);
      var savedRows = data['rows'] as List?;
      if (savedRows != null && savedRows.isNotEmpty) {
        _rows = savedRows.map((r) => List<String>.from(r)).toList();
      } else {
        _populateInitialRows(daysInMonth);
      }
    } else {
      _columns = ["Tarih", "Müşteri", "İşlem", "Tutar"];
      _populateInitialRows(daysInMonth);
    }
    
    _ensureEmptyRowAtBottom();
  }

  void _populateInitialRows(int daysInMonth) {
    _rows = List.generate(daysInMonth, (i) {
      List<String> row = List.filled(_columns.length, "");
      return row;
    });
  }

  void _ensureEmptyRowAtBottom() {
    bool isLastRowEmpty = _rows.isNotEmpty && _rows.last.every((element) => element.trim().isEmpty);
    if (!isLastRowEmpty) {
      _rows.add(List.filled(_columns.length, ""));
    }
  }

  void _saveData() {
    excelData[_monthKey] = {
      'columns': _columns,
      'rows': _rows,
    };
    saveData();
  }
  
  void _changeMonth(int delta) {
    setState(() {
      _saveData();
      _currentMonth = DateTime(_currentMonth.year, _currentMonth.month + delta, 1);
      _loadMonthData();
    });
  }

  double get _monthTotal {
    double total = 0;
    for (var r in _rows) {
      if (r.length > 3) {
        total += double.tryParse(r[3]) ?? 0;
      }
    }
    return total;
  }

  double get _yearTotal {
    double total = 0;
    String yearStr = _currentMonth.year.toString();
    excelData.forEach((key, value) {
      if (key.startsWith(yearStr)) {
        var rows = value['rows'] as List?;
        if (rows != null) {
          for (var r in rows) {
            if (r.length > 3) {
              total += double.tryParse(r[3].toString()) ?? 0;
            }
          }
        }
      }
    });
    return total;
  }

  Map<String, double> get _categoryTotals {
    Map<String, double> totals = {};
    for (var islem in islemler) {
      if (islem.tarih.year == _currentMonth.year && islem.tarih.month == _currentMonth.month) {
        if (islem.tutar > 0) {
          totals[islem.kategori] = (totals[islem.kategori] ?? 0) + islem.tutar;
        }
      }
    }
    return totals;
  }

  @override
  Widget build(BuildContext context) {
    double currentYearTotal = _yearTotal;
    
    return Column(
      children: [
        Container(
          padding: const EdgeInsets.all(16),
          color: AppColors.primaryDark,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.arrow_back_ios, color: Colors.white, size: 18),
                onPressed: () => _changeMonth(-1),
              ),
              Column(
                children: [
                  Text(
                    DateFormat('MMMM yyyy', 'tr_TR').format(_currentMonth),
                    style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "Ay Toplamı: ${_monthTotal.toStringAsFixed(0)} ₺ | Yıl: ${currentYearTotal.toStringAsFixed(0)} ₺",
                    style: const TextStyle(color: Colors.greenAccent, fontSize: 14, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.arrow_forward_ios, color: Colors.white, size: 18),
                onPressed: () => _changeMonth(1),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.vertical,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Table(
                    border: TableBorder.all(color: AppColors.border, width: 1),
                    defaultColumnWidth: const FixedColumnWidth(100.0),
                    columnWidths: const {
                      0: FixedColumnWidth(80.0), // Tarih
                      1: FixedColumnWidth(150.0), // Müşteri
                      2: FixedColumnWidth(150.0), // İşlem
                      3: FixedColumnWidth(90.0),  // Tutar
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: AppColors.primary),
                        children: _columns.map((c) => Padding(
                          padding: const EdgeInsets.all(8.0),
                          child: Text(c, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
                        )).toList(),
                      ),
                      for (int r = 0; r < _rows.length; r++)
                        TableRow(
                          children: List.generate(_columns.length, (c) {
                            return Padding(
                              padding: const EdgeInsets.all(4.0),
                              child: TextFormField(
                                key: ValueKey('cell-$_monthKey-$r-$c'),
                                initialValue: _rows[r].length > c ? _rows[r][c] : "",
                                textAlign: c == 3 ? TextAlign.right : TextAlign.left,
                                keyboardType: c == 3 ? TextInputType.number : TextInputType.text,
                                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
                                decoration: const InputDecoration(
                                  isDense: true,
                                  contentPadding: EdgeInsets.all(4),
                                  border: InputBorder.none,
                                ),
                                onChanged: (val) {
                                  setState(() {
                                    _rows[r][c] = val;
                                    _ensureEmptyRowAtBottom();
                                    _saveData();
                                  });
                                },
                              ),
                            );
                          }),
                        ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  if (_categoryTotals.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.all(8.0),
                      child: Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _categoryTotals.entries.map((e) {
                          return Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppColors.primaryLight.withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: AppColors.primaryLight.withValues(alpha: 0.3)),
                            ),
                            child: Text(
                              '${e.key}: ${e.value.toStringAsFixed(0)} ₺',
                              style: TextStyle(color: AppColors.primaryLight, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  const SizedBox(height: 32),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
