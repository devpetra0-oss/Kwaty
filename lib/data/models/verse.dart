class Verse {
  final int id;
  final String text;
  final String reference;
  final String? comment;

  const Verse({
    required this.id,
    required this.text,
    required this.reference,
    this.comment,
  });

  factory Verse.fromJson(Map<String, dynamic> json) {
    return Verse(
      id: json['id'] as int,
      text: json['text'] as String,
      reference: json['reference'] as String,
      comment: json['comment'] as String?,
    );
  }
}
