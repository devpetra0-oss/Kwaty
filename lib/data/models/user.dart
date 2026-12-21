/// `AppUserResource` from the Kwaty API.
class AppUser {
  final int id;
  final String name;
  final String email;
  final String? platform;
  final DateTime? createdAt;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    this.platform,
    this.createdAt,
  });

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
    id: (json['id'] as num).toInt(),
    name: json['name'] as String? ?? '',
    email: json['email'] as String? ?? '',
    platform: json['platform'] as String?,
    createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'email': email,
    'platform': platform,
    'created_at': createdAt?.toIso8601String(),
  };
}
