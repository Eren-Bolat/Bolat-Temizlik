import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

const String islemDepoDosyaAdi = 'islemler.json';

Future<File> getDepoDosya() async {
  final dizin = await getApplicationDocumentsDirectory();
  return File('${dizin.path}/$islemDepoDosyaAdi');
}

// Global veri listemiz ve kategorilerimiz
List<Islem> islemler = [];
List<String> kategoriler = ['Cam Temizliği', 'Koltuk Yıkama', 'Daire Temizlik'];

Future<void> loadIslemler() async {
  final dosya = await getDepoDosya();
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

Future<void> saveIslemler() async {
  final dosya = await getDepoDosya();
  final sayfa = jsonEncode(islemler.map((islem) => islem.toJson()).toList());
  await dosya.writeAsString(sayfa, flush: true);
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
