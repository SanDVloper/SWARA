import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:swara/core/config/supabase_config.dart';
import 'package:swara/features/communication/models/call_signal_model.dart';

/// Exception terstruktur untuk membedakan tahap kegagalan WebRTC / signaling
/// agar pesan error UI & log konsol menampilkan penyebab asli secara jelas.
class CallStepException implements Exception {
  const CallStepException({
    required this.step,
    required this.userMessage,
    this.cause,
  });

  final String step;
  final String userMessage;
  final Object? cause;

  @override
  String toString() =>
      'CallStepException(step: $step, message: $userMessage, cause: $cause)';
}

/// Repository sinyal & audio WebRTC untuk fitur Real-Time Voice Call (T17).
///
/// Satu-satunya lapisan yang berinteraksi langsung dengan:
/// - `flutter_webrtc` (STUN Google publik + TURN opsional dari `.env`,
///   `RTCPeerConnection`, audio stream, & routing speakerphone)
/// - `permission_handler` (izin mikrofon perangkat)
/// - Supabase Realtime Broadcast Channel (`call:<offer_id>`) untuk bertukar
///   SDP Offer, SDP Answer, ICE Candidates, serta sinyal hangup/reject.
class CallRepository {
  CallRepository({SupabaseClient? client}) : _overrideClient = client;

  final SupabaseClient? _overrideClient;

  /// Daftar STUN publik bawaan Google (utama + cadangan).
  static const List<Map<String, dynamic>> defaultIceServers = [
    {'urls': 'stun:stun.l.google.com:19302'},
    {'urls': 'stun:stun1.l.google.com:19302'},
  ];

  /// Membangun konfigurasi `RTCPeerConnection` (STUN utama + cadangan, serta
  /// TURN server opsional dari `.env` untuk jaringan 4G / CGNAT ketat).
  ///
  /// Variabel opsional di `.env`:
  /// - `TURN_URL` (contoh: `turn:relay.example.com:3478` atau `turns:...`)
  /// - `TURN_USERNAME`
  /// - `TURN_CREDENTIAL`
  static Map<String, dynamic> buildRtcConfiguration({
    Map<String, String>? envOverride,
  }) {
    final iceServers = <Map<String, dynamic>>[
      ...defaultIceServers.map((e) => Map<String, dynamic>.from(e)),
    ];

    final envMap = envOverride ?? _readEnvSafely();
    final turnUrl = (envMap['TURN_URL'] ?? '').trim();
    final turnUsername = (envMap['TURN_USERNAME'] ?? '').trim();
    final turnCredential = (envMap['TURN_CREDENTIAL'] ?? '').trim();

    final hasValidTurn =
        turnUrl.isNotEmpty &&
        (turnUrl.startsWith('turn:') || turnUrl.startsWith('turns:')) &&
        !turnUrl.contains('your-turn-server');

    if (hasValidTurn) {
      iceServers.add({
        'urls': turnUrl,
        if (turnUsername.isNotEmpty) 'username': turnUsername,
        if (turnCredential.isNotEmpty) 'credential': turnCredential,
      });
    }

    return {
      'iceServers': iceServers,
      'sdpSemantics': 'unified-plan',
    };
  }

  static Map<String, String> _readEnvSafely() {
    try {
      if (dotenv.isInitialized) {
        return dotenv.env;
      }
    } catch (_) {
      // Abaikan bila dotenv belum diinisialisasi (mis. pada unit test).
    }
    return const {};
  }

  /// Constraint media audio-only paling kompatibel di seluruh perangkat Android/iOS.
  /// (Android WebRTC sudah mengaktifkan hardware AEC/NS/AGC secara bawaan untuk `audio: true`.)
  static const Map<String, dynamic> _audioConstraints = {
    'audio': true,
    'video': false,
  };

  RealtimeChannel? _signalChannel;
  String? _activeChannelOfferId;
  bool _isChannelSubscribed = false;

  RTCPeerConnection? _peerConnection;
  MediaStream? _localStream;
  MediaStream? _remoteStream;
  RTCVideoRenderer? _webRemoteAudioRenderer;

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

  /// Bernilai `true` apabila channel broadcast `call:<offer_id>` sudah `subscribed`.
  bool get isSignalChannelSubscribed => _isChannelSubscribed;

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
  ///
  /// Pada Web/Chrome (`kIsWeb`), browser meminta izin mikrofon langsung saat
  /// `getUserMedia()` dipanggil, sehingga tidak diblokir oleh `permission_handler`.
  Future<MicPermissionResult> ensureMicrophonePermission() async {
    if (kIsWeb) {
      return MicPermissionResult.granted;
    }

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

  /// Bergabung ke Supabase Realtime Broadcast Channel `call:<offer_id>` dan
  /// memastikan status `subscribed` sebelum sinyal offer/answer/ICE dikirim.
  Future<void> joinSignalChannel(
    String offerId, {
    required void Function(CallSignalMessage signal) onSignal,
    bool throwOnFailure = false,
  }) async {
    if (!isAuthenticated) return;

    // Hanya gunakan ulang channel jika offer sama DAN benar-benar masih subscribed.
    if (_signalChannel != null &&
        _activeChannelOfferId == offerId &&
        _isChannelSubscribed) {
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
          debugPrint(
            'SWARA WebRTC: terima broadcast "$eventName" dari $senderId',
          );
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
      debugPrint(
        'SWARA WebRTC: channel $channelName status=${status.name}'
        '${error != null ? ' error=$error' : ''}',
      );
      if (status == RealtimeSubscribeStatus.subscribed) {
        _isChannelSubscribed = true;
        if (!subscribed.isCompleted) subscribed.complete();
      } else if (status == RealtimeSubscribeStatus.channelError ||
          status == RealtimeSubscribeStatus.timedOut ||
          status == RealtimeSubscribeStatus.closed) {
        _isChannelSubscribed = false;
        if (!subscribed.isCompleted) {
          subscribed.completeError(
            CallStepException(
              step: 'channel_not_subscribed',
              userMessage:
                  'Saluran sinyal Supabase Realtime belum tersambung (${status.name}).',
              cause: error,
            ),
          );
        }
      }
    });

    _signalChannel = channel;
    _activeChannelOfferId = offerId;

    try {
      await subscribed.future.timeout(const Duration(seconds: 8));
    } catch (error, stackTrace) {
      _isChannelSubscribed = false;
      debugPrint(
        'SWARA WebRTC: gagal subscribe channel $channelName: $error\n$stackTrace',
      );
      if (throwOnFailure) {
        if (error is CallStepException) rethrow;
        throw CallStepException(
          step: 'channel_not_subscribed',
          userMessage:
              'Saluran sinyal Supabase Realtime belum siap (timeout subscribe). Periksa koneksi internet.',
          cause: error,
        );
      }
    }
  }

  /// Keluar dan membersihkan Supabase Realtime Broadcast Channel yang aktif.
  Future<void> leaveSignalChannel() async {
    final channel = _signalChannel;
    _signalChannel = null;
    _activeChannelOfferId = null;
    _isChannelSubscribed = false;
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
    if (channel == null || senderId == null || !_isChannelSubscribed) {
      throw const CallStepException(
        step: 'channel_not_subscribed',
        userMessage:
            'Saluran sinyal Supabase Realtime belum berstatus subscribed saat mengirim sinyal.',
      );
    }

    debugPrint('SWARA WebRTC: kirim broadcast "$event"');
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
    if (!_isChannelSubscribed) {
      throw const CallStepException(
        step: 'channel_not_subscribed',
        userMessage:
            'Saluran sinyal panggilan belum tersambung (not subscribed). Periksa jaringan internet.',
      );
    }

    await closePeerConnection(clearPendingCandidates: true);
    await _initPeerConnection(
      offerId: offerId,
      onConnectionState: onConnectionState,
    );

    final RTCSessionDescription offer;
    try {
      offer = await _peerConnection!.createOffer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await _peerConnection!.setLocalDescription(offer);
    } catch (error, stackTrace) {
      debugPrint(
        'SWARA WebRTC: gagal createOffer/setLocalDescription: $error\n$stackTrace',
      );
      throw CallStepException(
        step: 'create_offer',
        userMessage: 'Gagal membuat SDP Offer WebRTC (${_shortCause(error)}).',
        cause: error,
      );
    }

    final offerSdp = offer.sdp?.trim() ?? '';
    if (offerSdp.isEmpty) {
      throw const CallStepException(
        step: 'create_offer',
        userMessage: 'SDP Offer WebRTC kosong saat dibuat.',
      );
    }

    // Gunakan key 'sdp_type' (BUKAN 'type') karena Supabase realtime_client
    // menimpa payload['type'] = 'broadcast' di dalam sendBroadcastMessage().
    await _broadcast(CallSignalEvent.callOffer, {
      'offer_id': offerId,
      'caller_name': callerName,
      'sdp': offer.sdp!,
      'sdp_type': IncomingCallOffer.normalizeSdpType(
        offer.type,
        fallback: 'offer',
      ),
    });
  }

  /// Menerima panggilan suara masuk sebagai penerima (Callee):
  /// mempertahankan antrean ICE candidate yang sudah datang saat berdering,
  /// memasang remote SDP Offer, membuat SDP Answer, lalu mengirim `call_answer`.
  Future<void> acceptIncomingOffer({
    required IncomingCallOffer incomingCall,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    final remoteSdp = incomingCall.sdp;
    debugPrint(
      'SWARA WebRTC payload offer: offerId=${incomingCall.offerId}, '
      'callerId=${incomingCall.callerId}, sdpType=${incomingCall.sdpType}, '
      'sdpLen=${remoteSdp.length}',
    );

    if (incomingCall.offerId.trim().isEmpty || remoteSdp.trim().isEmpty) {
      throw const CallStepException(
        step: 'sdp_offer_empty',
        userMessage:
            'Data SDP Offer dari pemanggil kosong atau tidak valid. Minta lawan bicara menelepon ulang.',
      );
    }

    if (!_isChannelSubscribed) {
      throw const CallStepException(
        step: 'channel_not_subscribed',
        userMessage:
            'Saluran sinyal Supabase Realtime belum tersambung (not subscribed).',
      );
    }

    // Jangan hapus _pendingRemoteCandidates agar ICE candidate dari pemanggil
    // yang datang selama ponsel berdering tidak hilang sebelum Answer dikirim.
    await closePeerConnection(clearPendingCandidates: false);
    await _initPeerConnection(
      offerId: incomingCall.offerId,
      onConnectionState: onConnectionState,
    );

    try {
      // Pastikan urutan argumen RTCSessionDescription(sdp, type) selalu benar
      // dan type selalu 'offer' (bukan 'broadcast'/null).
      await _peerConnection!.setRemoteDescription(
        RTCSessionDescription(remoteSdp, 'offer'),
      );
      _hasRemoteDescription = true;
    } catch (error, stackTrace) {
      debugPrint(
        'SWARA WebRTC: gagal setRemoteDescription (acceptIncomingOffer): '
        '$error\n$stackTrace',
      );
      throw CallStepException(
        step: 'set_remote_description',
        userMessage:
            'Gagal memasang SDP Offer lawan bicara (${_shortCause(error)}).',
        cause: error,
      );
    }

    await _flushPendingIceCandidates();

    final RTCSessionDescription answer;
    try {
      answer = await _peerConnection!.createAnswer({
        'offerToReceiveAudio': true,
        'offerToReceiveVideo': false,
      });
      await _peerConnection!.setLocalDescription(answer);
    } catch (error, stackTrace) {
      debugPrint(
        'SWARA WebRTC: gagal createAnswer/setLocalDescription: '
        '$error\n$stackTrace',
      );
      throw CallStepException(
        step: 'create_answer',
        userMessage:
            'Gagal membuat jawaban audio WebRTC (${_shortCause(error)}).',
        cause: error,
      );
    }

    final answerSdp = answer.sdp?.trim() ?? '';
    if (answerSdp.isEmpty) {
      throw const CallStepException(
        step: 'create_answer',
        userMessage: 'SDP Answer WebRTC kosong saat dibuat.',
      );
    }

    // Gunakan key 'sdp_type' (BUKAN 'type') agar tidak ditimpa menjadi 'broadcast'.
    await _broadcast(CallSignalEvent.callAnswer, {
      'offer_id': incomingCall.offerId,
      'sdp': answer.sdp!,
      'sdp_type': IncomingCallOffer.normalizeSdpType(
        answer.type,
        fallback: 'answer',
      ),
    });
  }

  /// Memproses SDP Answer yang dikirim balik oleh penerima panggilan.
  Future<void> handleRemoteAnswer({
    required String sdp,
    String sdpType = 'answer',
  }) async {
    final pc = _peerConnection;
    if (pc == null) return;

    debugPrint(
      'SWARA WebRTC payload answer: sdpType=$sdpType, sdpLen=${sdp.length}',
    );

    if (sdp.trim().isEmpty) {
      throw const CallStepException(
        step: 'sdp_answer_empty',
        userMessage: 'SDP Answer dari lawan bicara kosong atau tidak valid.',
      );
    }

    try {
      // Pastikan urutan argumen RTCSessionDescription(sdp, type) selalu benar
      // dan type selalu 'answer' (bukan 'broadcast'/null).
      await pc.setRemoteDescription(RTCSessionDescription(sdp, 'answer'));
      _hasRemoteDescription = true;
    } catch (error, stackTrace) {
      debugPrint(
        'SWARA WebRTC: gagal setRemoteDescription (answer): $error\n$stackTrace',
      );
      throw CallStepException(
        step: 'set_remote_description',
        userMessage:
            'Gagal memasang SDP Answer lawan bicara (${_shortCause(error)}).',
        cause: error,
      );
    }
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
      debugPrint(
        'SWARA WebRTC: pasang remote ice_candidate (${candidate.sdpMid})',
      );
      try {
        await _peerConnection!.addCandidate(candidate);
      } catch (error) {
        debugPrint('SWARA WebRTC: gagal pasang remote candidate ($error)');
      }
    } else {
      _pendingRemoteCandidates.add(candidate);
      debugPrint(
        'SWARA WebRTC: antre remote ice_candidate '
        '(total antrean: ${_pendingRemoteCandidates.length})',
      );
    }
  }

  /// Mengirim sinyal penolakan panggilan ke lawan bicara.
  Future<void> sendRejectSignal(String offerId) async {
    if (!_isChannelSubscribed) return;
    await _broadcast(CallSignalEvent.callReject, {'offer_id': offerId});
  }

  /// Mengirim sinyal tutup panggilan ke lawan bicara.
  Future<void> sendEndSignal(String offerId) async {
    if (!_isChannelSubscribed) return;
    await _broadcast(CallSignalEvent.callEnd, {'offer_id': offerId});
  }

  /// Mengaktifkan atau membisukan (mute) mikrofon pada stream audio lokal.
  Future<void> setMuted(bool muted) async {
    final stream = _localStream;
    if (stream == null) return;
    for (final track in stream.getAudioTracks()) {
      track.enabled = !muted;
    }
    debugPrint('SWARA WebRTC: local audio muted=$muted');
  }

  /// Mengaktifkan atau mematikan speakerphone perangkat secara eksplisit.
  Future<void> setSpeakerphone(bool enabled) async {
    try {
      await Helper.setSpeakerphoneOn(enabled);
      debugPrint('SWARA WebRTC: speakerphone=$enabled');
    } catch (error) {
      debugPrint('SWARA WebRTC: gagal atur speakerphone ($error)');
    }
  }

  /// Memastikan semua audio track lokal & remote aktif serta speakerphone
  /// sesuai pilihan user ketika panggilan tersambung.
  Future<void> applyConnectedAudioRouting({
    required bool muted,
    required bool speakerOn,
  }) async {
    await setMuted(muted);
    _enableRemoteAudioTracks(_remoteStream);
    await setSpeakerphone(speakerOn);
  }

  /// Menutup `RTCPeerConnection` dan menghentikan seluruh track audio lokal/remote.
  Future<void> closePeerConnection({bool clearPendingCandidates = true}) async {
    if (clearPendingCandidates) {
      _pendingRemoteCandidates.clear();
    }
    _hasRemoteDescription = false;

    final local = _localStream;
    _localStream = null;
    if (local != null) {
      for (final track in local.getTracks()) {
        await track.stop();
      }
      await local.dispose();
    }

    final webRenderer = _webRemoteAudioRenderer;
    _webRemoteAudioRenderer = null;
    if (webRenderer != null) {
      try {
        webRenderer.srcObject = null;
        await webRenderer.dispose();
      } catch (_) {
        // Abaikan error pembersihan renderer saat menutup sesi.
      }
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
    await closePeerConnection(clearPendingCandidates: true);
    await leaveSignalChannel();
  }

  // ---------------------------------------------------------------------------
  // HELPER INTERNAL WEBRTC
  // ---------------------------------------------------------------------------

  Future<void> _initPeerConnection({
    required String offerId,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    final config = buildRtcConfiguration();
    final iceList = config['iceServers'] as List<dynamic>;
    debugPrint(
      'SWARA WebRTC: buat PeerConnection dengan ${iceList.length} ICE server(s)',
    );

    final RTCPeerConnection pc;
    try {
      pc = await createPeerConnection(config);
      _peerConnection = pc;
    } catch (error, stackTrace) {
      debugPrint(
        'SWARA WebRTC: gagal createPeerConnection: $error\n$stackTrace',
      );
      throw CallStepException(
        step: 'create_peer_connection',
        userMessage:
            'Gagal menginisialisasi koneksi WebRTC (${_shortCause(error)}).',
        cause: error,
      );
    }

    final MediaStream localStream;
    try {
      localStream = await navigator.mediaDevices.getUserMedia(
        _audioConstraints,
      );
      _localStream = localStream;
    } catch (error, stackTrace) {
      debugPrint('SWARA WebRTC: gagal getUserMedia: $error\n$stackTrace');
      throw CallStepException(
        step: 'get_user_media',
        userMessage:
            'Gagal membuka mikrofon perangkat (getUserMedia: ${_shortCause(error)}). '
            'Pastikan tidak ada aplikasi lain yang sedang memakai mikrofon.',
        cause: error,
      );
    }

    // Pastikan seluruh audio track lokal dalam kondisi aktif sebelum ditambahkan.
    for (final track in localStream.getAudioTracks()) {
      track.enabled = true;
      debugPrint(
        'SWARA WebRTC: local audio track siap (id=${track.id}, enabled=${track.enabled})',
      );
    }

    for (final track in localStream.getTracks()) {
      await pc.addTrack(track, localStream);
    }

    pc.onIceCandidate = (RTCIceCandidate candidate) {
      if (candidate.candidate == null || candidate.candidate!.isEmpty) return;
      if (!_isChannelSubscribed) return;
      debugPrint(
        'SWARA WebRTC: kirim local ice_candidate (${candidate.sdpMid})',
      );
      unawaited(
        _broadcast(CallSignalEvent.iceCandidate, {
          'offer_id': offerId,
          'candidate': candidate.candidate,
          'sdpMid': candidate.sdpMid,
          'sdpMLineIndex': candidate.sdpMLineIndex,
        }).catchError((Object error) {
          debugPrint('SWARA WebRTC: gagal broadcast ice_candidate ($error)');
        }),
      );
    };

    pc.onIceConnectionState = (RTCIceConnectionState state) {
      debugPrint('SWARA WebRTC: onIceConnectionState -> ${state.name}');
    };

    pc.onTrack = (RTCTrackEvent event) {
      debugPrint(
        'SWARA WebRTC: onTrack kind=${event.track.kind} id=${event.track.id} '
        'streams=${event.streams.length}',
      );
      if (event.track.kind == 'audio') {
        event.track.enabled = true;
      }
      if (event.streams.isNotEmpty) {
        _remoteStream = event.streams.first;
        _enableRemoteAudioTracks(_remoteStream);
        unawaited(_attachWebRemoteAudio(_remoteStream!));
      } else if (event.track.kind == 'audio') {
        unawaited(_attachTrackAsRemoteStream(event.track));
      }
    };

    // Fallback untuk beberapa perangkat Android yang memicu onAddStream.
    pc.onAddStream = (MediaStream stream) {
      debugPrint(
        'SWARA WebRTC: onAddStream id=${stream.id} '
        'audioTracks=${stream.getAudioTracks().length}',
      );
      _remoteStream = stream;
      _enableRemoteAudioTracks(stream);
      unawaited(_attachWebRemoteAudio(stream));
    };

    pc.onConnectionState = (RTCPeerConnectionState state) {
      debugPrint('SWARA WebRTC: onConnectionState -> ${state.name}');
      onConnectionState(state);
    };
  }

  void _enableRemoteAudioTracks(MediaStream? stream) {
    if (stream == null) return;
    for (final track in stream.getAudioTracks()) {
      track.enabled = true;
      debugPrint(
        'SWARA WebRTC: remote audio track aktif (id=${track.id}, enabled=${track.enabled})',
      );
    }
  }

  /// Fallback apabila `onTrack` datang membawa audio track tanpa daftar `streams`.
  Future<void> _attachTrackAsRemoteStream(MediaStreamTrack track) async {
    try {
      final stream = await createLocalMediaStream('remote-audio');
      await stream.addTrack(track);
      _remoteStream = stream;
      _enableRemoteAudioTracks(stream);
      await _attachWebRemoteAudio(stream);
    } catch (error) {
      debugPrint('SWARA WebRTC: gagal membungkus remote audio track ($error)');
    }
  }

  /// Khusus Web/Chrome (`kIsWeb`): memasang `remoteStream` ke `RTCVideoRenderer`
  /// agar `flutter_webrtc` membuat elemen `<audio autoplay>` di DOM dan memutar
  /// suara lawan bicara di browser.
  Future<void> _attachWebRemoteAudio(MediaStream stream) async {
    if (!kIsWeb) return;
    try {
      var renderer = _webRemoteAudioRenderer;
      if (renderer == null) {
        renderer = RTCVideoRenderer();
        await renderer.initialize();
        _webRemoteAudioRenderer = renderer;
      }
      renderer.srcObject = stream;
      debugPrint('SWARA WebRTC: remote audio terpasang ke HTMLAudioElement Web');
    } catch (error) {
      debugPrint('SWARA WebRTC: gagal memasang remote audio Web ($error)');
    }
  }

  Future<void> _flushPendingIceCandidates() async {
    final pc = _peerConnection;
    if (pc == null || _pendingRemoteCandidates.isEmpty) return;

    final queued = List<RTCIceCandidate>.from(_pendingRemoteCandidates);
    _pendingRemoteCandidates.clear();
    debugPrint(
      'SWARA WebRTC: memasang ${queued.length} antrean remote ice_candidate',
    );

    for (final candidate in queued) {
      try {
        await pc.addCandidate(candidate);
      } catch (error) {
        debugPrint('SWARA WebRTC: gagal pasang antrean candidate ($error)');
      }
    }
  }

  String _shortCause(Object error) {
    final raw = error.toString().replaceAll('\n', ' ').trim();
    if (raw.length <= 120) return raw;
    return '${raw.substring(0, 120)}...';
  }
}
