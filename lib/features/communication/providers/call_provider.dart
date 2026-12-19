import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' show RTCPeerConnectionState;
import 'package:swara/features/communication/models/call_signal_model.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/models/message_model.dart';
import 'package:swara/features/communication/repositories/call_repository.dart';
import 'package:swara/features/communication/repositories/communication_repository.dart';

/// Callback opsional agar UI/CommunicationProvider dapat langsung menyinkronkan
/// pesan `call_log` baru ke daftar chat saat Mode Preview lokal aktif.
typedef PreviewCallLogCallback =
    Future<void> Function(String offerId, String content);

/// Provider state management untuk fitur Real-Time Voice Call (T17).
///
/// Mengelola siklus hidup panggilan (`CallStatus`), timer durasi `MM:SS`,
/// kontrol mikrofon (mute/unmute) & speakerphone, signaling panggilan masuk,
/// fallback izin mikrofon & Mode Preview, serta penyimpanan otomatis
/// `message_type: 'call_log'` ke `public.messages` saat panggilan berakhir.
class CallProvider extends ChangeNotifier {
  CallProvider({
    CallRepository? callRepository,
    CommunicationRepository? communicationRepository,
  }) : _callRepository = callRepository ?? CallRepository(),
       _communicationRepository =
           communicationRepository ?? CommunicationRepository();

  final CallRepository _callRepository;
  final CommunicationRepository _communicationRepository;

  // State utama panggilan
  CallStatus _status = CallStatus.idle;
  ChatThreadModel? _activeThread;
  ChatThreadModel? _listeningThread;
  IncomingCallOffer? _incomingOffer;

  bool _isMuted = false;
  bool _isSpeakerOn = false;
  bool _isPreviewCall = false;
  Duration _elapsedDuration = Duration.zero;

  String? _errorMessage;
  MicPermissionResult? _micPermissionResult;
  String? _lastCallLogText;

  // Timer & guard internal
  Timer? _durationTimer;
  Timer? _previewConnectTimer;
  Timer? _disconnectGraceTimer;
  bool _wasEverConnected = false;
  bool _hasLoggedCurrentCall = false;
  bool _isDisposed = false;

  PreviewCallLogCallback? _onPreviewCallLog;

  // ---------------------------------------------------------------------------
  // GETTERS
  // ---------------------------------------------------------------------------

  CallStatus get status => _status;
  ChatThreadModel? get activeThread => _activeThread;
  IncomingCallOffer? get incomingOffer => _incomingOffer;

  String? get offerId => _activeThread?.offerId ?? _incomingOffer?.offerId;
  String? get partnerId => _activeThread?.partnerId ?? _incomingOffer?.callerId;
  String get partnerName =>
      _activeThread?.partnerName ??
      _incomingOffer?.callerName ??
      'Pengguna SWARA';
  String get partnerCity => _activeThread?.partnerCity ?? 'Singaraja, Buleleng';
  String get itemTitle => _activeThread?.targetItemTitle ?? 'Negosiasi SWARA';

  bool get isAuthenticated => _callRepository.isAuthenticated;
  bool get isPreviewCall => _isPreviewCall;
  bool get isMuted => _isMuted;
  bool get isSpeakerOn => _isSpeakerOn;
  Duration get elapsedDuration => _elapsedDuration;

  /// Format durasi panggilan `MM:SS` (misal `"00:00"`, `"01:24"`).
  String get formattedDuration {
    final totalSeconds = _elapsedDuration.inSeconds;
    final minutes = (totalSeconds ~/ 60).toString().padLeft(2, '0');
    final seconds = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  String? get errorMessage => _errorMessage;
  MicPermissionResult? get micPermissionResult => _micPermissionResult;
  bool get isMicPermissionDenied =>
      _micPermissionResult == MicPermissionResult.denied ||
      _micPermissionResult == MicPermissionResult.permanentlyDenied;
  bool get isMicPermissionPermanentlyDenied =>
      _micPermissionResult == MicPermissionResult.permanentlyDenied;

  String? get lastCallLogText => _lastCallLogText;

  bool get hasIncomingCall =>
      _status == CallStatus.incomingRinging && _incomingOffer != null;

  bool get isCallActive =>
      _status == CallStatus.outgoingRinging ||
      _status == CallStatus.incomingRinging ||
      _status == CallStatus.connected;

  /// Mendaftarkan handler opsional agar `call_log` pada Mode Preview langsung
  /// tersinkronisasi dengan `CommunicationProvider`.
  void setPreviewCallLogHandler(PreviewCallLogCallback? handler) {
    _onPreviewCallLog = handler;
  }

  // ---------------------------------------------------------------------------
  // LISTENER PANGGILAN MASUK (DIPASANG SAAT DI CHAT ROOM)
  // ---------------------------------------------------------------------------

  /// Mendengarkan sinyal panggilan masuk pada channel `call:<offer_id>`.
  Future<void> listenIncomingCalls(ChatThreadModel thread) async {
    _listeningThread = thread;
    if (!_callRepository.isAuthenticated) return;

    try {
      await _callRepository.joinSignalChannel(
        thread.offerId,
        onSignal: _handleSignalMessage,
      );
    } catch (error) {
      debugPrint('SWARA CallProvider: gagal mendengar channel panggilan ($error)');
    }
  }

  /// Menghentikan listener sinyal panggilan masuk saat keluar dari `ChatRoomScreen`
  /// (hanya jika tidak ada sesi panggilan yang sedang aktif).
  Future<void> stopListeningIncomingCalls() async {
    _listeningThread = null;
    if (isCallActive) return;
    await _callRepository.leaveSignalChannel();
  }

  // ---------------------------------------------------------------------------
  // AKSI PANGGILAN KELUAR, TERIMA, TOLAK & TUTUP
  // ---------------------------------------------------------------------------

  /// Memulai panggilan suara keluar untuk `thread` tertentu.
  ///
  /// - Jika user sudah login di Supabase: mengecek izin mikrofon lalu memulai
  ///   sesi WebRTC + broadcast `call_offer` pada channel `call:<offer_id>`.
  /// - Jika user belum login (`currentUserId == null`): menjalankan fallback
  ///   **Mode Preview** agar alur dering -> tersambung -> timer -> `call_log`
  ///   tetap dapat diuji secara penuh.
  Future<void> startOutgoingCall(
    ChatThreadModel thread, {
    Duration previewConnectDelay = const Duration(milliseconds: 1500),
  }) async {
    _stopAllTimers();
    _activeThread = thread;
    _incomingOffer = null;
    _isMuted = false;
    _isSpeakerOn = false;
    _elapsedDuration = Duration.zero;
    _errorMessage = null;
    _micPermissionResult = null;
    _lastCallLogText = null;
    _wasEverConnected = false;
    _hasLoggedCurrentCall = false;

    // Fallback Mode Preview lokal saat sesi login Supabase belum tersedia.
    if (!_callRepository.isAuthenticated) {
      _isPreviewCall = true;
      _status = CallStatus.outgoingRinging;
      _safeNotify();

      _previewConnectTimer = Timer(previewConnectDelay, () {
        if (_isDisposed || _status != CallStatus.outgoingRinging) return;
        _markConnected();
      });
      return;
    }

    // Alur utama Real-Time Voice Call (WebRTC + Supabase Broadcast).
    _isPreviewCall = false;
    final hasPermission = await _checkAndHandleMicPermission();
    if (!hasPermission) return;

    _status = CallStatus.outgoingRinging;
    _safeNotify();

    try {
      await _callRepository.joinSignalChannel(
        thread.offerId,
        onSignal: _handleSignalMessage,
        throwOnFailure: true,
      );
      await _callRepository.startCallerSession(
        offerId: thread.offerId,
        callerName: _callRepository.currentUserDisplayName,
        onConnectionState: _handlePeerConnectionState,
      );
    } catch (error, stackTrace) {
      await _callRepository.closePeerConnection();
      _status = CallStatus.error;
      _errorMessage = _describeCallError(
        error,
        fallbackPrefix: 'Gagal memulai panggilan suara',
      );
      debugPrint(
        'SWARA CallProvider startOutgoingCall error: $error\n$stackTrace',
      );
      _safeNotify();
    }
  }

  /// Mensimulasikan panggilan masuk khusus saat Mode Preview aktif agar banner
  /// & aksi Terima / Tolak dapat diuji sebelum tersedia 2 akun/perangkat login.
  void simulateIncomingCallForPreview(ChatThreadModel thread) {
    if (_callRepository.isAuthenticated) return;

    _stopAllTimers();
    _activeThread = thread;
    _isPreviewCall = true;
    _isMuted = false;
    _isSpeakerOn = false;
    _elapsedDuration = Duration.zero;
    _errorMessage = null;
    _micPermissionResult = null;
    _lastCallLogText = null;
    _wasEverConnected = false;
    _hasLoggedCurrentCall = false;
    _incomingOffer = IncomingCallOffer(
      offerId: thread.offerId,
      callerId: thread.partnerId,
      callerName: thread.partnerName,
      sdp: 'preview-sdp-offer',
      sdpType: 'offer',
    );
    _status = CallStatus.incomingRinging;
    _safeNotify();
  }

  /// Menerima panggilan suara masuk (`incomingRinging` -> `connected`).
  ///
  /// Juga mendukung retry langsung apabila percobaan menerima sebelumnya gagal
  /// (`status == CallStatus.error` namun `_incomingOffer` masih tersimpan).
  Future<void> acceptCall() async {
    final canAccept =
        _status == CallStatus.incomingRinging ||
        (_status == CallStatus.error && _incomingOffer != null);
    if (!canAccept) return;

    _errorMessage = null;
    _micPermissionResult = null;

    if (_isPreviewCall || !_callRepository.isAuthenticated) {
      _markConnected();
      return;
    }

    final offer = _incomingOffer;
    if (offer == null || offer.offerId.trim().isEmpty || offer.sdp.trim().isEmpty) {
      _status = CallStatus.error;
      _errorMessage =
          'SDP Offer panggilan masuk kosong atau sudah kedaluwarsa. Minta lawan bicara menelepon ulang.';
      _safeNotify();
      return;
    }

    final hasPermission = await _checkAndHandleMicPermission();
    if (!hasPermission) return;

    try {
      // Pastikan channel broadcast call:<offer_id> berstatus subscribed
      // sebelum mengirim SDP Answer dan ICE candidates.
      await _callRepository.joinSignalChannel(
        offer.offerId,
        onSignal: _handleSignalMessage,
        throwOnFailure: true,
      );
      await _callRepository.acceptIncomingOffer(
        incomingCall: offer,
        onConnectionState: _handlePeerConnectionState,
      );
      _markConnected();
    } catch (error, stackTrace) {
      await _callRepository.closePeerConnection(clearPendingCandidates: false);
      _status = CallStatus.error;
      _errorMessage = _describeCallError(
        error,
        fallbackPrefix: 'Gagal menyambungkan panggilan masuk',
      );
      debugPrint('SWARA CallProvider acceptCall error: $error\n$stackTrace');
      _safeNotify();
    }
  }

  /// Menolak panggilan masuk, mengirim sinyal `call_reject`, dan mencatat
  /// riwayat panggilan ditolak (`call_log`).
  Future<void> rejectCall() async {
    final currentOfferId = offerId;
    _stopAllTimers();

    if (!_isPreviewCall &&
        _callRepository.isAuthenticated &&
        currentOfferId != null) {
      try {
        await _callRepository.sendRejectSignal(currentOfferId);
      } catch (_) {
        // Lanjutkan pembersihan lokal meski gagal mengirim broadcast reject.
      }
    }

    await _callRepository.closePeerConnection();
    await _saveCallLogIfNeeded('Panggilan suara ditolak');

    _incomingOffer = null;
    _status = CallStatus.ended;
    _safeNotify();
  }

  /// Mengakhiri panggilan aktif, membersihkan WebRTC & timer, mengirim sinyal
  /// `call_end` (jika diminta), dan menyimpan `message_type: 'call_log'`.
  Future<void> endCall({
    bool sendRemoteSignal = true,
    String? customLogMessage,
  }) async {
    final currentOfferId = offerId;
    final logText =
        customLogMessage ??
        (_wasEverConnected
            ? 'Panggilan suara selesai ($formattedDuration)'
            : 'Panggilan suara tidak terjawab');

    _stopAllTimers();

    if (sendRemoteSignal &&
        !_isPreviewCall &&
        _callRepository.isAuthenticated &&
        currentOfferId != null) {
      try {
        await _callRepository.sendEndSignal(currentOfferId);
      } catch (_) {
        // Lanjutkan pembersihan lokal meski gagal broadcast hangup.
      }
    }

    await _callRepository.closePeerConnection();
    // Pada sesi Supabase live, hanya pihak yang mengakhiri/menolak panggilan
    // (`sendRemoteSignal == true`) yang mencatat 1 baris `call_log` agar tidak duplikat.
    if (sendRemoteSignal || _isPreviewCall || !_callRepository.isAuthenticated) {
      await _saveCallLogIfNeeded(logText);
    }

    _incomingOffer = null;
    _status = CallStatus.ended;
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // KONTROL AUDIO & PENGATURAN IZIN
  // ---------------------------------------------------------------------------

  /// Mengaktifkan atau membisukan (mute) mikrofon.
  Future<void> toggleMute() async {
    _isMuted = !_isMuted;
    if (!_isPreviewCall) {
      await _callRepository.setMuted(_isMuted);
    }
    _safeNotify();
  }

  /// Mengaktifkan atau mematikan speakerphone perangkat.
  Future<void> toggleSpeaker() async {
    _isSpeakerOn = !_isSpeakerOn;
    if (!_isPreviewCall) {
      await _callRepository.setSpeakerphone(_isSpeakerOn);
    }
    _safeNotify();
  }

  /// Membuka pengaturan izin aplikasi di perangkat saat izin mikrofon ditolak permanen.
  Future<bool> openDeviceAppSettings() {
    return _callRepository.openDeviceAppSettings();
  }

  /// Mengembalikan status panggilan ke `idle` setelah layar panggilan ditutup.
  void resetToIdle() {
    if (isCallActive) return;
    _stopAllTimers();
    unawaited(_callRepository.closePeerConnection());
    _status = CallStatus.idle;
    _errorMessage = null;
    _micPermissionResult = null;
    _incomingOffer = null;
    _elapsedDuration = Duration.zero;
    _safeNotify();
  }

  // ---------------------------------------------------------------------------
  // PENANGANAN SINYAL REALTIME, WEBRTC STATE & LOG PANGGILAN
  // ---------------------------------------------------------------------------

  void _handleSignalMessage(CallSignalMessage signal) {
    if (_isDisposed) return;

    switch (signal.event) {
      case CallSignalEvent.callOffer:
        if (isCallActive) return;
        debugPrint(
          'SWARA WebRTC payload offer diterima: keys=${signal.payload.keys.toList()}',
        );
        final offer = IncomingCallOffer.fromPayload(signal.payload);
        if (offer.offerId.isEmpty || offer.sdp.isEmpty) return;

        _activeThread = _listeningThread ?? _activeThread;
        _incomingOffer = offer;
        _isPreviewCall = false;
        _isMuted = false;
        _isSpeakerOn = false;
        _elapsedDuration = Duration.zero;
        _errorMessage = null;
        _micPermissionResult = null;
        _lastCallLogText = null;
        _wasEverConnected = false;
        _hasLoggedCurrentCall = false;
        _status = CallStatus.incomingRinging;
        _safeNotify();
        break;

      case CallSignalEvent.callAnswer:
        final sdp = signal.payload['sdp']?.toString() ?? '';
        final type = IncomingCallOffer.normalizeSdpType(
          signal.payload['sdp_type'] ?? signal.payload['type'],
          fallback: 'answer',
        );
        debugPrint(
          'SWARA WebRTC payload answer diterima: keys=${signal.payload.keys.toList()}, '
          'sdpType=$type, sdpLen=${sdp.length}',
        );
        if (sdp.isEmpty) return;

        unawaited(
          _callRepository
              .handleRemoteAnswer(sdp: sdp, sdpType: type)
              .then((_) {
                if (!_isDisposed && _status == CallStatus.outgoingRinging) {
                  _markConnected();
                }
              })
              .catchError((Object error, StackTrace stackTrace) {
                if (_isDisposed) return;
                _status = CallStatus.error;
                _errorMessage = _describeCallError(
                  error,
                  fallbackPrefix: 'Gagal memproses jawaban audio WebRTC',
                );
                debugPrint(
                  'SWARA CallProvider answer error: $error\n$stackTrace',
                );
                _safeNotify();
              }),
        );
        break;

      case CallSignalEvent.iceCandidate:
        unawaited(_callRepository.handleRemoteIceCandidate(signal.payload));
        break;

      case CallSignalEvent.callReject:
        if (!isCallActive) return;
        unawaited(
          endCall(
            sendRemoteSignal: false,
            customLogMessage: 'Panggilan suara ditolak oleh lawan bicara',
          ),
        );
        break;

      case CallSignalEvent.callEnd:
        if (!isCallActive) return;
        unawaited(endCall(sendRemoteSignal: false));
        break;
    }
  }

  void _handlePeerConnectionState(RTCPeerConnectionState state) {
    if (_isDisposed) return;

    switch (state) {
      case RTCPeerConnectionState.RTCPeerConnectionStateConnected:
        _disconnectGraceTimer?.cancel();
        _disconnectGraceTimer = null;
        _markConnected();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateFailed:
        _stopAllTimers();
        unawaited(_callRepository.closePeerConnection());
        _status = CallStatus.error;
        _errorMessage =
            'Koneksi audio WebRTC terputus. Periksa jaringan internetmu lalu coba lagi.';
        _safeNotify();
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateDisconnected:
        // Beri jeda 6 detik sebelum memutus panggilan karena jaringan seluler
        // sering mengalami status Disconnected sementara lalu pulih sendiri.
        if (_status == CallStatus.connected && _disconnectGraceTimer == null) {
          _disconnectGraceTimer = Timer(const Duration(seconds: 6), () {
            _disconnectGraceTimer = null;
            if (!_isDisposed && _status == CallStatus.connected) {
              unawaited(endCall(sendRemoteSignal: false));
            }
          });
        }
        break;
      case RTCPeerConnectionState.RTCPeerConnectionStateClosed:
        if (_status == CallStatus.connected) {
          unawaited(endCall(sendRemoteSignal: false));
        }
        break;
      default:
        break;
    }
  }

  Future<bool> _checkAndHandleMicPermission() async {
    final result = await _callRepository.ensureMicrophonePermission();
    _micPermissionResult = result;

    if (result == MicPermissionResult.granted) {
      return true;
    }

    _status = CallStatus.error;
    _errorMessage = result == MicPermissionResult.permanentlyDenied
        ? 'Izin mikrofon ditolak permanen. Buka Pengaturan Aplikasi untuk mengaktifkan mikrofon agar bisa melakukan panggilan suara.'
        : 'Izin mikrofon diperlukan untuk melakukan panggilan suara. Silakan izinkan akses mikrofon lalu coba lagi.';
    _safeNotify();
    return false;
  }

  void _markConnected() {
    if (_isDisposed) return;
    _previewConnectTimer?.cancel();
    _previewConnectTimer = null;

    if (_status != CallStatus.connected) {
      _status = CallStatus.connected;
      _wasEverConnected = true;
      _startDurationTimer();
      _safeNotify();
    }

    // Pastikan routing audio (mikrofon, remote track, & speakerphone Android)
    // diterapkan secara eksplisit saat panggilan berstatus connected.
    if (!_isPreviewCall && _callRepository.isAuthenticated) {
      unawaited(
        _callRepository.applyConnectedAudioRouting(
          muted: _isMuted,
          speakerOn: _isSpeakerOn,
        ),
      );
    }
  }

  void _startDurationTimer() {
    _durationTimer?.cancel();
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_isDisposed || _status != CallStatus.connected) {
        _durationTimer?.cancel();
        return;
      }
      _elapsedDuration += const Duration(seconds: 1);
      _safeNotify();
    });
  }

  void _stopAllTimers() {
    _previewConnectTimer?.cancel();
    _previewConnectTimer = null;
    _durationTimer?.cancel();
    _durationTimer = null;
    _disconnectGraceTimer?.cancel();
    _disconnectGraceTimer = null;
  }

  Future<void> _saveCallLogIfNeeded(String logText) async {
    if (_hasLoggedCurrentCall) return;
    final currentOfferId = offerId;
    final currentPartnerId = partnerId;
    if (currentOfferId == null || currentPartnerId == null) return;

    _hasLoggedCurrentCall = true;
    _lastCallLogText = logText;

    try {
      if (!_callRepository.isAuthenticated || _isPreviewCall) {
        final handler = _onPreviewCallLog;
        if (handler != null) {
          await handler(currentOfferId, logText);
        } else {
          _communicationRepository.sendPreviewMessage(
            offerId: currentOfferId,
            receiverId: currentPartnerId,
            content: logText,
            messageType: MessageType.callLog,
          );
        }
        return;
      }

      await _communicationRepository.sendMessage(
        offerId: currentOfferId,
        receiverId: currentPartnerId,
        content: logText,
        messageType: MessageType.callLog,
      );
    } catch (error) {
      debugPrint('SWARA CallProvider gagal menyimpan call_log: $error');
    }
  }

  String _describeCallError(Object error, {required String fallbackPrefix}) {
    if (error is CallStepException) {
      return error.userMessage;
    }
    final detail = error.toString().replaceAll('\n', ' ').trim();
    if (detail.isEmpty) {
      return '$fallbackPrefix. Periksa koneksi internet perangkatmu.';
    }
    final clipped =
        detail.length <= 160 ? detail : '${detail.substring(0, 160)}...';
    return '$fallbackPrefix ($clipped).';
  }

  void _safeNotify() {
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _stopAllTimers();
    unawaited(_callRepository.disposeAll());
    super.dispose();
  }
}
