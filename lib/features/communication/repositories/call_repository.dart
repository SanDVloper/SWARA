import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/communication/models/call_signal_model.dart';

/// Repository sinyal & audio WebRTC untuk fitur Real-Time Voice Call (T17).
///
/// Satu-satunya lapisan yang berinteraksi langsung dengan:
/// - `flutter_webrtc` (STUN Google publik, `RTCPeerConnection`, audio stream)
/// - `permission_handler` (izin mikrofon perangkat)
/// - Supabase Realtime Broadcast Channel (`call:<offer_id>`) untuk bertukar
///   SDP Offer, SDP Answer, ICE Candidates, serta sinyal hangup/reject.
class CallRepository {
  CallRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  /// Konfigurasi ICE/STUN publik Google untuk negosiasi koneksi P2P WebRTC.
  static const Map<String, dynamic> rtcConfiguration = {
    'iceServers': [
      {'urls': 'stun:stun.l.google.com:19302'},
    ],
  };

  /// Constraint media khusus panggilan suara (audio-only, tanpa video).
  static const Map<String, dynamic> _audioConstraints = {
    'audio': true,
    'video': false,
  };

  RealtimeChannel? _signalChannel;
  String? _activeChannelOfferId;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;

  final List<RTCIceCandidate> _pendingRemoteCandidates = [];
  bool _hasRemoteDescription = false;

  SupabaseClient get _client => _overrideClient ?? SupabaseConfig.client;

  /// Mengambil ID user Supabase yang sedang login, atau `null` jika belum login.
  String? get currentUserId {
    if (_overrideClient != null) {
      return _overrideClient.auth.currentUser?.id;
    }
    if (!SupabaseConfig.isConfigured) return null;
    return SupabaseConfig.client.auth.currentUser?.id;
  }

  /// Bernilai `true` apabila sesi autentikasi Supabase aktif.
  bool get isAuthenticated => currentUserId != null;

  /// Nama tampilan user aktif dari metadata auth Supabase (fallback aman).
  String get currentUserDisplayName {
    if (!isAuthenticated) return 'Pengguna SWARA';
    final user = _client.auth.currentUser;
    final metaName = user?.userMetadata?['full_name']?.toString().trim();
    if (metaName != null && metaName.isNotEmpty) return metaName;
    final email = user?.email ?? '';
    if (email.contains('@')) return email.split('@').first;
    return 'Pengguna SWARA';
  }

  /// Nama channel broadcast Supabase untuk satu ruang negosiasi `offerId`.
  static String channelNameForOffer(String offerId) => 'call:$offerId';

  // ---------------------------------------------------------------------------
  // 1. IZIN MIKROFON PERANGKAT
  // ---------------------------------------------------------------------------

  /// Memeriksa dan meminta izin mikrofon perangkat secara eksplisit.
  Future<MicPermissionResult> ensureMicrophonePermission() async {
    try {
      final currentStatus = await Permission.microphone.status;
      if (currentStatus.isGranted) {
        return MicPermissionResult.granted;
      }

      if (currentStatus.isPermanentlyDenied) {
        return MicPermissionResult.permanentlyDenied;
      }

      final requested = await Permission.microphone.request();
      if (requested.isGranted) {
        return MicPermissionResult.granted;
      }
      if (requested.isPermanentlyDenied) {
        return MicPermissionResult.permanentlyDenied;
      }
      return MicPermissionResult.denied;
    } catch (_) {
      // Pada platform non-mobile atau environment test yang tidak mendukung plugin.
      return MicPermissionResult.denied;
    }
  }

  /// Membuka halaman pengaturan izin aplikasi di perangkat (jika ditolak permanen).
  Future<bool> openDeviceAppSettings() async {
    try {
      return await openAppSettings();
    } catch (_) {
      return false;
    }
  }

  // ---------------------------------------------------------------------------
  // 2. SUPABASE REALTIME BROADCAST SIGNALING (`call:<offer_id>`)
  // ---------------------------------------------------------------------------

  /// Bergabung ke Supabase Realtime Broadcast Channel `call:<offer_id>` untuk
  /// mendengarkan sinyal panggilan masuk, answer, ICE candidate, reject, dan end.
  Future<void> joinSignalChannel(
    String offerId, {
    required void Function(CallSignalMessage signal) onSignal,
  }) async {
    if (!isAuthenticated) return;

    // Jika sudah terhubung ke channel yang sama, tidak perlu membuat ulang.
    if (_signalChannel != null && _activeChannelOfferId == offerId) {
      return;
    }

    await leaveSignalChannel();

    final channelName = channelNameForOffer(offerId);
    final channel = _client.channel(
      channelName,
      opts: const RealtimeChannelConfig(self: false),
    );

    void registerEvent(String eventName) {
      channel.onBroadcast(
        event: eventName,
        callback: (payload) {
          final senderId = payload['sender_id']?.toString() ?? '';
          if (senderId.isNotEmpty && senderId == currentUserId) {
            return;
          }
          onSignal(
            CallSignalMessage(
              event: eventName,
              senderId: senderId,
              payload: Map<String, dynamic>.from(payload),
            ),
          );
        },
      );
    }

    registerEvent(CallSignalEvent.callOffer);
    registerEvent(CallSignalEvent.callAnswer);
    registerEvent(CallSignalEvent.iceCandidate);
    registerEvent(CallSignalEvent.callReject);
    registerEvent(CallSignalEvent.callEnd);

    final subscribed = Completer<void>();
    channel.subscribe((status, [error]) {
      if (subscribed.isCompleted) return;
      if (status == RealtimeSubscribeStatus.subscribed) {
        subscribed.complete();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut) {
        subscribed.completeError(
          StateError(
            'Gagal terhubung ke saluran sinyal panggilan (${error ?? status.name}).',
          ),
        );
      }
    });

    _signalChannel = channel;
    _activeChannelOfferId = offerId;

    try {
      await subscribed.future.timeout(const Duration(seconds: 8));
    } catch (e) {
      debugPrint('SWARA CallRepository: subscribe channel warning ($e)');
    }
  }

  /// Keluar dan membersihkan Supabase Realtime Broadcast Channel yang aktif.
  Future<void> leaveSignalChannel() async {
    final channel = _signalChannel;
    _signalChannel = null;
    _activeChannelOfferId = null;
    if (channel != null && isAuthenticated) {
      try {
        await _client.removeChannel(channel);
      } catch (_) {
        // Abaikan error saat menutup channel.
      }
    }
  }

  Future<void> _broadcast(String event, Map<String, dynamic> payload) async {
    final channel = _signalChannel;
    final senderId = currentUserId;
    if (channel == null || senderId == null) return;

    await channel.sendBroadcastMessage(
      event: event,
      payload: {
        ...payload,
        'sender_id': senderId,
      },
    );
  }

  // ---------------------------------------------------------------------------
  // 3. WEBRTC AUDIO SESSION (OFFER, ANSWER, ICE, MUTE, SPEAKER)
  // ---------------------------------------------------------------------------

  /// Memulai panggilan suara keluar sebagai pemanggil (Caller):
  /// membuka mikrofon, membuat `RTCPeerConnection` + SDP Offer, lalu mengirim
  /// sinyal `call_offer` ke channel `call:<offer_id>`.
  Future<void> startCallerSession({
    required String offerId,
    required String callerName,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    await closePeerConnection();
    await _initPeerConnection(
      offerId: offerId,
      onConnectionState: onConnectionState,
    );

    final offer = await _peerConnection!.createOffer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': false,
    });
    await _peerConnection!.setLocalDescription(offer);

    await _broadcast(CallSignalEvent.callOffer, {
      'offer_id': offerId,
      'caller_name': callerName,
      'sdp': offer.sdp,
      'type': offer.type ?? 'offer',
    });
  }

  /// Menerima panggilan suara masuk sebagai penerima (Callee):
  /// memasang remote SDP Offer, membuat SDP Answer, lalu mengirim `call_answer`.
  Future<void> acceptIncomingOffer({
    required IncomingCallOffer incomingCall,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    await closePeerConnection();
    await _initPeerConnection(
      offerId: incomingCall.offerId,
      onConnectionState: onConnectionState,
    );

    await _peerConnection!.setRemoteDescription(
      RTCSessionDescription(incomingCall.sdp, incomingCall.sdpType),
    );
    _hasRemoteDescription = true;
    await _flushPendingIceCandidates();

    final answer = await _peerConnection!.createAnswer({
      'offerToReceiveAudio': true,
      'offerToReceiveVideo': false,
    });
    await _peerConnection!.setLocalDescription(answer);

    await _broadcast(CallSignalEvent.callAnswer, {
      'offer_id': incomingCall.offerId,
      'sdp': answer.sdp,
      'type': answer.type ?? 'answer',
    });
  }

  /// Memproses SDP Answer yang dikirim balik oleh penerima panggilan.
  Future<void> handleRemoteAnswer({
    required String sdp,
    required String sdpType,
  }) async {
    final pc = _peerConnection;
    if (pc == null) return;

    await pc.setRemoteDescription(RTCSessionDescription(sdp, sdpType));
    _hasRemoteDescription = true;
    await _flushPendingIceCandidates();
  }

  /// Menambahkan ICE Candidate dari lawan bicara (diantrekan otomatis jika
  /// `remoteDescription` belum terpasang).
  Future<void> handleRemoteIceCandidate(Map<String, dynamic> payload) async {
    final candidateStr = payload['candidate']?.toString();
    if (candidateStr == null || candidateStr.isEmpty) return;

    final candidate = RTCIceCandidate(
      candidateStr,
      payload['sdpMid']?.toString(),
      (payload['sdpMLineIndex'] as num?)?.toInt(),
    );

    if (_peerConnection != null && _hasRemoteDescription) {
      await _peerConnection!.addCandidate(candidate);
    } else {
      _pendingRemoteCandidates.add(candidate);
    }
  }

  /// Mengirim sinyal penolakan panggilan ke lawan bicara.
  Future<void> sendRejectSignal(String offerId) async {
    await _broadcast(CallSignalEvent.callReject, {'offer_id': offerId});
  }

  /// Mengirim sinyal tutup panggilan ke lawan bicara.
  Future<void> sendEndSignal(String offerId) async {
    await _broadcast(CallSignalEvent.callEnd, {'offer_id': offerId});
  }

  /// Mengaktifkan atau membisukan (mute) mikrofon pada stream audio lokal.
  Future<void> setMuted(bool muted) async {
    final stream = _localStream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks()) {
      track.enabled = !muted;
    }
  }

  /// Mengaktifkan atau mematikan speakerphone perangkat.
  Future<void> setSpeakerphone(bool enabled) async {
    try {
      await Helper.setSpeakerphoneOn(enabled);
    } catch (_) {
      // Abaikan jika platform tidak mendukung kontrol speakerphone.
    }
  }

  /// Menutup `RTCPeerConnection` dan menghentikan seluruh track audio lokal/remote.
  Future<void> closePeerConnection() async {
    _pendingRemoteCandidates.clear();
    _hasRemoteDescription = false;

    final local = _localStream;
    _localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        await track.stop();
      }
      await local.dispose();
    }

    final remote = _remoteStream;
    _remoteStream = null;
    if (remote != null) {
      for (final track in remote.getTracks()) {
        await track.stop();
      }
      await remote.dispose();
    }

    final pc = _peerConnection;
    _peerConnection = null;
    if (pc != null) {
      await pc.close();
      await pc.dispose();
    }
  }

  /// Membersihkan sesi WebRTC sekaligus channel signaling Supabase.
  Future<void> disposeAll() async {
    await closePeerConnection();
    await leaveSignalChannel();
  }

  // ---------------------------------------------------------------------------
  // HELPER INTERNAL WEBRTC
  // ---------------------------------------------------------------------------

  Future<void> _initPeerConnection({
    required String offerId,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    final pc = await createPeerConnection(rtcConfiguration);
    _peerConnection = pc;

    final localStream = await navigator.mediaDevices.getUserMedia(
      _audioConstraints,
    );
    _localStream = localStream;

    for (final track in localStream.getTracks()) {
      await pc.addTrack(track, localStream);
    }

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
      unawaited(
        _broadcast(CallSignalEvent.iceCandidate, {
          'offer_id': offerId,
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        }),
      );
    };

    pc.onTrack = (RTCTrackEvent event) {
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
      }
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      onConnectionState(state);
    };
  }

  Future<void> _flushPendingIceCandidates() async {
    final pc = _peerConnection;
    if (pc == null || _pendingRemoteCandidates.isEmpty) return;

    final queued = List<RTCIceCandidate>.from(_pendingRemoteCandidates);
    _pendingRemoteCandidates.clear();

    for (final candidate in queued) {
      try {
        await pc.addCandidate(candidate);
      } catch (_) {
        // Lanjutkan candidate berikutnya bila salah satu gagal.
      }
    }
  }
}
