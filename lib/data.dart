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

/// Auto-detect category from description text by matching against known categories.
/// Returns the matching category name, or empty string if no match found.
String autoDetectKategori(String description) {
  if (description.trim().isEmpty) return '';

  String descLower = description.toLowerCase();

  // First pass: check if the full category name appears in the description
  for (String kategori in kategoriler) {
    if (descLower.contains(kategori.toLowerCase())) {
      return kategori;
    }
  }

  // Second pass: match individual significant words (3+ chars) from category names
  for (String kategori in kategoriler) {
    List<String> words = kategori.toLowerCase().split(RegExp(r'\s+'));
    for (String word in words) {
      if (word.length >= 3 && descLower.contains(word)) {
        return kategori;
      }
    }
  }

  return '';
}

// ---------------------------------------------------------------------------
// TEXT PARSING — Extracts structured data from a single notepad line
// ---------------------------------------------------------------------------

/// Holds the parsed result of a single notepad line.
class ParsedEntry {
  final String musteriAdi;
  final String kategori;
  final double tutar;

  ParsedEntry({required this.musteriAdi, required this.kategori, required this.tutar});
}

/// Parse a single line of notepad text into structured entry data.
/// Example: "Ahmet Bey cam temizliği 500" → customer: Ahmet Bey, category: Cam Temizliği, amount: 500
ParsedEntry parseLine(String line) {
  line = line.trim();
  if (line.isEmpty) {
    return ParsedEntry(musteriAdi: '', kategori: '', tutar: 0);
  }

  String remaining = line;
  double tutar = 0;

  // 1. Extract amount — find the last standalone number (optionally followed by TL/₺/lira)
  RegExp amountRegex = RegExp(r'(\d+)\s*(?:tl|₺|lira)?(?=\s|$)', caseSensitive: false);
  var matches = amountRegex.allMatches(remaining).toList();
  if (matches.isNotEmpty) {
    var lastMatch = matches.last;
    tutar = double.tryParse(lastMatch.group(1)!) ?? 0;
    remaining = '${remaining.substring(0, lastMatch.start)} ${remaining.substring(lastMatch.end)}'.trim();
  }

  // 2. Detect category from the remaining text
  String kategori = autoDetectKategori(remaining);

  // 3. Customer name — remove category keywords from remaining text
  String musteriAdi = remaining;
  if (kategori.isNotEmpty) {
    // Try exact category substring removal first
    int catIndex = musteriAdi.toLowerCase().indexOf(kategori.toLowerCase());
    if (catIndex >= 0) {
      musteriAdi = '${musteriAdi.substring(0, catIndex)} ${musteriAdi.substring(catIndex + kategori.length)}'.trim();
    } else {
      // Fall back to removing individual significant words
      for (String word in kategori.toLowerCase().split(RegExp(r'\s+'))) {
        if (word.length >= 3) {
          musteriAdi = musteriAdi.replaceAll(
              RegExp(RegExp.escape(word), caseSensitive: false), ' ');
        }
      }
    }
  }

  // Clean up whitespace and stray punctuation
  musteriAdi = musteriAdi.replaceAll(RegExp(r'\s+'), ' ').trim();
  musteriAdi = musteriAdi.replaceAll(RegExp(r'^[\s\-–—,.:;]+|[\s\-–—,.:;]+$'), '');

  // If customer name is empty after extraction, use the remaining text
  if (musteriAdi.isEmpty && remaining.isNotEmpty) {
    musteriAdi = remaining;
  }

  return ParsedEntry(musteriAdi: musteriAdi, kategori: kategori, tutar: tutar);
}

// ---------------------------------------------------------------------------
// DATA MODEL
// ---------------------------------------------------------------------------

class Islem {
  final String id;
  DateTime tarih;
  String musteriAdi;
  String kategori;
  double tutar;
  String rawText; // Original line as typed by the user in the notepad

  Islem({
    required this.id,
    required this.tarih,
    required this.musteriAdi,
    required this.kategori,
    required this.tutar,
    this.rawText = '',
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'tarih': tarih.toIso8601String(),
        'musteriAdi': musteriAdi,
        'kategori': kategori,
        'tutar': tutar,
        'rawText': rawText,
      };

  factory Islem.fromJson(Map<String, dynamic> json) {
    return Islem(
      id: json['id'] as String,
      tarih: DateTime.parse(json['tarih'] as String),
      musteriAdi: json['musteriAdi'] as String,
      kategori: json['kategori'] as String,
      tutar: (json['tutar'] as num).toDouble(),
      rawText: (json['rawText'] as String?) ?? '',
    );
  }
}
