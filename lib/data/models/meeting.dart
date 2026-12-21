class Meeting {
  final int id;
  final String name;
  final String code;
  final String date;
  final int membersCount;

  const Meeting({
    required this.id,
    required this.name,
    required this.code,
    required this.date,
    required this.membersCount,
  });

  factory Meeting.fromJson(Map<String, dynamic> json) {
    return Meeting(
      id: json['id'] as int,
      name: json['name'] as String,
      code: json['code'] as String,
      date: json['date'] as String,
      membersCount: json['members_count'] as int,
    );
  }
}
