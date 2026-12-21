class SenksarEntry {
  final int id;
  final String title;
  final String content;
  final String? copticDate;
  final String? gregorianDate;

  const SenksarEntry({
    required this.id,
    required this.title,
    required this.content,
    this.copticDate,
    this.gregorianDate,
  });

  factory SenksarEntry.fromJson(Map<String, dynamic> json) {
    return SenksarEntry(
      id: json['id'] as int,
      title: json['title'] as String,
      content: json['content'] as String,
      copticDate: json['coptic_date'] as String?,
      gregorianDate: json['gregorian_date'] as String?,
    );
  }
}
