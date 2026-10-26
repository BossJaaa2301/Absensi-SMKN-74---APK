class Teacher {
  final String id;
  final String name;
  final String nip;
  final String email;
  final String subject; // Mata pelajaran
  final String? gender;

  Teacher({
    required this.id,
    required this.name,
    required this.nip,
    this.email = '',
    this.subject = '',
    this.gender,
  });

  factory Teacher.fromJson(Map<String, dynamic> json) {
    return Teacher(
      id: (json['id'] ?? json['user_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      nip: (json['nip'] ?? json['nis_nip'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      subject: (json['subject'] ?? json['subject_name'] ?? '-').toString(),
      gender: json['gender']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'nip': nip,
      'email': email,
      'subject': subject,
      if (gender != null) 'gender': gender,
    };
  }

  Teacher copyWith({
    String? id,
    String? name,
    String? nip,
    String? email,
    String? subject,
    String? gender,
  }) {
    return Teacher(
      id: id ?? this.id,
      name: name ?? this.name,
      nip: nip ?? this.nip,
      email: email ?? this.email,
      subject: subject ?? this.subject,
      gender: gender ?? this.gender,
    );
  }
}