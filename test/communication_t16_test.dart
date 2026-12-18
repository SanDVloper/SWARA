import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:swara/app.dart';
import 'package:swara/features/communication/providers/communication_provider.dart';

import 'helpers/test_auth_helper.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('CommunicationProvider T16', () {
    test('validasi input pesan Bahasa Indonesia menolak kosong dan >500 karakter', () {
      final provider = CommunicationProvider();

      expect(provider.validateMessageInput(''), 'Pesan tidak boleh kosong.');
      expect(provider.validateMessageInput('   '), 'Pesan tidak boleh kosong.');
      expect(
        provider.validateMessageInput('a' * 501),
        'Pesan maksimal 500 karakter.',
      );
      expect(provider.validateMessageInput('Halo, barang masih ada?'), isNull);

      provider.dispose();
    });

    test('Mode Preview memuat daftar chat, filter lokal, buka room, dan kirim pesan', () async {
      final provider = CommunicationProvider();

      await provider.enablePreviewMode();
      expect(provider.isPreviewMode, isTrue);
      expect(provider.threads.length, 3);
      expect(provider.unreadNotificationCount, 2);

      // Uji pencarian lokal berdasarkan nama barang
      provider.setSearchQuery('Keychron');
      expect(provider.filteredThreads.length, 1);
      expect(provider.filteredThreads.first.targetItemTitle, 'Keychron K2 Wireless');

      provider.clearSearch();
      expect(provider.filteredThreads.length, 3);

      // Buka room pertama -> status belum dibaca otomatis berkurang (2 -> 1)
      final firstThread = provider.threads.first;
      await provider.openChatRoom(firstThread.offerId, thread: firstThread);
      expect(provider.unreadNotificationCount, 1);
      final initialCount = provider.messages.length;
      expect(initialCount, greaterThan(0));

      final sent = await provider.sendMessage('Siap kak, saya cek dulu ya!');
      expect(sent, isTrue);
      expect(provider.messages.length, initialCount + 1);
      expect(provider.messages.last.content, 'Siap kak, saya cek dulu ya!');

      // Buka room kedua yang belum dibaca -> badge berkurang menjadi 0
      final secondThread = provider.threads.firstWhere(
        (t) => t.offerId == 'preview-offer-2',
      );
      await provider.openChatRoom(secondThread.offerId, thread: secondThread);
      expect(provider.unreadNotificationCount, 0);
      expect(provider.hasUnreadNotifications, isFalse);

      await provider.closeChatRoom();
      expect(provider.activeOfferId, isNull);
      expect(provider.messages, isEmpty);

      provider.dispose();
    });
  });

  testWidgets('Alur UI Tab Chat -> Mode Preview -> Room Chat & validasi kirim pesan', (
    tester,
  ) async {
    final authProvider = await createTestAuthenticatedAuthProvider();
    await tester.pumpWidget(SwaraApp(authProvider: authProvider));
    await tester.pumpAndSettle();

    // Pindah ke tab Chat di MainShell
    await tester.tap(find.text('Chat'));
    await tester.pumpAndSettle();

    // Saat belum login, tampil prompt aktivasi Mode Preview
    expect(find.text('Sesi Login Belum Aktif'), findsOneWidget);
    await tester.tap(find.text('Aktifkan Mode Preview Chat'));
    await tester.pumpAndSettle();

    // Daftar percakapan simulasi tampil beserta badge angka merah (2 belum dibaca)
    expect(find.text('Ayu Pratiwi'), findsOneWidget);
    expect(find.text('Bagus Mahendra'), findsOneWidget);
    expect(find.byKey(const ValueKey('bell-badge-2')), findsOneWidget);

    // Masuk ke Room Chat pertama (Barter + Escrow) -> badge berkurang menjadi 1
    await tester.tap(find.text('Ayu Pratiwi'));
    await tester.pumpAndSettle();

    // Header kartu konteks penawaran & variasi bubble pesan tampil
    expect(find.text('Jaket Denim Vintage'), findsOneWidget);
    expect(find.text('Ekspedisi · Escrow'), findsOneWidget);
    expect(find.byIcon(Icons.call_rounded), findsOneWidget);
    expect(find.byKey(const ValueKey('room-bell-badge-1')), findsOneWidget);

    // Tekan kirim saat kosong -> muncul pesan validasi Bahasa Indonesia
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Pesan tidak boleh kosong.'), findsOneWidget);

    // Isi pesan valid dan kirim
    await tester.enterText(
      find.byType(TextFormField),
      'Baik kak, besok saya kirim resinya.',
    );
    await tester.tap(find.byIcon(Icons.send_rounded));
    await tester.pumpAndSettle();

    expect(find.text('Baik kak, besok saya kirim resinya.'), findsOneWidget);

    // Kembali ke Daftar Chat -> badge lonceng kini 1, lalu buka Bagus Mahendra -> hilang (0)
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bell-badge-1')), findsOneWidget);

    await tester.tap(find.text('Bagus Mahendra'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('room-bell-badge-empty')), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('bell-badge-empty')), findsOneWidget);
  });
}
