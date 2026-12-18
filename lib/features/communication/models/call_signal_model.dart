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
///
/// Penting: Supabase `realtime_client` menimpa key `payload['type']` menjadi
/// `'broadcast'` saat mengirim broadcast. Karena itu, SDP type disimpan pada
/// key `'sdp_type'` dan selalu dinormalisasi agar hanya bernilai RTCSdpType sah
/// (`'offer'`, `'answer'`, `'pranswer'`, `'rollback'`).
class IncomingCallOffer {
  const IncomingCallOffer({
    required this.offerId,
    required this.callerId,
    required this.callerName,
    required this.sdp,
    required this.sdpType,
  });

  static const Set<String> validSdpTypes = {
    'offer',
    'answer',
    'pranswer',
    'rollback',
  };

  final String offerId;
  final String callerId;
  final String callerName;
  final String sdp;
  final String sdpType;

  /// Memastikan nilai SDP type hanya salah satu enum `RTCSdpType` yang sah
  /// (mencegah `'broadcast'`, `null`, atau string kosong masuk ke WebRTC).
  static String normalizeSdpType(Object? raw, {required String fallback}) {
    final normalized = raw?.toString().trim().toLowerCase() ?? '';
    if (validSdpTypes.contains(normalized)) {
      return normalized;
    }
    return fallback;
  }

  factory IncomingCallOffer.fromPayload(Map<String, dynamic> payload) {
    final rawType = payload['sdp_type'] ?? payload['type'];
    return IncomingCallOffer(
      offerId: payload['offer_id']?.toString() ?? '',
      callerId: payload['sender_id']?.toString() ?? '',
      callerName: payload['caller_name']?.toString() ?? 'Pengguna SWARA',
      sdp: payload['sdp']?.toString() ?? '',
      sdpType: normalizeSdpType(rawType, fallback: 'offer'),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'offer_id': offerId,
      'sender_id': callerId,
      'caller_name': callerName,
      'sdp': sdp,
      'sdp_type': normalizeSdpType(sdpType, fallback: 'offer'),
    };
  }
}
