class VerificationRequest {
  final String id;
  final String userId;
  final VerificationType type;
  final String verificationNumber;
  final VerificationStatus status;
  final String? dojahReference;
  final Map<String, dynamic>? verificationData;
  final String? errorMessage;
  final DateTime? verifiedAt;
  final DateTime? expiresAt;
  final DateTime createdAt;
  final DateTime updatedAt;

  VerificationRequest({
    required this.id,
    required this.userId,
    required this.type,
    required this.verificationNumber,
    required this.status,
    this.dojahReference,
    this.verificationData,
    this.errorMessage,
    this.verifiedAt,
    this.expiresAt,
    required this.createdAt,
    required this.updatedAt,
  });

  factory VerificationRequest.fromJson(Map<String, dynamic> json) {
    return VerificationRequest(
      id: json['id'],
      userId: json['user_id'],
      type: VerificationType.fromString(json['verification_type']),
      verificationNumber: json['verification_number'],
      status: VerificationStatus.fromString(json['status']),
      dojahReference: json['dojah_reference'],
      verificationData: json['verification_data'],
      errorMessage: json['error_message'],
      verifiedAt:
          json['verified_at'] != null
              ? DateTime.parse(json['verified_at'])
              : null,
      expiresAt:
          json['expires_at'] != null
              ? DateTime.parse(json['expires_at'])
              : null,
      createdAt: DateTime.parse(json['created_at']),
      updatedAt: DateTime.parse(json['updated_at']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'verification_type': type.value,
      'verification_number': verificationNumber,
      'status': status.value,
      'dojah_reference': dojahReference,
      'verification_data': verificationData,
      'error_message': errorMessage,
      'verified_at': verifiedAt?.toIso8601String(),
      'expires_at': expiresAt?.toIso8601String(),
      'created_at': createdAt.toIso8601String(),
      'updated_at': updatedAt.toIso8601String(),
    };
  }
}

enum VerificationType {
  nin('NIN'),
  cac('CAC');

  final String value;
  const VerificationType(this.value);

  static VerificationType fromString(String value) {
    return VerificationType.values.firstWhere((e) => e.value == value);
  }
}

enum VerificationStatus {
  pending('pending'),
  verified('verified'),
  failed('failed'),
  expired('expired');

  final String value;
  const VerificationStatus(this.value);

  static VerificationStatus fromString(String value) {
    return VerificationStatus.values.firstWhere((e) => e.value == value);
  }
}
