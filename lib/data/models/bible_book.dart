class BibleBook {
  final int id;
  final String name;
  final String? abbreviation;
  final int chaptersCount;
  final String testament; // 'old' or 'new'

  const BibleBook({
    required this.id,
    required this.name,
    this.abbreviation,
    required this.chaptersCount,
    required this.testament,
  });

  factory BibleBook.fromJson(Map<String, dynamic> json) {
    return BibleBook(
      id: json['id'] as int,
      name: json['name'] as String,
      abbreviation: json['abbreviation'] as String?,
      chaptersCount: json['chapters_count'] as int,
      testament: json['testament'] as String,
    );
  }
}

class Chapter {
  final int number;
  final int bookId;
  final List<ChapterVerse> verses;

  const Chapter({
    required this.number,
    required this.bookId,
    required this.verses,
  });

  factory Chapter.fromJson(Map<String, dynamic> json) {
    return Chapter(
      number: json['number'] as int,
      bookId: json['book_id'] as int,
      verses:
          (json['verses'] as List<dynamic>?)
              ?.map((v) => ChapterVerse.fromJson(v as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

class ChapterVerse {
  final int number;
  final String text;
  final String? audioUrl;

  const ChapterVerse({required this.number, required this.text, this.audioUrl});

  factory ChapterVerse.fromJson(Map<String, dynamic> json) {
    return ChapterVerse(
      number: json['number'] as int,
      text: json['text'] as String,
      audioUrl: json['audio_url'] as String?,
    );
  }
}
