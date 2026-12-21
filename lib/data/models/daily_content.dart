class DailyContent {
  final int id;
  final String title;
  final String content;
  final String type; // verse, fathers, prayer, training, puzzle, info, life
  final String? imageUrl;
  final DateTime? date;

  const DailyContent({
    required this.id,
    required this.title,
    required this.content,
    required this.type,
    this.imageUrl,
    this.date,
  });

  factory DailyContent.fromJson(Map<String, dynamic> json) {
    return DailyContent(
      id: json['id'] as int,
      title: json['title'] as String,
      content: json['content'] as String,
      type: json['type'] as String,
      imageUrl: json['image_url'] as String?,
      date: json['date'] != null
          ? DateTime.parse(json['date'] as String)
          : null,
    );
  }
}
