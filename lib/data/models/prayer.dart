class PrayerHour {
  final int id;
  final String name;
  final int order;

  const PrayerHour({required this.id, required this.name, required this.order});

  factory PrayerHour.fromJson(Map<String, dynamic> json) {
    return PrayerHour(
      id: json['id'] as int,
      name: json['name'] as String,
      order: json['order'] as int,
    );
  }
}

class PrayerContent {
  final int id;
  final int hourId;
  final String textAr;
  final String? textEn;
  final int order;

  const PrayerContent({
    required this.id,
    required this.hourId,
    required this.textAr,
    this.textEn,
    required this.order,
  });

  factory PrayerContent.fromJson(Map<String, dynamic> json) {
    return PrayerContent(
      id: json['id'] as int,
      hourId: json['hour_id'] as int,
      textAr: json['text_ar'] as String,
      textEn: json['text_en'] as String?,
      order: json['order'] as int,
    );
  }
}
