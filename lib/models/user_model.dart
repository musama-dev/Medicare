class UserModel {
  final String uid;
  final String fullName;
  final String email;
  final String? photoBase64;

  UserModel({
    required this.uid,
    required this.fullName,
    required this.email,
    this.photoBase64,
  });

  UserModel copyWith({
    String? uid,
    String? fullName,
    String? email,
    String? photoBase64,
    bool clearPhoto = false,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      fullName: fullName ?? this.fullName,
      email: email ?? this.email,
      photoBase64: clearPhoto ? null : (photoBase64 ?? this.photoBase64),
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'fullName': fullName,
      'email': email,
      'photoBase64': photoBase64,
    };
  }

  factory UserModel.fromMap(Map<String, dynamic> map) {
    return UserModel(
      uid: map['uid'] ?? '',
      fullName: map['fullName'] ?? '',
      email: map['email'] ?? '',
      photoBase64: map['photoBase64'] as String?,
    );
  }
}
