// ============================================================
// Model = "قالب" بيحوّل البيانات الجاية من السيرفر (JSON) لكائن Dart.
// السيرفر بيبعت:  {"id": "...", "full_name": "أحمد", "role": "customer"}
// منحوّله لـ:      Profile(id: ..., fullName: 'أحمد', role: 'customer')
// الفايدة: المحرر بيساعدك (profile.fullName) وما بتغلط بأسماء المفاتيح.
// ============================================================
class Profile {
  const Profile({required this.id, required this.fullName, required this.role});

  final String id;
  final String? fullName;
  final String role;

  bool get isAdmin => role == 'admin';

  factory Profile.fromJson(Map<String, dynamic> json) => Profile(
    id: json['id'] as String,
    fullName: json['full_name'] as String?,
    role: json['role'] as String,
  );
}
