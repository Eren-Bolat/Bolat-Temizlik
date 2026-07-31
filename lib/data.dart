import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';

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
    // Enable offline persistence
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: true);

    final docSnapshot = await FirebaseFirestore.instance.collection('app_data').doc('main').get();

    if (!docSnapshot.exists) {
      islemler = [];
      kategoriler = List.from(_defaultKategoriler);
      await saveData();
      return;
    }

    final data = docSnapshot.data() as Map<String, dynamic>;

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
    // In case of error (e.g., total network failure on very first launch), load default data
    islemler = [];
    kategoriler = List.from(_defaultKategoriler);
  }
}

Future<void> saveData() async {
  try {
    final data = {
      'kategoriler': kategoriler,
      'islemler': islemler.map((islem) => islem.toJson()).toList(),
    };
    await FirebaseFirestore.instance.collection('app_data').doc('main').set(data);
  } catch (e) {
    print('Error saving data to Firestore: $e');
  }
}

// ---------------------------------------------------------------------------
// STRING UTILITIES FOR SMART MATCHING
// ---------------------------------------------------------------------------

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

/// Check if a normalized word is a generic "stop word" (like temizlik, yikama)
bool _isStopWord(String normWord) {
  List<String> stopWords = ['temizlik', 'temizligi', 'yikama', 'bakim', 'ilaclama'];
  for (String stop in stopWords) {
    if (normWord == stop || _calculateLevenshteinDistance(normWord, stop) <= 1) {
      return true;
    }
  }
  return false;
}

/// Auto-detect category from description text by matching against known categories.
String autoDetectKategori(String description) {
  if (description.trim().isEmpty) return '';

  String descNorm = _normalizeString(description);
  List<String> descWords = descNorm.split(RegExp(r'\s+'));

  // First pass: Direct exact substring match on normalized text
  for (String kategori in kategoriler) {
    if (descNorm.contains(_normalizeString(kategori))) {
      return kategori;
    }
  }

  // Second pass: Match DISTINGUISHING words (ignore generic words like "temizlik")
  for (String kategori in kategoriler) {
    List<String> katWords = _normalizeString(kategori).split(RegExp(r'\s+'));
    List<String> distinguishingWords = katWords.where((w) => !_isStopWord(w)).toList();
    
    // If the category is purely generic (e.g., "Temizlik"), we must require a direct match to it
    if (distinguishingWords.isEmpty) {
      for (String katWord in katWords) {
        if (katWord.length >= 4) {
          for (String descWord in descWords) {
            if (descWord.length >= 4 && _calculateLevenshteinDistance(katWord, descWord) <= 1) {
              return kategori; // Matches the generic category
            }
          }
        }
      }
      continue;
    }

    // For categories with distinguishing words (e.g., "Daire Temizlik")
    // ALL distinguishing words must be found in the description
    bool allMatched = true;
    for (String distWord in distinguishingWords) {
      bool foundThisWord = false;
      
      if (distWord.length < 3) {
        // Require exact match for very short distinguishing words (like "ev")
        for (String descWord in descWords) {
          if (descWord == distWord) {
            foundThisWord = true;
            break;
          }
        }
      } else {
        // Fuzzy match for longer words
        for (String descWord in descWords) {
          if (descWord.length >= 3 && _calculateLevenshteinDistance(distWord, descWord) <= 1) {
            foundThisWord = true;
            break;
          }
        }
      }

      if (!foundThisWord) {
        allMatched = false;
        break;
      }
    }

    if (allMatched && distinguishingWords.isNotEmpty) {
      return kategori;
    }
  }

  return '';
}

// ---------------------------------------------------------------------------
// TEXT PARSING — Extracts structured data from a single notepad line
// ---------------------------------------------------------------------------

class ParsedEntry {
  final String musteriAdi;
  final String kategori;
  final double tutar;

  ParsedEntry({required this.musteriAdi, required this.kategori, required this.tutar});
}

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
  String foundCategoryPhrase = kategori; // Used for removal later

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
          // Found a trigger word!
          if (i > 0) {
            String newCatPrefix = words[i - 1];
            String normPrefix = normWords[i - 1];
            
            // Check for -cı, -ci, -cu, -cü (which become ci, cu when normalized)
            if (normPrefix.endsWith('ci') || normPrefix.endsWith('cu')) {
              // This is a person/title (e.g. "arabacı"), skip prefix
              kategori = _capitalizeWords(words[i]);
              foundCategoryPhrase = words[i]; // Just remove "temizlik"
            } else {
              // Valid prefix
              String suffix = (trigger == 'temizligi' || trigger == 'temizlik') ? 'Temizliği' : 
                              (trigger == 'yikama') ? 'Yıkama' : 
                              (trigger == 'bakim') ? 'Bakım' : 'İlaçlama';
              kategori = _capitalizeWords('$newCatPrefix $suffix');
              foundCategoryPhrase = '${words[i-1]} ${words[i]}'; // Remove "tekne temizliği"
            }
          } else {
            kategori = _capitalizeWords(words[i]);
            foundCategoryPhrase = words[i];
          }
          
          if (!kategoriler.contains(kategori)) {
            kategoriler.add(kategori);
            saveData(); 
          }
          break;
        }
      }
      if (kategori.isNotEmpty) break;
    }
  }

  // 4. Customer name extraction (Remove only the exact phrase from the end)
  String musteriAdi = remaining;
  if (foundCategoryPhrase.isNotEmpty) {
    // Try to remove exact phrase (case insensitive)
    int lastIndex = musteriAdi.toLowerCase().lastIndexOf(foundCategoryPhrase.toLowerCase());
    if (lastIndex >= 0) {
      musteriAdi = '${musteriAdi.substring(0, lastIndex)} ${musteriAdi.substring(lastIndex + foundCategoryPhrase.length)}'.trim();
    } else {
      // If not exact phrase, remove category words starting from the end
      List<String> catWords = foundCategoryPhrase.split(RegExp(r'\s+'));
      List<String> musteriWords = musteriAdi.split(RegExp(r'\s+'));
      for (String cWord in catWords) {
        if (cWord.length >= 3) {
          for (int i = musteriWords.length - 1; i >= 0; i--) {
            if (_normalizeString(musteriWords[i]) == _normalizeString(cWord) || 
                (cWord.length >= 4 && _calculateLevenshteinDistance(_normalizeString(musteriWords[i]), _normalizeString(cWord)) <= 1)) {
              musteriWords.removeAt(i);
              break; // Remove only once per category word
            }
          }
        }
      }
      musteriAdi = musteriWords.join(' ');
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
