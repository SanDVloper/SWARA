import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart' show RTCPeerConnectionState;
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:swara/app.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/communication/models/call_signal_model.dart';
import 'package:swara/features/communication/models/chat_thread_model.dart';
import 'package:swara/features/communication/providers/call_provider.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';
import 'package:swara/features/communication/repositories/call_repository.dart';
import 'package:swara/features/communication/screens/voice_call_screen.dart';
import 'package:swara/features/communication/widgets/incoming_call_banner.dart';

import 'helpers/test_auth_helper.dart';

class _FakeDeniedMicCallRepository extends CallRepository {
  _FakeDeniedMicCallRepository(this.result);

  final MicPermissionResult result;

  @override
  bool get isAuthenticated => true;

  @override
  String? get currentUserId => 'user-test-1';

  @override
  Future<MicPermissionResult> ensureMicrophonePermission() async => result;
}

class _FakeFailingConnectionCallRepository extends CallRepository {
  _FakeFailingConnectionCallRepository(this.stepException);

  final CallStepException stepException;

  @override
  bool get isAuthenticated => true;

  @override
  String? get currentUserId => 'user-test-2';

  @override
  Future<MicPermissionResult> ensureMicrophonePermission() async =>
      MicPermissionResult.granted;

  @override
  Future<void> joinSignalChannel(
    String offerId, {
    required void Function(CallSignalMessage signal) onSignal,
    bool throwOnFailure = false,
  }) async {
    if (stepException.step == 'channel_not_subscribed' && throwOnFailure) {
      throw stepException;
    }
  }

  @override
  Future<void> startCallerSession({
    required String offerId,
    required String callerName,
    required void Function(RTCPeerConnectionState state) onConnectionState,
  }) async {
    throw stepException;
  }
}

ChatThreadModel _sampleThread() {
  return ChatThreadModel(
    offerId: 'offer-t17-1',
    offerType: 'barter',
    offerStatus: 'in_escrow',
    logisticsType: 'ekspedisi',
    cashTopup: 0,
    valueGapPercent: 5.0,
    targetItemId: 'item-1',
    targetItemTitle: 'Jaket Denim Vintage',
    targetItemValue: 280000,
    offeredItemId: 'item-2',
    offeredItemTitle: 'Sneakers Canvas Putih',
    offeredItemValue: 260000,
    partnerId: 'partner-ayu',
    partnerName: 'Ayu Pratiwi',
    partnerCity: 'Singaraja, Buleleng',
    partnerKycStatus: 'verified',
    lastMessage: 'Halo, siap kirim!',
    lastMessageType: 'text',
    lastMessageAt: DateTime(2026, 12, 16, 21, 0),
    isCurrentUserProposer: true,
  );
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('CallProvider T17', () {
    test(
      'alur panggilan keluar Mode Preview -> tersambung -> timer -> mute/speaker -> endCall menyimpan call_log',
      () async {
        final loggedMessages = <String>[];
        final provider = CallProvider();
        provider.setPreviewCallLogHandler((offerId, content) async {
          loggedMessages.add('$offerId:$content');
        });

        final thread = _sampleThread();
        await provider.startOutgoingCall(
          thread,
          previewConnectDelay: const Duration(milliseconds: 50),
        );

        expect(provider.status, CallStatus.outgoingRinging);
        expect(provider.isPreviewCall, isTrue);
        expect(provider.formattedDuration, '00:00');

        // Tunggu tersambung & timer berjalan minimal 1 detik
        await Future<void>.delayed(const Duration(milliseconds: 1200));
        expect(provider.status, CallStatus.connected);
        expect(provider.elapsedDuration.inSeconds, greaterThanOrEqualTo(1));

        // Uji kontrol mute & speakerphone
        expect(provider.isMuted, isFalse);
        await provider.toggleMute();
        expect(provider.isMuted, isTrue);

        expect(provider.isSpeakerOn, isFalse);
        await provider.toggleSpeaker();
        expect(provider.isSpeakerOn, isTrue);

        // Akhiri panggilan -> simpan call_log & status ended
        await provider.endCall();
        expect(provider.status, CallStatus.ended);
        expect(provider.lastCallLogText, contains('Panggilan suara selesai'));
        expect(loggedMessages.length, 1);
        expect(loggedMessages.first, startsWith('offer-t17-1:Panggilan suara selesai'));

        provider.dispose();
      },
    );

    test(
      'simulasi panggilan masuk Mode Preview mendukung Terima dan Tolak beserta call_log',
      () async {
        final loggedMessages = <String>[];
        final provider = CallProvider();
        provider.setPreviewCallLogHandler((_, content) async {
          loggedMessages.add(content);
        });

        final thread = _sampleThread();
        provider.simulateIncomingCallForPreview(thread);

        expect(provider.status, CallStatus.incomingRinging);
        expect(provider.hasIncomingCall, isTrue);

        await provider.rejectCall();
        expect(provider.status, CallStatus.ended);
        expect(provider.hasIncomingCall, isFalse);
        expect(loggedMessages, contains('Panggilan suara ditolak'));

        // Uji terima panggilan masuk
        provider.resetToIdle();
        provider.simulateIncomingCallForPreview(thread);
        await provider.acceptCall();
        expect(provider.status, CallStatus.connected);

        await provider.endCall();
        expect(provider.status, CallStatus.ended);

        provider.dispose();
      },
    );

    test(
      'fallback error Bahasa Indonesia muncul saat izin mikrofon ditolak permanen',
      () async {
        final provider = CallProvider(
          callRepository: _FakeDeniedMicCallRepository(
            MicPermissionResult.permanentlyDenied,
          ),
        );

        await provider.startOutgoingCall(_sampleThread());

        expect(provider.status, CallStatus.error);
        expect(provider.isMicPermissionDenied, isTrue);
        expect(provider.isMicPermissionPermanentlyDenied, isTrue);
        expect(provider.errorMessage, contains('Izin mikrofon ditolak permanen'));

        provider.dispose();
      },
    );

    test(
      'buildRtcConfiguration memuat STUN utama+cadangan serta TURN opsional dari env',
      () {
        final defaultConfig = CallRepository.buildRtcConfiguration(
          envOverride: const {},
        );
        final defaultServers =
            defaultConfig['iceServers'] as List<Map<String, dynamic>>;
        expect(defaultServers.length, 2);
        expect(defaultServers[0]['urls'], 'stun:stun.l.google.com:19302');
        expect(defaultServers[1]['urls'], 'stun:stun1.l.google.com:19302');
        expect(defaultConfig['sdpSemantics'], 'unified-plan');

        final withTurn = CallRepository.buildRtcConfiguration(
          envOverride: const {
            'TURN_URL': 'turn:relay.swara.local:3478',
            'TURN_USERNAME': 'swara_user',
            'TURN_CREDENTIAL': 'secret_pass',
          },
        );
        final turnServers =
            withTurn['iceServers'] as List<Map<String, dynamic>>;
        expect(turnServers.length, 3);
        expect(turnServers[2]['urls'], 'turn:relay.swara.local:3478');
        expect(turnServers[2]['username'], 'swara_user');
        expect(turnServers[2]['credential'], 'secret_pass');
      },
    );

    test(
      'error WebRTC / signaling saat mikrofon sudah diizinkan menampilkan penyebab asli tanpa flag izin mikrofon ditolak',
      () async {
        final provider = CallProvider(
          callRepository: _FakeFailingConnectionCallRepository(
            const CallStepException(
              step: 'channel_not_subscribed',
              userMessage:
                  'Saluran sinyal Supabase Realtime belum tersambung (timedOut).',
            ),
          ),
        );

        await provider.startOutgoingCall(_sampleThread());

        expect(provider.status, CallStatus.error);
        expect(provider.isMicPermissionDenied, isFalse);
        expect(
          provider.errorMessage,
          contains('Saluran sinyal Supabase Realtime belum tersambung'),
        );

        provider.dispose();
      },
    );

    test(
      'IncomingCallOffer menormalisasi sdp_type dan kebal terhadap penimpaan payload[type]=broadcast oleh Supabase',
      () {
        final fromSupabaseBroadcast = IncomingCallOffer.fromPayload({
          'offer_id': 'offer-123',
          'sender_id': 'user-a',
          'caller_name': 'Ayu Pratiwi',
          'sdp': 'v=0\r\no=- 123 2 IN IP4 127.0.0.1\r\n',
          'type': 'broadcast', // ditimpa oleh Supabase realtime_client
          'sdp_type': 'offer',
        });
        expect(fromSupabaseBroadcast.sdpType, 'offer');

        final legacyBroadcastOnly = IncomingCallOffer.fromPayload({
          'offer_id': 'offer-123',
          'sender_id': 'user-a',
          'caller_name': 'Ayu Pratiwi',
          'sdp': 'v=0\r\n',
          'type': 'broadcast',
        });
        expect(legacyBroadcastOnly.sdpType, 'offer');
        expect(legacyBroadcastOnly.toJson().containsKey('type'), isFalse);
        expect(legacyBroadcastOnly.toJson()['sdp_type'], 'offer');

        expect(
          IncomingCallOffer.normalizeSdpType('broadcast', fallback: 'answer'),
          'answer',
        );
        expect(
          IncomingCallOffer.normalizeSdpType(null, fallback: 'offer'),
          'offer',
        );
      },
    );
  });

  group('UI VoiceCallScreen & IncomingCallBanner T17', () {
    testWidgets(
      'Alur ChatRoomScreen -> ikon telepon -> VoiceCallScreen (Mode Preview) -> Mute/Speaker -> Akhiri -> call_log masuk ke chat',
      (tester) async {
        final authProvider = await createTestAuthenticatedAuthProvider();
        await tester.pumpWidget(SwaraApp(authProvider: authProvider));
        await tester.pumpAndSettle();

        // Masuk ke tab Chat -> Mode Preview -> Room Chat Ayu Pratiwi
        await tester.tap(find.text('Chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aktifkan Mode Preview Chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Ayu Pratiwi'));
        await tester.pumpAndSettle();

        // Tekan tombol ikon telepon di AppBar ChatRoomScreen
        await tester.tap(find.byIcon(Icons.call_rounded));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        // VoiceCallScreen terbuka dalam Mode Preview
        expect(find.text('Panggilan Suara'), findsOneWidget);
        expect(find.text('Ayu Pratiwi'), findsOneWidget);
        expect(find.text('Mode Preview'), findsOneWidget);
        expect(find.text('Memanggil lawan bicara...'), findsOneWidget);

        // Tunggu 1.2 detik lagi (>1.5s total) hingga tersambung + 1 detik timer jalan
        await tester.pump(const Duration(milliseconds: 1200));
        await tester.pump(const Duration(seconds: 1));
        expect(find.text('Tersambung'), findsOneWidget);
        expect(find.text('00:01'), findsOneWidget);

        // Uji tombol Mute & Speaker
        await tester.tap(find.text('Mute'));
        await tester.pump();
        expect(find.text('Unmute'), findsOneWidget);

        await tester.tap(find.text('Speaker'));
        await tester.pump();
        expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);

        // Akhiri panggilan -> tampil ringkasan call_log & tombol kembali
        await tester.tap(find.text('Akhiri'));
        await tester.pumpAndSettle();
        expect(find.text('Panggilan Berakhir'), findsOneWidget);
        expect(find.text('Panggilan suara selesai (00:01)'), findsOneWidget);

        // Kembali ke ruang chat -> pastikan log panggilan baru tercatat di chat
        await tester.tap(find.text('Kembali ke Ruang Chat'));
        await tester.pumpAndSettle();
        expect(find.textContaining('Panggilan suara selesai (00:01)'), findsOneWidget);
      },
    );

    testWidgets(
      'IncomingCallBanner menampilkan identitas pemanggil dan memicu aksi Terima & Tolak',
      (tester) async {
        var accepted = false;
        var rejected = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            home: Scaffold(
              body: Padding(
                padding: const EdgeInsets.all(16),
                child: IncomingCallBanner(
                  callerName: 'Bagus Mahendra',
                  itemTitle: 'Keychron K2 Wireless',
                  onAccept: () => accepted = true,
                  onReject: () => rejected = true,
                ),
              ),
            ),
          ),
        );

        expect(find.text('Bagus Mahendra'), findsOneWidget);
        expect(
          find.text('Panggilan suara masuk · Keychron K2 Wireless'),
          findsOneWidget,
        );

        await tester.tap(find.text('Terima'));
        await tester.tap(find.text('Tolak'));
        expect(accepted, isTrue);
        expect(rejected, isTrue);
      },
    );

    testWidgets(
      'VoiceCallScreen memisahkan judul error Koneksi Panggilan Gagal vs Izin Mikrofon Diperlukan',
      (tester) async {
        final failingProvider = CallProvider(
          callRepository: _FakeFailingConnectionCallRepository(
            const CallStepException(
              step: 'channel_not_subscribed',
              userMessage:
                  'Saluran sinyal Supabase Realtime belum tersambung (timedOut).',
            ),
          ),
        );

        final thread = _sampleThread();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<CommunicationProvider>(
                create: (_) => CommunicationProvider(),
              ),
              ChangeNotifierProvider<CallProvider>.value(
                value: failingProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: VoiceCallScreen(
                args: VoiceCallArgs(thread: thread, autoStartOutgoing: true),
              ),
            ),
          ),
        );

        await tester.pumpAndSettle();

        expect(find.text('Koneksi Panggilan Gagal'), findsOneWidget);
        expect(find.text('Izin Mikrofon Diperlukan'), findsNothing);
        expect(
          find.textContaining('Saluran sinyal Supabase Realtime belum tersambung'),
          findsOneWidget,
        );
      },
    );
  });
}
