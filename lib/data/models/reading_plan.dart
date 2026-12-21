class ReadingPlan {
  final int id;
  final String name;
  final int totalDays;
  final int currentDay;
  final double progress;

  const ReadingPlan({
    required this.id,
    required this.name,
    required this.totalDays,
    required this.currentDay,
    required this.progress,
  });

  factory ReadingPlan.fromJson(Map<String, dynamic> json) {
    return ReadingPlan(
      id: json['id'] as int,
      name: json['name'] as String,
      totalDays: json['total_days'] as int,
      currentDay: json['current_day'] as int,
      progress: (json['progress'] as num).toDouble(),
    );
  }
}

class PlanReading {
  final int id;
  final int bookId;
  final String bookName;
  final String? abbreviation;
  final int fromChapter;
  final int toChapter;
  final String? meditation;
  final String? explanation;

  const PlanReading({
    required this.id,
    required this.bookId,
    required this.bookName,
    this.abbreviation,
    required this.fromChapter,
    required this.toChapter,
    this.meditation,
    this.explanation,
  });

  factory PlanReading.fromJson(Map<String, dynamic> json) {
    return PlanReading(
      id: json['id'] as int,
      bookId: json['book_id'] as int,
      bookName: json['book_name'] as String,
      abbreviation: json['abbreviation'] as String?,
      fromChapter: json['from_chapter'] as int,
      toChapter: json['to_chapter'] as int,
      meditation: json['meditation'] as String?,
      explanation: json['explanation'] as String?,
    );
  }
}
