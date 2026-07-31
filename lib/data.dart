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

// ---------------------------------------------------------------------------
// STRING UTILITIES FOR SMART MATCHING
// ---------------------------------------------------------------------------

String _normalizeString(String text) {
  return text.toLowerCase()
      .replaceAll('ı', 'i')
      .replaceAll('ğ', 'g')
      .replaceAll('ü', 'u')
      .replaceAll('ş', 's')
      .replaceAll('ö', 'o')
      .replaceAll('ç', 'c');
}

int _calculateLevenshteinDistance(String a, String b) {
  if (a.isEmpty) return b.length;
  if (b.isEmpty) return a.length;

  List<int> v0 = List<int>.filled(b.length + 1, 0);
  List<int> v1 = List<int>.filled(b.length + 1, 0);

  for (int i = 0; i <= b.length; i++) {
    v0[i] = i;
  }

  for (int i = 0; i < a.length; i++) {
    v1[0] = i + 1;
    for (int j = 0; j < b.length; j++) {
      int cost = (a[i] == b[j]) ? 0 : 1;
      v1[j + 1] = [v1[j] + 1, v0[j + 1] + 1, v0[j] + cost].reduce((min, val) => val < min ? val : min);
    }
    for (int j = 0; j <= b.length; j++) {
      v0[j] = v1[j];
    }
  }
  return v1[b.length];
}

String _capitalizeWords(String text) {
  if (text.isEmpty) return text;
  return text.split(' ').map((word) {
    if (word.isEmpty) return word;
    return word[0].toUpperCase() + word.substring(1).toLowerCase();
  }).join(' ');
}

/// Auto-detect category from description text by matching against known categories.
/// Returns the matching category name, or empty string if no match found.
String autoDetectKategori(String description) {
  if (description.trim().isEmpty) return '';

  String descNorm = _normalizeString(description);

  // First pass: Direct substring match on normalized text
  for (String kategori in kategoriler) {
    if (descNorm.contains(_normalizeString(kategori))) {
      return kategori;
    }
  }

  // Second pass: Fuzzy word match (Levenshtein distance <= 1 for words >= 5 chars)
  List<String> descWords = descNorm.split(RegExp(r'\s+'));
  for (String kategori in kategoriler) {
    List<String> katWords = _normalizeString(kategori).split(RegExp(r'\s+'));
    for (String katWord in katWords) {
      if (katWord.length >= 4) {
        for (String descWord in descWords) {
          if (descWord.length >= 4 && _calculateLevenshteinDistance(katWord, descWord) <= 1) {
            return kategori;
          }
        }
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
ParsedEntry parseLine(String line) {
  line = line.trim();
  if (line.isEmpty) {
    return ParsedEntry(musteriAdi: '', kategori: '', tutar: 0);
  }

  String remaining = line;
  double tutar = 0;

  // 1. Extract amount
  RegExp amountRegex = RegExp(r'(\d+)\s*(?:tl|₺|lira)?(?=\s|$)', caseSensitive: false);
  var matches = amountRegex.allMatches(remaining).toList();
  if (matches.isNotEmpty) {
    var lastMatch = matches.last;
    tutar = double.tryParse(lastMatch.group(1)!) ?? 0;
    remaining = '${remaining.substring(0, lastMatch.start)} ${remaining.substring(lastMatch.end)}'.trim();
  }

  // 2. Detect category
  String kategori = autoDetectKategori(remaining);

  // 3. Auto-register new category if not found
  if (kategori.isEmpty) {
    String normRemaining = _normalizeString(remaining);
    List<String> triggerWords = ['temizlik', 'temizligi', 'yikama', 'bakim', 'ilaclama'];
    List<String> words = remaining.split(RegExp(r'\s+'));
    List<String> normWords = normRemaining.split(RegExp(r'\s+'));

    for (int i = 0; i < normWords.length; i++) {
      String word = normWords[i];
      for (String trigger in triggerWords) {
        if (word.length >= 5 && _calculateLevenshteinDistance(word, trigger) <= 1) {
          // Found a trigger word! If there's a preceding word, combine them.
          if (i > 0) {
            String newCatPrefix = words[i - 1];
            // Fix grammar like "tekne temizliği" -> "Tekne Temizliği"
            String suffix = (trigger == 'temizligi' || trigger == 'temizlik') ? 'Temizliği' : 
                            (trigger == 'yikama') ? 'Yıkama' : 
                            (trigger == 'bakim') ? 'Bakım' : 'İlaçlama';
            kategori = _capitalizeWords('$newCatPrefix $suffix');
          } else {
            kategori = _capitalizeWords(words[i]);
          }
          // Add to global categories if it doesn't exist
          if (!kategoriler.contains(kategori)) {
            kategoriler.add(kategori);
            saveData(); // Save new category to file
          }
          break; // Stop looking for triggers
        }
      }
      if (kategori.isNotEmpty) break;
    }
  }

  // 4. Customer name extraction
  String musteriAdi = remaining;
  if (kategori.isNotEmpty) {
    String musteriNorm = _normalizeString(musteriAdi);
    String catNorm = _normalizeString(kategori);

    // Substring removal
    int catIndex = musteriNorm.indexOf(catNorm);
    if (catIndex >= 0) {
      musteriAdi = '${musteriAdi.substring(0, catIndex)} ${musteriAdi.substring(catIndex + kategori.length)}'.trim();
    } else {
      // Word removal
      for (String word in catNorm.split(RegExp(r'\s+'))) {
        if (word.length >= 3) {
          // Case insensitive replace
          musteriAdi = musteriAdi.replaceAll(RegExp(word, caseSensitive: false, unicode: true), ' ');
        }
      }
    }
  }

  // Fallback cleanup
  musteriAdi = musteriAdi.replaceAll(RegExp(r'\s+'), ' ').trim();
  musteriAdi = musteriAdi.replaceAll(RegExp(r'^[\s\-–—,.:;]+|[\s\-–—,.:;]+$'), '');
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
