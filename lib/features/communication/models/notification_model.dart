/// Tipe notifikasi resmi sesuai constraint `public.notifications.type` di Supabase.
class NotificationType {
  NotificationType._();

  static const String all = 'all';
  static const String chat = 'chat';
  static const String offer = 'offer';
  static const String reserved = 'reserved';
  static const String escrow = 'escrow';
  static const String dispute = 'dispute';
  static const String kyc = 'kyc';

  /// Daftar tipe filter yang ditampilkan pada `NotificationsScreen`.
  static const List<String> filterOptions = [
    all,
    chat,
    offer,
    reserved,
    escrow,
    dispute,
    kyc,
  ];

  /// Label Bahasa Indonesia ramah pengguna untuk setiap tipe notifikasi.
  static String labelFor(String type) {
    switch (type) {
      case all:
        return 'Semua';
      case chat:
        return 'Chat';
      case offer:
        return 'Penawaran';
      case reserved:
        return 'Reserved';
      case escrow:
        return 'Escrow';
      case dispute:
        return 'Sengketa';
      case kyc:
        return 'KYC';
      default:
        return type;
    }
  }
}

/// Entity notifikasi pada tabel `public.notifications`.
class NotificationModel {
  const NotificationModel({
    required this.id,
    required this.userId,
    required this.title,
    required this.body,
    required this.type,
    this.relatedId,
    required this.isRead,
    required this.createdAt,
  });

  final String id;
  final String userId;
  final String title;
  final String body;
  final String type;
  final String? relatedId;
  final bool isRead;
  final DateTime createdAt;

  bool get isUnread => !isRead;
  String get typeLabel => NotificationType.labelFor(type);

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    return NotificationModel(
      id: json['id']?.toString() ?? '',
      userId: json['user_id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Notifikasi SWARA',
      body: json['body']?.toString() ?? '',
      type: json['type']?.toString() ?? NotificationType.chat,
      relatedId: json['related_id']?.toString(),
      isRead: json['is_read'] == true,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'user_id': userId,
      'title': title,
      'body': body,
      'type': type,
      'related_id': relatedId,
      'is_read': isRead,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }

  NotificationModel copyWith({
    String? title,
    String? body,
    String? type,
    String? relatedId,
    bool? isRead,
    DateTime? createdAt,
  }) {
    return NotificationModel(
      id: id,
      userId: userId,
      title: title ?? this.title,
      body: body ?? this.body,
      type: type ?? this.type,
      relatedId: relatedId ?? this.relatedId,
      isRead: isRead ?? this.isRead,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
