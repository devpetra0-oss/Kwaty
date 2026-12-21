class Message {
  final int id;
  final String text;
  final bool isRead;
  final DateTime? createdAt;

  const Message({
    required this.id,
    required this.text,
    required this.isRead,
    this.createdAt,
  });

  factory Message.fromJson(Map<String, dynamic> json) {
    return Message(
      id: json['id'] as int,
      text: json['text'] as String,
      isRead: json['read'] == 1 || json['read'] == true,
      createdAt: json['created_at'] != null
          ? DateTime.parse(json['created_at'] as String)
          : null,
    );
  }
}
