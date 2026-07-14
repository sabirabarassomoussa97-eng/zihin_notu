class NoteAssistantService {
  // Turkish action keywords for task extraction
  static const List<String> _todoKeywords = [
    'al', 'sat', 'yap', 'et', 'ara', 'gönder', 'öde', 'hazırla',
    'çalış', 'unutma', 'lazım', 'gerek', 'bitir', 'kontrol',
    'buluş', 'git', 'yaz', 'oku', 'ödev', 'sınav', 'toplantı',
    'görüş', 'düzenle', 'liste', 'ekle', 'çıkar', 'lifecycle'
  ];

  static const List<String> _todoSuffixes = [
    'malıyım', 'meliyim', 'malıyız', 'meliyiz', 'alım', 'elim', 'acak', 'ecek', 'acağız', 'eceğiz'
  ];

  /// Generates a smart summary of the note
  String generateSummary(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return 'Not içeriği boş.';
    if (trimmed.length < 120) return 'Not özetlenemeyecek kadar kısa. En az 120 karakter olmalıdır.';

    // Split into sentences using a regex that handles Turkish punctuation
    final sentences = trimmed
        .split(RegExp(r'(?<=[.!?])\s+|\n+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    if (sentences.length <= 2) {
      return trimmed;
    }

    // Score sentences
    final Map<int, double> sentenceScores = {};
    for (int i = 0; i < sentences.length; i++) {
      final sentence = sentences[i].trim();
      double score = 0.0;

      // Position bias (first and last sentences are often important summaries)
      if (i == 0) score += 3.0;
      if (i == sentences.length - 1) score += 2.0;

      // Length bias: sentence should be informative but not too long
      final words = sentence.split(RegExp(r'\s+'));
      if (words.length >= 5 && words.length <= 15) {
        score += 2.0;
      } else if (words.length > 15 && words.length <= 25) {
        score += 1.0;
      }

      // Keyword boost
      final sentenceLower = sentence.toLowerCase();
      int keywordCount = 0;
      for (var kw in _todoKeywords) {
        if (sentenceLower.contains(kw)) {
          keywordCount++;
        }
      }
      score += keywordCount * 0.8;

      sentenceScores[i] = score;
    }

    // Sort by score descending and take top 2 or 3 sentences
    final sortedIndices = sentenceScores.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final countToTake = sentences.length <= 4 ? 2 : 3;
    final topIndices = sortedIndices.take(countToTake).map((e) => e.key).toList();

    // Re-sort by original chronological position in the note
    topIndices.sort();

    final summarySentences = topIndices.map((idx) {
      var s = sentences[idx].trim();
      // Ensure it ends with punctuation
      if (!s.endsWith('.') && !s.endsWith('!') && !s.endsWith('?')) {
        s += '.';
      }
      return s;
    }).toList();

    return summarySentences.join(' ');
  }

  /// Suggests 2-3 titles for the note
  List<String> suggestAlternativeTitles(String content, {String? category}) {
    final titles = <String>[];
    final trimmed = content.trim();
    if (trimmed.isEmpty) return ['Başlıksız Not'];

    // Title Option 1: Keyphrase-based (first sentence nouns)
    final sentences = trimmed.split(RegExp(r'[.!?\n]')).where((s) => s.trim().isNotEmpty).toList();
    if (sentences.isNotEmpty) {
      final first = sentences[0].trim();
      if (first.length > 5 && first.length < 50) {
        titles.add(first);
      }
    }

    // Title Option 2: Core Topic (extracted keywords)
    final words = trimmed.toLowerCase()
        .replaceAll(RegExp(r'[^\wçğıöşü\s]'), '')
        .split(RegExp(r'\s+'))
        .where((w) => w.length > 4)
        .toList();

    // Word frequencies
    final wordFreq = <String, int>{};
    for (var word in words) {
      wordFreq[word] = (wordFreq[word] ?? 0) + 1;
    }
    final sortedWords = wordFreq.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (sortedWords.isNotEmpty) {
      final topWord1 = sortedWords[0].key;
      final topWord2 = sortedWords.length > 1 ? sortedWords[1].key : '';
      
      String kwTitle = topWord1[0].toUpperCase() + topWord1.substring(1);
      if (topWord2.isNotEmpty) {
        kwTitle += ' ve ${topWord2[0].toUpperCase() + topWord2.substring(1)}';
      } else {
        kwTitle += ' Notları';
      }
      
      if (kwTitle.length < 45) {
        titles.add(kwTitle);
      }
    }

    // Title Option 3: Action oriented
    String categoryName = category ?? 'Genel';
    if (categoryName == 'alisveris') {
      titles.add('Alışveriş Listesi ve Planı');
    } else if (categoryName == 'ders') {
      titles.add('Çalışma ve Ders Notları');
    } else if (categoryName == 'toplanti') {
      titles.add('Toplantı Kararları ve Notları');
    } else {
      titles.add('Zihin Notu Günlüğü');
    }

    // Final fallback/clean titles
    final List<String> cleanTitles = [];
    for (var t in titles) {
      var formatted = t.trim().replaceAll(RegExp(r'\s+'), ' ');
      if (formatted.length > 40) {
        formatted = '${formatted.substring(0, 37)}...';
      }
      // Capitalize first letter
      formatted = formatted[0].toUpperCase() + formatted.substring(1);
      cleanTitles.add(formatted);
    }

    // Make sure we have 3 unique titles
    final uniqueTitles = cleanTitles.toSet().toList();
    while (uniqueTitles.length < 3) {
      uniqueTitles.add('Zihin Notu #${DateTime.now().millisecondsSinceEpoch % 1000}');
    }
    return uniqueTitles.take(3).toList();
  }

  /// Extracts TODO items from the note content
  List<String> extractTodos(String content) {
    final trimmed = content.trim();
    if (trimmed.isEmpty) return [];

    final todos = <String>[];
    // Split by lines or sentences
    final items = trimmed
        .split(RegExp(r'\n+|\s*(?<=[.!?])\s+'))
        .where((s) => s.trim().isNotEmpty)
        .toList();

    for (var item in items) {
      var text = item.trim();

      // Check if it's already a bullet list
      if (text.startsWith('-') || text.startsWith('*') || text.startsWith('•')) {
        text = text.substring(1).trim();
      } else if (RegExp(r'^\d+[\.\)]').hasMatch(text)) {
        text = text.replaceFirst(RegExp(r'^\d+[\.\)]'), '').trim();
      }

      if (text.isEmpty) continue;

      final textLower = text.toLowerCase();
      bool isTodo = false;

      // Rule 1: Starts with todo bullet in original text
      if (item.trim().startsWith('-') || item.trim().startsWith('*') || item.trim().startsWith('•') || RegExp(r'^\d+[\.\)]').hasMatch(item.trim())) {
        isTodo = true;
      }

      // Rule 2: Contains action keywords
      if (!isTodo) {
        for (var kw in _todoKeywords) {
          if (textLower.contains(kw)) {
            // Additional check to make sure it's not a generic word
            isTodo = true;
            break;
          }
        }
      }

      // Rule 3: Contains action suffixes
      if (!isTodo) {
        for (var suffix in _todoSuffixes) {
          if (textLower.endsWith(suffix) || textLower.contains('$suffix ')) {
            isTodo = true;
            break;
          }
        }
      }

      if (isTodo) {
        // Clean punctuation at end of TODO (like period)
        if (text.endsWith('.') || text.endsWith(',') || text.endsWith(';') || text.endsWith(':')) {
          text = text.substring(0, text.length - 1).trim();
        }

        // Capitalize first letter
        if (text.isNotEmpty) {
          text = text[0].toUpperCase() + text.substring(1);
          // Keep TODO length reasonable (e.g. 6 to 80 chars)
          if (text.length >= 6 && text.length <= 80 && !todos.contains(text)) {
            todos.add(text);
          }
        }
      }
    }

    return todos;
  }
}
