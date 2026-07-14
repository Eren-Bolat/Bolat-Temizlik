import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String dataFileName = 'data.json';

Future<File> get _localFile async {
  final directory = await getApplicationDocumentsDirectory();
  return File('${directory.path}/$dataFileName');
}

// Global data lists
List<Islem> islemler = [];
List<String> kategoriler = [];

// Default categories if no file exists
final List<String> _defaultKategoriler = [
  'Cam Temizliği',
  'Koltuk Yıkama',
  'Daire Temizlik'
];

Future<void> loadData() async {
  try {
    final file = await _localFile;

    if (!await file.exists()) {
      islemler = [];
      kategoriler = List.from(_defaultKategoriler);
      await saveData();
      return;
    }

    final content = await file.readAsString();
    if (content.trim().isEmpty) {
      islemler = [];
      kategoriler = List.from(_defaultKategoriler);
      return;
    }

    final data = jsonDecode(content) as Map<String, dynamic>;

    if (data['kategoriler'] != null) {
      kategoriler = List<String>.from(data['kategoriler'] as List);
    } else {
      kategoriler = List.from(_defaultKategoriler);
    }

    if (data['islemler'] != null) {
      islemler = (data['islemler'] as List)
          .map((item) => Islem.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    } else {
      islemler = [];
    }
  } catch (e) {
    // In case of error, load default data
    islemler = [];
    kategoriler = List.from(_defaultKategoriler);
  }
}

Future<void> saveData() async {
  final file = await _localFile;
  final data = {
    'kategoriler': kategoriler,
    'islemler': islemler.map((islem) => islem.toJson()).toList(),
  };
  final encodedData = jsonEncode(data);
  await file.writeAsString(encodedData, flush: true);
}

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
