import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
// Global data lists
List<Islem> islemler = [];
List<String> kategoriler = [];
Map<String, String> musteriTelefonlari = {}; // Key: lowercase customer name, Value: phone number
Map<String, String> ajandaNotlari = {}; // Key: yyyy-MM-dd, Value: raw notepad text
Map<String, dynamic> excelData = {}; // Key: yyyy-MM, Value: columns/rows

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
    
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    final docSnapshot = await FirebaseFirestore.instance.collection('app_data').doc(user.uid).get();

    if (!docSnapshot.exists) {
      islemler = [];
      kategoriler = List.from(_defaultKategoriler);
      musteriTelefonlari = {};
      ajandaNotlari = {};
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
    
    if (data['musteriTelefonlari'] != null) {
      musteriTelefonlari = Map<String, String>.from(data['musteriTelefonlari']);
    } else {
      musteriTelefonlari = {};
    }

    if (data['ajandaNotlari'] != null) {
      ajandaNotlari = Map<String, String>.from(data['ajandaNotlari']);
    } else {
      ajandaNotlari = {};
    }
    
    if (data.containsKey('excelData')) {
      excelData = Map<String, dynamic>.from(data['excelData']);
    } else {
      excelData = {};
    }
    
    syncIslemlerFromExcel();
  } catch (e) {
    // In case of error (e.g., total network failure on very first launch), load default data
    islemler = [];
    kategoriler = List.from(_defaultKategoriler);
    musteriTelefonlari = {};
    ajandaNotlari = {};
    excelData = {};
  }
}

void syncIslemlerFromExcel() {
  islemler.clear();
  excelData.forEach((monthKey, data) {
    var rows = data['rows'] as List?;
    if (rows != null) {
      for (var r in rows) {
        if (r.length >= 4) {
          String musteri = r[1].toString().trim();
          String islemAd = r[2].toString().trim();
          String tutarStr = r[3].toString().trim();
          
          if ((musteri.isNotEmpty || islemAd.isNotEmpty) && tutarStr.isNotEmpty) {
            double tutar = double.tryParse(tutarStr) ?? 0;
            String tarihStr = r[0].toString().trim();
            
            DateTime date = DateTime.now();
            int year = DateTime.now().year;
            int month = DateTime.now().month;
            
            try {
              List<String> mk = monthKey.split('-');
              year = int.parse(mk[0]);
              month = int.parse(mk[1]);
              date = DateTime(year, month, 1);
            } catch (_) {}

            if (tarihStr.isNotEmpty) {
              try {
                List<String> p = tarihStr.split(RegExp(r'[\.\/\-]'));
                if (p.length >= 2) {
                  int d = int.parse(p[0]);
                  int m = int.parse(p[1]);
                  int y = p.length == 3 ? int.parse(p[2]) : year;
                  if (y < 100) y += 2000;
                  date = DateTime(y, m, d);
                } else if (p.length == 1) {
                  int d = int.parse(p[0]);
                  date = DateTime(year, month, d);
                }
              } catch (_) {}
            }
            
            // Smartly match the typed category with existing official categories
            String matchedCategory = islemAd.isEmpty ? 'Diğer' : islemAd;
            bool categoryFound = false;
            
            if (islemAd.isNotEmpty) {
              String lowerInput = islemAd.toLowerCase();
              for (String cat in kategoriler) {
                if (cat.toLowerCase().contains(lowerInput) || lowerInput.contains(cat.toLowerCase())) {
                  matchedCategory = cat;
                  categoryFound = true;
                  break;
                }
              }
              
              // Auto-register brand new categories typed into the spreadsheet
              if (!categoryFound && matchedCategory != 'Diğer') {
                kategoriler.add(matchedCategory);
              }
            }

            islemler.add(Islem(
              id: DateTime.now().microsecondsSinceEpoch.toString(),
              tarih: date,
              musteriAdi: musteri.isEmpty ? 'Bilinmeyen' : musteri,
              kategori: matchedCategory,
              tutar: tutar,
            ));
          }
        }
      }
    }
  });
}

Future<void> saveData() async {
  try {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    syncIslemlerFromExcel(); // Ensure customers are derived from Excel

    final data = {
      'kategoriler': kategoriler,
      'islemler': islemler.map((islem) => islem.toJson()).toList(),
      'musteriTelefonlari': musteriTelefonlari,
      'ajandaNotlari': ajandaNotlari,
      'excelData': excelData,
    };
    await FirebaseFirestore.instance.collection('app_data').doc(user.uid).set(data);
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

bool _isFuzzyMatch(String target, String word) {
  int distance = _calculateLevenshteinDistance(target, word);
  int allowedTypos = 1;
  if (target.length >= 7) {
    allowedTypos = 3;
  } else if (target.length >= 5) {
    allowedTypos = 2;
  }
  return distance <= allowedTypos;
}

// ---------------------------------------------------------------------------
// SYNONYM SYSTEM — words that mean the same thing
// ---------------------------------------------------------------------------

final List<List<String>> _synonymGroups = [
  ['arac', 'araba', 'oto', 'otomobil'],  // car
  ['ev', 'daire', 'konut'],               // house/apartment
  ['cam', 'pencere'],                      // window/glass
  ['tekne', 'bot', 'gemi', 'yat'],        // boat/ship
];

/// Check if two normalized words match — either by fuzzy match or by being synonyms
bool _wordsMatch(String target, String word) {
  // Direct fuzzy match
  if (_isFuzzyMatch(target, word)) return true;
  // Synonym match: check if target and word belong to the same synonym group
  for (List<String> group in _synonymGroups) {
    bool targetInGroup = group.any((syn) => syn == target || _isFuzzyMatch(syn, target));
    bool wordInGroup = group.any((syn) => syn == word || _isFuzzyMatch(syn, word));
    if (targetInGroup && wordInGroup) return true;
  }
  return false;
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
  List<String> stopWords = ['temizlik', 'temizligi', 'yikama', 'bakim', 'ilaclama', 'temizleme'];
  for (String stop in stopWords) {
    if (normWord == stop) return true;
    // Prevent short words (like the surname "temiz") from matching long stop words (like "temizlik")
    if (normWord.length >= (stop.length * 0.7).ceil() && _isFuzzyMatch(stop, normWord)) {
      return true;
    }
  }
  return false;
}

/// Common Turkish first names — prevents auto-registering categories like "Ali Temizliği"
bool _isCommonName(String normWord) {
  final names = {
    // Male names
    'ali', 'mehmet', 'ahmet', 'mustafa', 'hasan', 'huseyin', 'ibrahim',
    'ismail', 'yusuf', 'murat', 'omer', 'osman', 'kemal', 'cem', 'berk',
    'selim', 'kadir', 'recep', 'sinan', 'onur', 'baris', 'tolga', 'ugur',
    'gokhan', 'volkan', 'emre', 'can', 'eren', 'burak', 'serkan', 'erkan',
    'hakan', 'orhan', 'tuncay', 'cengiz', 'ilhan', 'halil', 'adem',
    'ramazan', 'suleyman', 'cemal', 'veli', 'bayram', 'dogan', 'engin',
    'ferhat', 'goksel', 'hikmet', 'irfan', 'kursat', 'levent', 'mesut',
    'necati', 'polat', 'ridvan', 'sami', 'tarik', 'ufuk', 'yakup',
    'zafer', 'arif', 'bilal', 'cihan', 'davut', 'ekrem', 'faruk',
    'gurkan', 'hamza', 'ilker', 'koray', 'mert', 'nihat', 'oguz',
    'soner', 'taner', 'umut', 'vedat', 'yilmaz', 'yavuz', 'turgut',
    'alparslan', 'atilla', 'bulent', 'cuneyt', 'deniz', 'erdem',
    'firat', 'gorkem', 'haydar', 'iskender', 'kerem', 'metin',
    'nejat', 'oktay', 'riza', 'sedat', 'tahir', 'utku', 'yigit',
    'alp', 'arda', 'aykut', 'aytekin', 'baha', 'bahadir', 'batur',
    'bekir', 'bora', 'cagdas', 'cagatay', 'celal', 'cetin', 'cevdet',
    'coskun', 'demir', 'direnc', 'doruk', 'dursun', 'efe', 'egemen',
    'ender', 'enes', 'engincan', 'ercan', 'erdal', 'ertugrul', 'eyup',
    'fatih', 'fazil', 'fehmi', 'ferdi', 'feyyaz', 'fuat', 'galip',
    'gazanfer', 'goktug', 'guven', 'haldun', 'haluk', 'harun', 'hasim',
    'hayati', 'hayri', 'hizir', 'hursit', 'ihsan', 'ilyas', 'isa',
    'izzet', 'kaan', 'kamil', 'kazim', 'kenan', 'kivanc', 'kudret',
    'lokman', 'lutfi', 'mahmut', 'mansur', 'mazlum', 'melih', 'memet',
    'miraç', 'muhammed', 'muhammet', 'muhsin', 'mumin', 'munir', 'musa',
    'muzaffer', 'naci', 'nazim', 'necat', 'nedim', 'nuri', 'okan',
    'orhun', 'ozan', 'ozcan', 'ozgur', 'ozkan', 'raci', 'ragip',
    'rahmi', 'rasim', 'rauf', 'resat', 'ruhi', 'rustu', 'sabri',
    'sadik', 'safak', 'sait', 'salih', 'samet', 'savas', 'seckin',
    'sefa', 'selcuk', 'semih', 'sener', 'senol', 'serdar', 'serif',
    'seyit', 'sezgin', 'suat', 'sukru', 'tamer', 'tayfun', 'taylan',
    'tayyar', 'tekin', 'temel', 'teoman', 'tevfik', 'timur', 'tuncer',
    'turan', 'ulas', 'umran', 'unal', 'uzeyir', 'vahit', 'vefa', 
    'veysel', 'yahya', 'yalcin', 'yaman', 'yasin', 'yasar', 'yener', 
    'yetkin', 'yildirim', 'yunus', 'zahit', 'zekai', 'zekeriya', 'zeki', 
    'zeynel', 'ziya',
    // Female names
    'fatma', 'ayse', 'emine', 'hatice', 'zeynep', 'elif', 'sultan',
    'merve', 'aysel', 'selin', 'esra', 'pinar', 'gamze', 'derya',
    'gizem', 'sevgi', 'sibel', 'nil', 'ece', 'eda', 'burcu', 'ebru',
    'ceren', 'melis', 'irem', 'tugba', 'damla', 'yasemin', 'ozlem',
    'dilek', 'gulsen', 'hulya', 'inci', 'jale', 'kubra', 'leman',
    'mine', 'nur', 'ozge', 'perihan', 'ruya', 'serap', 'turkan',
    'ulku', 'vildan', 'yildiz', 'zuhal', 'asli', 'banu', 'cigdem',
    'defne', 'elvan', 'filiz', 'gonul', 'hande', 'ipek', 'kumsal',
    'lale', 'meltem', 'nalan', 'oya', 'pembe', 'rengin', 'simge',
    'tulin', 'umay', 'yagmur', 'zehra', 'busra', 'cansu', 'duygu',
    'ecrin', 'fulya', 'gul', 'ilayda', 'naz', 'nazli', 'berna',
    'hilal', 'nergis', 'bahar', 'su', 'beril', 'ada', 'sude',
    'afet', 'ahu', 'alev', 'aleyna', 'alin', 'almina', 'alya', 'amine',
    'arzu', 'asena', 'asiye', 'asuman', 'aybike', 'ayca', 'aycin',
    'aydan', 'ayfer', 'ayla', 'aylin', 'aysu', 'aysun', 'ayten', 'azra',
    'bade', 'basak', 'bengu', 'berfin', 'berfu', 'berivan',
    'besime', 'betul', 'beyza', 'binnur', 'birgul', 'birsen', 'buket',
    'cagla', 'canan', 'cavidan', 'cemile', 'cennet', 'cevriye', 'ceylan',
    'derin', 'destan', 'dicle', 'didem', 'dilara', 'dilay', 'diler',
    'dogol', 'dudu', 'durdan', 'duru', 'ebrar', 'efsun', 'elcin',
    'elmas', 'emel', 'esin', 'esma', 'esmer', 'evren', 'ezgi', 'fadime', 
    'fahriye', 'fatmagul', 'fazilet', 'feray', 'ferda', 'feride', 
    'fethiye', 'feyza', 'fidan', 'fikriye', 'funda', 'gaye', 'giz', 
    'gonca', 'gozde', 'gulay', 'gulbahar', 'gulcan', 'gulcin', 'guldane', 
    'guler', 'gulfem', 'gulin', 'guliz', 'gullu', 'gulnur', 'gulriz', 
    'gulsah', 'gulsum', 'gulten', 'gunes', 'gunnur', 'guzide', 'habibe', 
    'hacer', 'hafize', 'hale', 'halide', 'halime', 'hamiyet', 'handan', 
    'hanife', 'harika', 'hasibe', 'havva', 'hayat', 'hayriye', 'hazal', 
    'hazan', 'hediye', 'huriye', 'husniye', 'ilknur', 'isim', 'itir', 
    'kader', 'kadriye', 'kamile', 'kevser', 'kezban', 'kiymet', 'lutfiye', 
    'macide', 'makbule', 'mediha', 'mefharet', 'mehtap', 'melek', 
    'meliha', 'melike', 'mengi', 'mercan', 'meric', 'meryem', 'mesude', 
    'mevhibe', 'meyra', 'mira', 'mualla', 'muberra', 'mucella', 'mujgan', 
    'mukadder', 'mukaddes', 'munevver', 'munire', 'muruvvet', 'naciy', 
    'nadide', 'nadire', 'nafiye', 'nagehan', 'nahide', 'naile', 'nazan', 
    'nazife', 'nazmiye', 'nebahat', 'nebiye', 'necla', 'necmittin', 
    'nida', 'nigar', 'nihal', 'nilay', 'nilufer', 'nimet', 'nisa', 
    'nisan', 'nuran', 'nuray', 'nurcan', 'nurgul', 'nurhan', 'nuriye', 
    'nursel', 'nursen', 'nurten', 'pakize', 'pelin', 'pervin', 'petek', 
    'rabia', 'rahime', 'raife', 'rana', 'rasime', 'raziye', 'refika', 
    'remziye', 'reyhan', 'rukiye', 'ruveyda', 'sabahat', 'sabiha', 
    'sabriye', 'sadiye', 'safiye', 'sahinde', 'saliha', 'salime', 
    'samime', 'saniye', 'secil', 'seda', 'sedef', 'seher', 'selda', 
    'selma', 'selvi', 'sema', 'semra', 'sena', 'senay', 'sengul', 
    'seniha', 'seray', 'serife', 'serpil', 'sevda', 'seval', 'sevcan', 
    'sevim', 'sevin', 'sevtap', 'sevval', 'sezen', 'sezin', 'sifa', 
    'silan', 'sinem', 'songul', 'sukran', 'sukriye', 'sumeyye', 'suna', 
    'suzan', 'tahire', 'talya', 'tansu', 'tayyibe', 'tuba', 'tutku', 
    'ummu', 'ummuhan', 'uzay', 'vasfiye', 'vesile', 'vicdan', 'vuslat', 
    'yakut', 'yaprak', 'yaren', 'yegane', 'yelda', 'yeliz', 'yesim', 
    'yeter', 'yonca', 'yurdagul', 'zekiye', 'zeliha', 'zennure', 'zerrin', 
    'zeyno', 'zisan', 'ziynet', 'zumrut'
  };

  if (names.contains(normWord)) return true;

  // Apply fuzzy matching ONLY for long names (>= 5 chars).
  // This prevents short words (e.g. 'cam') from colliding with short names ('can').
  if (normWord.length >= 4) {
    for (String name in names) {
      if (name.length >= 5 && _isFuzzyMatch(name, normWord)) {
        return true;
      }
    }
  }

  return false;
}

/// Auto-detect category from description text by matching against known categories.
List<String> autoDetectKategoriler(String description) {
  if (description.trim().isEmpty) return [];

  String descNorm = _normalizeString(description);
  List<String> descWords = descNorm.split(RegExp(r'\s+'));

  List<Map<String, dynamic>> scoredCategories = [];

  for (String kategori in kategoriler) {
    if (kategori == 'Çoklu İşler') continue; // Don't auto-detect the fallback category

    List<String> katWords = _normalizeString(kategori).split(RegExp(r'\s+'));
    List<String> distinguishingWords = katWords.where((w) => !_isStopWord(w)).toList();
    
    int score = 0;
    bool allDistinguishingMatched = true;

    for (String distWord in distinguishingWords) {
      bool found = false;
      for (String descWord in descWords) {
        if (distWord.length < 3) {
          if (descWord == distWord || _wordsMatch(distWord, descWord)) {
            found = true;
            break;
          }
        } else {
          if (descWord.length >= 3 && _wordsMatch(distWord, descWord)) {
            found = true;
            break;
          }
        }
      }
      if (!found) {
        allDistinguishingMatched = false;
        break;
      } else {
        score += 2;
      }
    }

    for (String stopWord in katWords.where((w) => _isStopWord(w))) {
      for (String descWord in descWords) {
        if (descWord.length >= 3 && _wordsMatch(stopWord, descWord)) {
          score += 1;
          break;
        }
      }
    }

    if (distinguishingWords.isNotEmpty && allDistinguishingMatched) {
      scoredCategories.add({'kategori': kategori, 'score': score});
    } else if (distinguishingWords.isEmpty) {
      bool genericMatched = false;
      for (String katWord in katWords) {
        if (katWord.length >= 4) {
          for (String descWord in descWords) {
            if (descWord.length >= 4 && _wordsMatch(katWord, descWord)) {
              genericMatched = true;
              score += 1;
              break;
            }
          }
        }
      }
      if (genericMatched) {
        scoredCategories.add({'kategori': kategori, 'score': score});
      }
    }
  }

  scoredCategories.sort((a, b) => (b['score'] as int).compareTo(a['score'] as int));

  // Deduplicate: if two categories share synonymous distinguishing words
  // (e.g. "Araç Yıkama" and "Araba Temizliği" both have araç≈araba),
  // keep only the higher-scoring one instead of treating them as separate jobs.
  List<Map<String, dynamic>> deduped = [];
  for (var entry in scoredCategories) {
    String kat = entry['kategori'] as String;
    List<String> katDistWords = _normalizeString(kat)
        .split(RegExp(r'\s+'))
        .where((w) => !_isStopWord(w))
        .toList();

    bool isDuplicate = false;
    for (int i = 0; i < deduped.length; i++) {
      String existingKat = deduped[i]['kategori'] as String;
      List<String> existingDistWords = _normalizeString(existingKat)
          .split(RegExp(r'\s+'))
          .where((w) => !_isStopWord(w))
          .toList();

      // Check if any distinguishing word from this category is synonymous
      // with any distinguishing word from the already-kept category
      bool sharesSynonym = false;
      for (String w1 in katDistWords) {
        for (String w2 in existingDistWords) {
          if (_wordsMatch(w1, w2)) {
            sharesSynonym = true;
            break;
          }
        }
        if (sharesSynonym) break;
      }

      if (sharesSynonym) {
        isDuplicate = true;
        // The existing one already has equal or higher score (list is sorted)
        break;
      }
    }

    if (!isDuplicate) {
      deduped.add(entry);
    }
  }

  return deduped.map((e) => e['kategori'] as String).toList();
}

// ---------------------------------------------------------------------------
// TEXT PARSING — Extracts structured data from a single notepad line
// ---------------------------------------------------------------------------

class ParsedEntry {
  final String musteriAdi;
  final String kategori;
  final double tutar;
  final String saat;

  ParsedEntry({required this.musteriAdi, required this.kategori, required this.tutar, this.saat = ''});
}

List<ParsedEntry> parseLine(String line, {bool isPreview = false}) {
  line = line.trim();
  if (line.isEmpty) {
    return [];
  }

  String remaining = line;
  List<double> tutarlar = [];
  String? foundPhone;

  // 0. Extract phone numbers first so they aren't parsed as prices
  // Matches Turkish formats like 0555 123 45 67, 5551234567, 0 555 123 45 67
  RegExp phoneRegex = RegExp(r'\b0?\s*[54]\d{2}\s*\d{3}\s*\d{2}\s*\d{2}\b');
  remaining = remaining.replaceAllMapped(phoneRegex, (match) {
    foundPhone = match.group(0)!.replaceAll(RegExp(r'\s+'), '');
    return ' ';
  });

  // 1. Extract amounts with explicit currencies (e.g. 500 tl, 50 ₺)
  RegExp amountRegex = RegExp(r'\b(\d+)\s*(?:tl|₺|lira)\b', caseSensitive: false);
  remaining = remaining.replaceAllMapped(amountRegex, (match) {
    tutarlar.add(double.tryParse(match.group(1)!) ?? 0);
    return ' ';
  });
  
  // 2. Extract explicit time formats (14:00, 14.30, saat 14)
  String foundSaat = '';
  RegExp timeRegex1 = RegExp(r'\b([0-1]?[0-9]|2[0-3])[:.]([0-5][0-9])\b');
  remaining = remaining.replaceAllMapped(timeRegex1, (match) {
    foundSaat = '${match.group(1)!.padLeft(2, '0')}:${match.group(2)}';
    return ' ';
  });
  
  if (foundSaat.isEmpty) {
    RegExp timeRegex2 = RegExp(r'\bsaat\s+([0-1]?[0-9]|2[0-3])\b', caseSensitive: false);
    remaining = remaining.replaceAllMapped(timeRegex2, (match) {
      foundSaat = '${match.group(1)!.padLeft(2, '0')}:00';
      return ' ';
    });
  }

  // 3. Extract standalone numbers
  // If >= 50, assume it's a price. If <= 24, assume it's a time (if time not found yet).
  RegExp standaloneNumRegex = RegExp(r'\b(\d+)\b');
  remaining = remaining.replaceAllMapped(standaloneNumRegex, (match) {
    int num = int.tryParse(match.group(1)!) ?? 0;
    if (num >= 50) {
      tutarlar.add(num.toDouble());
      return ' ';
    } else if (num <= 24 && foundSaat.isEmpty) {
      foundSaat = '${num.toString().padLeft(2, '0')}:00';
      return ' ';
    }
    return match.group(0)!; // Keep it if it's like 25-49, but this is rare
  });
  
  remaining = remaining.replaceAll(RegExp(r'\s+'), ' ').trim();

  // 2. Detect ALL categories
  List<String> bulunanKategoriler = autoDetectKategoriler(remaining);
  
  String musteriAdi = remaining;
  String tekilKategori = '';

  // 3. Auto-register logic if no category found
  if (bulunanKategoriler.isEmpty) {
    String normRemaining = _normalizeString(remaining);
    List<String> triggerWords = ['temizlik', 'temizligi', 'yikama', 'bakim', 'ilaclama', 'temizleme'];
    List<String> words = remaining.split(RegExp(r'\s+'));
    List<String> normWords = normRemaining.split(RegExp(r'\s+'));

    for (int i = 0; i < normWords.length; i++) {
      String word = normWords[i];
      for (String trigger in triggerWords) {
        // Require word length to be at least 70% of trigger length to prevent
        // truncated words like "temiz" from matching "temizlik"
        if (word.length >= 5 && 
            word.length >= (trigger.length * 0.7).ceil() &&
            _isFuzzyMatch(trigger, word)) {
          if (i > 0) {
            String newCatPrefix = words[i - 1];
            String normPrefix = normWords[i - 1];
            // Don't use prefix if it's a person's name, a stop word, or too short
            if (_isCommonName(normPrefix) || _isStopWord(normPrefix) || normPrefix.length < 3) {
              tekilKategori = _capitalizeWords(words[i]);
            } else if (normPrefix.endsWith('ci') || normPrefix.endsWith('cu')) {
              tekilKategori = _capitalizeWords(words[i]);
            } else {
              String suffix = (trigger == 'temizligi' || trigger == 'temizlik' || trigger == 'temizleme') ? 'Temizliği' : 
                              (trigger == 'yikama') ? 'Yıkama' : 
                              (trigger == 'bakim') ? 'Bakım' : 'İlaçlama';
              tekilKategori = _capitalizeWords('$newCatPrefix $suffix');
            }
          } else {
            tekilKategori = _capitalizeWords(words[i]);
          }
          if (!kategoriler.contains(tekilKategori)) {
            if (!isPreview) {
              kategoriler.add(tekilKategori);
              saveData();
            }
          }
          bulunanKategoriler.add(tekilKategori);
          break;
        }
      }
      if (bulunanKategoriler.isNotEmpty) break;
    }
  }

  // 4. Clean up Customer Name
  List<String> musteriWords = remaining.split(' ');
  musteriWords.removeWhere((w) {
    String normW = _normalizeString(w);
    if (normW == 've' || normW == 'ile' || normW == 'veya') return true;
    // Remove standalone stop words (temizlik, yıkama, etc.) from customer name
    if (normW.length >= 3 && _isStopWord(normW)) return true;
    for (String kat in bulunanKategoriler) {
       List<String> katWords = _normalizeString(kat).split(' ');
       for (String kWord in katWords) {
         if (kWord.length < 3) {
           if (normW == kWord || _wordsMatch(kWord, normW)) return true;
         } else {
           // Use _wordsMatch so synonyms like "araba" are removed
           // when matched category is "Araç Yıkama"
           if (normW.length >= 3 && _wordsMatch(kWord, normW)) return true;
         }
       }
    }
    return false;
  });
  
  musteriAdi = _capitalizeWords(musteriWords.join(' ').trim());
  musteriAdi = musteriAdi.replaceAll(RegExp(r'^[\s\-,\.:;]+|[\s\-,\.:;]+$'), '');
  if (musteriAdi.isEmpty && remaining.isNotEmpty) {
    musteriAdi = remaining;
  }

  if (tutarlar.isEmpty) tutarlar.add(0.0);

  List<ParsedEntry> results = [];

  if (bulunanKategoriler.length > 1 && tutarlar.length == 1) {
    // 1 combined price for multiple jobs -> "Çoklu İşler"
    if (!kategoriler.contains('Çoklu İşler')) {
      if (!isPreview) {
        kategoriler.add('Çoklu İşler');
        saveData();
      }
    }
    results.add(ParsedEntry(musteriAdi: musteriAdi, kategori: 'Çoklu İşler', tutar: tutarlar[0], saat: foundSaat));
  } else {
    // 1-to-1 matching or single item
    int count = (bulunanKategoriler.length > tutarlar.length) ? bulunanKategoriler.length : tutarlar.length;
    if (count == 0) count = 1; // if both empty, create at least 1 entry
    for (int i = 0; i < count; i++) {
      String cat = (i < bulunanKategoriler.length) ? bulunanKategoriler[i] : (bulunanKategoriler.isNotEmpty ? bulunanKategoriler.last : '');
      double tut = (i < tutarlar.length) ? tutarlar[i] : (tutarlar.isNotEmpty ? tutarlar.last : 0.0);
      results.add(ParsedEntry(musteriAdi: musteriAdi, kategori: cat, tutar: tut, saat: foundSaat));
    }
  }

  // 5. If a phone number was extracted, save it for this client, otherwise just register them
  if (musteriAdi.isNotEmpty && !isPreview) {
    if (foundPhone != null) {
      musteriTelefonlari[musteriAdi.toLowerCase()] = foundPhone!;
    } else if (!musteriTelefonlari.containsKey(musteriAdi.toLowerCase())) {
      musteriTelefonlari[musteriAdi.toLowerCase()] = '';
    }
    saveData();
  }

  return results;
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
