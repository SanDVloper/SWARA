/// Tipe pesan resmi sesuai constraint `public.messages.message_type` di Supabase.
class MessageType {
  MessageType._();

  static const String text = 'text';
  static const String offerCard = 'offer_card';
  static const String callLog = 'call_log';
}

/// Entity pesan pada tabel `public.messages` (chat negosiasi & log telepon).
class MessageModel {
  const MessageModel({
    required this.id,
    required this.offerId,
    required this.senderId,
    required this.receiverId,
    required this.content,
    required this.messageType,
    required this.createdAt,
  });

  final String id;
  final String offerId;
  final String senderId;
  final String receiverId;
  final String content;
  final String messageType;
  final DateTime createdAt;

  bool get isText => messageType == MessageType.text;
  bool get isOfferCard => messageType == MessageType.offerCard;
  bool get isCallLog => messageType == MessageType.callLog;

  /// Mengecek apakah pesan ini dikirim oleh pengguna dengan `userId` tertentu.
  bool isSentBy(String userId) => senderId == userId;

  factory MessageModel.fromJson(Map<String, dynamic> json) {
    return MessageModel(
      id: json['id']?.toString() ?? '',
      offerId: json['offer_id']?.toString() ?? '',
      senderId: json['sender_id']?.toString() ?? '',
      receiverId: json['receiver_id']?.toString() ?? '',
      content: json['content']?.toString() ?? '',
      messageType: json['message_type']?.toString() ?? MessageType.text,
      createdAt:
          DateTime.tryParse(json['created_at']?.toString() ?? '')?.toLocal() ??
          DateTime.now(),
    );
  }

  /// Payload untuk operasi `INSERT` ke tabel `public.messages`.
  Map<String, dynamic> toInsertJson() {
    return {
      'offer_id': offerId,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'content': content,
      'message_type': messageType,
    };
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'offer_id': offerId,
      'sender_id': senderId,
      'receiver_id': receiverId,
      'content': content,
      'message_type': messageType,
      'created_at': createdAt.toUtc().toIso8601String(),
    };
  }
}
