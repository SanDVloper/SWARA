/// Ringkasan satu percakapan negosiasi yang terikat pada satu `offer_id`.
///
/// Menggabungkan informasi dari tabel `offers`, `items`, view privasi
/// `public_profiles` (tanpa data sensitif), dan pesan terakhir dari `messages`.
class ChatThreadModel {
  const ChatThreadModel({
    required this.offerId,
    required this.offerType,
    required this.offerStatus,
    required this.logisticsType,
    required this.cashTopup,
    required this.valueGapPercent,
    required this.targetItemId,
    required this.targetItemTitle,
    required this.targetItemValue,
    this.targetItemPhotoUrl,
    this.offeredItemId,
    this.offeredItemTitle,
    this.offeredItemValue,
    required this.partnerId,
    required this.partnerName,
    required this.partnerCity,
    required this.partnerKycStatus,
    this.lastMessage,
    this.lastMessageType,
    required this.lastMessageAt,
    required this.isCurrentUserProposer,
    this.unreadCount = 0,
  });

  final String offerId;
  final String offerType; // 'beli' | 'barter' | 'tukar_tambah'
  final String offerStatus;
  final String logisticsType; // 'ekspedisi' | 'cod'
  final int cashTopup;
  final double valueGapPercent;

  final String targetItemId;
  final String targetItemTitle;
  final int targetItemValue;
  final String? targetItemPhotoUrl;

  final String? offeredItemId;
  final String? offeredItemTitle;
  final int? offeredItemValue;

  final String partnerId;
  final String partnerName;
  final String partnerCity;
  final String partnerKycStatus;

  final String? lastMessage;
  final String? lastMessageType;
  final DateTime lastMessageAt;
  final bool isCurrentUserProposer;
  final int unreadCount;

  bool get isPartnerVerified => partnerKycStatus == 'verified';
  bool get isEscrow => logisticsType == 'ekspedisi';
  bool get isCod => logisticsType == 'cod';
  bool get isCompleted =>
      offerStatus == 'completed' || offerStatus == 'auto_completed';
  bool get isCodCompleted => isCod && isCompleted;
  bool get isCodOngoing =>
      isCod &&
      (offerStatus == 'pending' ||
          offerStatus == 'accepted' ||
          offerStatus == 'shipped');
  bool get canConfirmCod =>
      isCod && (offerStatus == 'accepted' || offerStatus == 'shipped');
  bool get hasValueGapWarning => valueGapPercent > 20.0;
  bool get hasUnread => unreadCount > 0;

  ChatThreadModel copyWith({
    String? offerStatus,
    String? lastMessage,
    String? lastMessageType,
    DateTime? lastMessageAt,
    int? unreadCount,
  }) {
    return ChatThreadModel(
      offerId: offerId,
      offerType: offerType,
      offerStatus: offerStatus ?? this.offerStatus,
      logisticsType: logisticsType,
      cashTopup: cashTopup,
      valueGapPercent: valueGapPercent,
      targetItemId: targetItemId,
      targetItemTitle: targetItemTitle,
      targetItemValue: targetItemValue,
      targetItemPhotoUrl: targetItemPhotoUrl,
      offeredItemId: offeredItemId,
      offeredItemTitle: offeredItemTitle,
      offeredItemValue: offeredItemValue,
      partnerId: partnerId,
      partnerName: partnerName,
      partnerCity: partnerCity,
      partnerKycStatus: partnerKycStatus,
      lastMessage: lastMessage ?? this.lastMessage,
      lastMessageType: lastMessageType ?? this.lastMessageType,
      lastMessageAt: lastMessageAt ?? this.lastMessageAt,
      isCurrentUserProposer: isCurrentUserProposer,
      unreadCount: unreadCount ?? this.unreadCount,
    );
  }
}
