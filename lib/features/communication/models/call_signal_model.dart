/// Status siklus hidup panggilan suara (Real-Time Voice Call - T17).
enum CallStatus {
  idle,
  outgoingRinging,
  incomingRinging,
  connected,
  ended,
  error,
}

/// Hasil pengecekan izin mikrofon perangkat sebelum memulai sesi audio WebRTC.
enum MicPermissionResult {
  granted,
  denied,
  permanentlyDenied,
}

/// Nama event resmi yang dipertukarkan pada Supabase Realtime Broadcast Channel
/// `call:<offer_id>` tanpa memerlukan perubahan skema tabel SQL.
class CallSignalEvent {
  CallSignalEvent._();

  static const String callOffer = 'call_offer';
  static const String callAnswer = 'call_answer';
  static const String iceCandidate = 'ice_candidate';
  static const String callReject = 'call_reject';
  static const String callEnd = 'call_end';
}

/// Payload sinyal yang diterima melalui channel `call:<offer_id>`.
class CallSignalMessage {
  const CallSignalMessage({
    required this.event,
    required this.senderId,
    required this.payload,
  });

  final String event;
  final String senderId;
  final Map<String, dynamic> payload;
}

/// Data panggilan masuk (SDP Offer + identitas pemanggil) yang diterima dari
/// lawan bicara melalui Supabase Realtime Broadcast.
class IncomingCallOffer {
  const IncomingCallOffer({
    required this.offerId,
    required this.callerId,
    required this.callerName,
    required this.sdp,
    required this.sdpType,
  });

  final String offerId;
  final String callerId;
  final String callerName;
  final String sdp;
  final String sdpType;

  factory IncomingCallOffer.fromPayload(Map<String, dynamic> payload) {
    return IncomingCallOffer(
      offerId: payload['offer_id']?.toString() ?? '',
      callerId: payload['sender_id']?.toString() ?? '',
      callerName: payload['caller_name']?.toString() ?? 'Pengguna SWARA',
      sdp: payload['sdp']?.toString() ?? '',
      sdpType: payload['type']?.toString() ?? 'offer',
    );
  }
}
