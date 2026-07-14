class TitleGeneratorService {
  // Türkçe stopwords (gereksiz kelimeler)
  static const Set<String> _stopWords = {
    've', 'veya', 'ile', 'için', 'ama', 'fakat', 'ancak', 'çünkü', 'ki', 'de', 'da',
    'bir', 'bu', 'şu', 'o', 'ben', 'sen', 'biz', 'siz', 'onlar',
    'mı', 'mi', 'mu', 'mü', 'gibi', 'kadar', 'daha', 'en', 'çok', 'az',
    'var', 'yok', 'olan', 'olarak', 'şeklinde', 'den', 'dan',
    'ta', 'te', 'ne', 'nasıl', 'neden', 'niçin', 'nerede', 'kim',
  };

  // Kategori anahtar kelimeleri
  static const Map<String, List<String>> _categoryKeywords = {
    'ders': ['ders', 'ödev', 'sınav', 'çalış', 'öğren', 'konu', 'proje', 'tez', 'araştırma', 'kitap'],
    'alisveris': ['al', 'market', 'alışveriş', 'sat', 'ürün', 'fiyat', 'indirim', 'sipariş'],
    'toplanti': ['toplantı', 'görüşme', 'sunum', 'meeting', 'çağrı', 'konferans', 'randevu'],
    'kisisel': ['egzersiz', 'spor', 'sağlık', 'hobi', 'kitap', 'film', 'müzik', 'tatil', 'plan'],
  };

  /// Not içeriğinden akıllı başlık üretir
  String generateTitle(String content, {String? category}) {
    if (content.trim().isEmpty) return 'Başlıksız Not';

    // 1. İlk cümleyi al
    final firstSentence = _extractFirstSentence(content);
    
    // 2. Anahtar kelimeleri çıkar
    final keywords = _extractKeywords(content, category);
    
    // 3. En iyi başlığı seç
    return _selectBestTitle(firstSentence, keywords, content);
  }

  /// İçerikten ilk cümleyi çıkarır
  String _extractFirstSentence(String content) {
    // Noktalama işaretlerine göre böl
    final sentences = content.split(RegExp(r'[.!?:\n]'));
    if (sentences.isEmpty) return content;

    String firstSentence = sentences[0].trim();
    
    // Çok kısa ise ikinci cümleyi de ekle
    if (firstSentence.length < 15 && sentences.length > 1) {
      firstSentence = '$firstSentence ${sentences[1].trim()}';
    }

    return firstSentence;
  }

  /// Anahtar kelimeleri çıkarır (TF-IDF benzeri basit algoritma)
  List<String> _extractKeywords(String content, String? category) {
    // Küçük harfe çevir ve kelimelere böl
    final words = content.toLowerCase()
        .replaceAll(RegExp(r'[^\wçğıöşü\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 3 && !_stopWords.contains(w))
        .toList();

    // Kelime frekanslarını hesapla
    final wordFreq = <String, int>{};
    for (var word in words) {
      wordFreq[word] = (wordFreq[word] ?? 0) + 1;
    }

    // Kategoriye özel kelimelere bonus puan
    if (category != null && _categoryKeywords.containsKey(category)) {
      for (var keyword in _categoryKeywords[category]!) {
        for (var word in wordFreq.keys) {
          if (word.contains(keyword)) {
            wordFreq[word] = (wordFreq[word] ?? 0) + 5;
          }
        }
      }
    }

    // Frekansa göre sırala ve ilk 5'i al
    final sortedWords = wordFreq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return sortedWords.take(5).map((e) => e.key).toList();
  }

  /// En iyi başlığı seçer
  String _selectBestTitle(String firstSentence, List<String> keywords, String fullContent) {
    // İlk cümle yeterince iyi mi?
    if (_isGoodTitle(firstSentence)) {
      return _formatTitle(firstSentence);
    }

    // Anahtar kelimelerden başlık oluştur
    if (keywords.isNotEmpty) {
      // İçerikte anahtar kelimeleri içeren en iyi cümleyi bul
      final sentences = fullContent.split(RegExp(r'[.!?\n]'))
          .where((s) => s.trim().isNotEmpty)
          .toList();

      for (var sentence in sentences) {
        final sentenceLower = sentence.toLowerCase();
        final matchCount = keywords.where((k) => sentenceLower.contains(k)).length;
        
        // En az 2 anahtar kelime içeriyorsa bu cümleyi kullan
        if (matchCount >= 2 && sentence.length > 10 && sentence.length < 60) {
          return _formatTitle(sentence);
        }
      }

      // Hiçbiri uygun değilse ilk 3 anahtar kelimeyi birleştir
      return _formatTitle(keywords.take(3).join(' '));
    }

    // Hiçbir şey bulamadıysak ilk cümleyi kullan
    return _formatTitle(firstSentence);
  }

  /// Başlığın kalitesini değerlendirir
  bool _isGoodTitle(String title) {
    // Çok kısa veya çok uzun olmamalı
    if (title.length < 10 || title.length > 60) return false;

    // Sadece sayı veya özel karakter içermemeli
    if (!title.contains(RegExp(r'[a-zA-ZçğıöşüÇĞİÖŞÜ]'))) return false;

    // En az 2 kelime içermeli
    if (title.trim().split(RegExp(r'\s+')).length < 2) return false;

    return true;
  }

  /// Başlığı formatlar
  String _formatTitle(String title) {
    // Gereksiz boşlukları temizle
    title = title.trim().replaceAll(RegExp(r'\s+'), ' ');

    // İlk harfi büyük yap
    if (title.isNotEmpty) {
      title = title[0].toUpperCase() + title.substring(1);
    }

    // 50 karakterden uzunsa kısalt
    if (title.length > 50) {
      title = '${title.substring(0, 47)}...';
    }

    return title;
  }

  /// İçeriğe göre en uygun kategoriyi tahmin eder
  String predictCategory(String content) {
    if (content.trim().isEmpty) return 'kisisel';
    
    final contentLower = content.toLowerCase();
    final scores = <String, int>{};
    
    _categoryKeywords.forEach((category, keywords) {
      int score = 0;
      for (var keyword in keywords) {
        if (contentLower.contains(keyword)) {
          score += 1;
        }
      }
      if (score > 0) {
        scores[category] = score;
      }
    });
    
    if (scores.isEmpty) {
      return 'diger';
    }
    
    var bestCategory = 'kisisel';
    int maxScore = 0;
    scores.forEach((category, score) {
      if (score > maxScore) {
        maxScore = score;
        bestCategory = category;
      }
    });
    
    return bestCategory;
  }

  /// Kategoriye göre başlık önerisi üretir
  String generateCategoryBasedTitle(String content, String category) {
    final baseTitle = generateTitle(content, category: category);
    
    // Kategori emoji'si ekle
    final categoryEmoji = _getCategoryEmoji(category);
    return '$categoryEmoji $baseTitle';
  }

  String _getCategoryEmoji(String category) {
    switch (category) {
      case 'ders': return '📚';
      case 'alisveris': return '🛒';
      case 'toplanti': return '💼';
      case 'kisisel': return '✨';
      default: return '📝';
    }
  }

  /// Birden fazla başlık önerisi üretir
  List<String> generateMultipleTitles(String content, {String? category}) {
    final titles = <String>[];

    // 1. İlk cümle bazlı
    final firstSentence = _extractFirstSentence(content);
    if (_isGoodTitle(firstSentence)) {
      titles.add(_formatTitle(firstSentence));
    }

    // 2. Anahtar kelime bazlı
    final keywords = _extractKeywords(content, category);
    if (keywords.length >= 2) {
      titles.add(_formatTitle(keywords.take(3).join(' ')));
    }

    // 3. İlk birkaç kelime
    final words = content.trim().split(RegExp(r'\s+'));
    if (words.length >= 3) {
      final firstWords = words.take(5).join(' ');
      titles.add(_formatTitle(firstWords));
    }

    // Tekrarları kaldır ve en fazla 3 öneri döndür
    return titles.toSet().take(3).toList();
  }
}
