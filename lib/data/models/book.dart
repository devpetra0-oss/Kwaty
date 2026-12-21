/// A section inside a collection (e.g. «تأملات» in كتب الأنبا يوأنس).
class LibrarySection {
  final int id;
  final String name;
  final int booksCount;
  const LibrarySection(this.id, this.name, this.booksCount);

  factory LibrarySection.fromJson(Map<String, dynamic> j) => LibrarySection(
    j['id'] as int,
    j['name'] as String? ?? '',
    j['books_count'] as int? ?? 0,
  );
}

/// A collection (ركن) of the library, e.g. «كتب الأنبا يوأنس».
class BookCollection {
  final int id;
  final String name;
  final String? subtitle;
  final String? description;
  final String? imageUrl; // public, no token
  final int booksCount;
  final List<LibrarySection> sections;

  const BookCollection({
    required this.id,
    required this.name,
    this.subtitle,
    this.description,
    this.imageUrl,
    this.booksCount = 0,
    this.sections = const [],
  });

  factory BookCollection.fromJson(Map<String, dynamic> j) => BookCollection(
    id: j['id'] as int,
    name: j['name'] as String? ?? '',
    subtitle: j['subtitle'] as String?,
    description: j['description'] as String?,
    imageUrl: j['image_url'] as String?,
    booksCount: j['books_count'] as int? ?? 0,
    sections: [
      for (final s in (j['sections'] as List? ?? const []))
        LibrarySection.fromJson(s as Map<String, dynamic>),
    ],
  );
}

/// My reading position in a book.
class BookProgress {
  /// EPUB CFI the reader saved (null if the server sent something else).
  final String? cfi;
  final double progression; // 0–1
  const BookProgress(this.cfi, this.progression);

  static BookProgress? fromJson(Object? j) {
    if (j is! Map) return null;
    final loc = j['locator'];
    String? cfi;
    if (loc is String) {
      cfi = loc;
    } else if (loc is Map && loc['cfi'] is String) {
      cfi = loc['cfi'] as String;
    } else if (loc is List && loc.isNotEmpty && loc.first is String) {
      cfi = loc.first as String;
    }
    return BookProgress(cfi, (j['progression'] as num?)?.toDouble() ?? 0);
  }
}

/// A published EPUB book.
class Book {
  final int id;
  final String title;
  final String? author;
  final String? description;
  final String? language;
  final LibrarySection? category;
  final int? collectionId;
  final String? collectionName;
  final String? coverUrl; // public
  final String downloadUrl; // needs the Bearer token
  final int fileSize;
  final String sha256;
  final BookProgress? progress;

  const Book({
    required this.id,
    required this.title,
    this.author,
    this.description,
    this.language,
    this.category,
    this.collectionId,
    this.collectionName,
    this.coverUrl,
    required this.downloadUrl,
    this.fileSize = 0,
    this.sha256 = '',
    this.progress,
  });

  factory Book.fromJson(Map<String, dynamic> j) {
    final cat = j['category'];
    final col = j['collection'];
    return Book(
      id: j['id'] as int,
      title: j['title'] as String? ?? '',
      author: j['author'] as String?,
      description: j['description'] as String?,
      language: j['language'] as String?,
      category: cat is Map<String, dynamic>
          ? LibrarySection(cat['id'] as int, cat['name'] as String? ?? '', 0)
          : null,
      collectionId: col is Map ? col['id'] as int? : null,
      collectionName: col is Map ? col['name'] as String? : null,
      coverUrl: j['cover_url'] as String?,
      downloadUrl: j['download_url'] as String? ?? '',
      fileSize: j['file_size'] as int? ?? 0,
      sha256: j['sha256'] as String? ?? '',
      progress: BookProgress.fromJson(j['progress']),
    );
  }

  Book withProgress(BookProgress? p) => Book(
    id: id,
    title: title,
    author: author,
    description: description,
    language: language,
    category: category,
    collectionId: collectionId,
    collectionName: collectionName,
    coverUrl: coverUrl,
    downloadUrl: downloadUrl,
    fileSize: fileSize,
    sha256: sha256,
    progress: p,
  );
}
