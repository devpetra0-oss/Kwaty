class HymnCategory {
  final int id;
  final String name;
  final int order;

  const HymnCategory({
    required this.id,
    required this.name,
    required this.order,
  });

  factory HymnCategory.fromJson(Map<String, dynamic> json) {
    return HymnCategory(
      id: json['id'] as int,
      name: json['name'] as String,
      order: json['order'] as int,
    );
  }
}

class HymnTitle {
  final int id;
  final String titleAr;
  final String? subtitleAr;
  final int categoryId;

  const HymnTitle({
    required this.id,
    required this.titleAr,
    this.subtitleAr,
    required this.categoryId,
  });

  factory HymnTitle.fromJson(Map<String, dynamic> json) {
    return HymnTitle(
      id: json['id'] as int,
      titleAr: json['title_ar'] as String,
      subtitleAr: json['subtitle_ar'] as String?,
      categoryId: json['category_id'] as int,
    );
  }
}

class HymnContent {
  final int id;
  final int titleId;
  final String? arabic;
  final String? english;
  final String? coptic;
  final String? copticArabic;

  const HymnContent({
    required this.id,
    required this.titleId,
    this.arabic,
    this.english,
    this.coptic,
    this.copticArabic,
  });

  factory HymnContent.fromJson(Map<String, dynamic> json) {
    return HymnContent(
      id: json['id'] as int,
      titleId: json['title_id'] as int,
      arabic: json['arabic'] as String?,
      english: json['english'] as String?,
      coptic: json['coptic'] as String?,
      copticArabic: json['coptic_arabic'] as String?,
    );
  }
}
