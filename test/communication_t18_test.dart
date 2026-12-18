import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:swara/app.dart';
import 'package:swara/features/communication/models/notification_model.dart';
import 'package:swara/features/communication/providers/notification_provider.dart';

import 'helpers/test_auth_helper.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('NotificationProvider T18', () {
    test(
      'Mode Preview memuat notifikasi, filter tipe, markAsRead, simulasi baru, dan markAllAsRead',
      () async {
        final provider = NotificationProvider();

        await provider.enablePreviewMode();
        expect(provider.isPreviewMode, isTrue);
        expect(provider.notifications.length, 6);
        expect(provider.unreadCount, 2);

        // Uji filter kategori Escrow
        provider.setTypeFilter(NotificationType.escrow);
        expect(provider.filteredNotifications.length, 1);
        expect(
          provider.filteredNotifications.first.type,
          NotificationType.escrow,
        );

        // Kembali ke semua & tandai 1 notifikasi sebagai terbaca
        provider.setTypeFilter(NotificationType.all);
        final firstUnread = provider.notifications.firstWhere(
          (n) => n.isUnread,
        );
        await provider.markAsRead(firstUnread.id);
        expect(provider.unreadCount, 1);

        // Simulasikan notifikasi baru -> unread bertambah (1 -> 2)
        final simulated = await provider.simulatePreviewNotification();
        expect(simulated, isNotNull);
        expect(provider.unreadCount, 2);
        expect(provider.notifications.first.id, simulated!.id);

        // Tandai semua terbaca -> unread menjadi 0
        await provider.markAllAsRead();
        expect(provider.unreadCount, 0);
        expect(provider.hasUnread, isFalse);

        provider.dispose();
      },
    );

    test(
      'markRelatedOfferAsRead menandai notifikasi chat terkait sebagai terbaca',
      () async {
        final provider = NotificationProvider();

        await provider.enablePreviewMode();
        expect(provider.unreadCount, 2);

        await provider.markRelatedOfferAsRead('preview-offer-1');
        expect(provider.unreadCount, 1);

        await provider.markRelatedOfferAsRead('preview-offer-2');
        expect(provider.unreadCount, 0);

        provider.dispose();
      },
    );
  });

  group('UI NotificationsScreen & Sinkronisasi Badge T18', () {
    testWidgets(
      'Ikon lonceng ChatListScreen -> NotificationsScreen -> filter -> Simulasi Baru -> Tandai Semua -> badge hilang',
      (tester) async {
        final authProvider = await createTestAuthenticatedAuthProvider();
        await tester.pumpWidget(SwaraApp(authProvider: authProvider));
        await tester.pumpAndSettle();

        // Buka tab Chat & aktifkan Mode Preview
        await tester.tap(find.text('Chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aktifkan Mode Preview Chat'));
        await tester.pumpAndSettle();

        // Badge angka merah 2 tampil di ikon lonceng
        expect(find.byKey(const ValueKey('bell-badge-2')), findsOneWidget);

        // Tap ikon lonceng -> masuk ke NotificationsScreen
        await tester.tap(find.byIcon(Icons.notifications_rounded));
        await tester.pumpAndSettle();

        expect(find.text('Notifikasi'), findsOneWidget);
        expect(find.text('Tandai Semua'), findsOneWidget);
        expect(find.text('Pesan Baru dari Ayu Pratiwi'), findsOneWidget);

        // Uji tombol Simulasi Baru pada Mode Preview
        await tester.tap(find.text('Simulasi Baru'));
        await tester.pumpAndSettle();
        expect(find.text('Status Escrow Diperbarui'), findsOneWidget);

        // Uji filter chip kategori Escrow
        await tester.tap(find.widgetWithText(ChoiceChip, 'Escrow'));
        await tester.pumpAndSettle();
        expect(find.text('Dana Jaminan Escrow Terkunci'), findsOneWidget);
        expect(find.text('Pesan Baru dari Ayu Pratiwi'), findsNothing);

        // Kembali ke filter Semua & tekan Tandai Semua
        await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Tandai Semua'));
        await tester.pumpAndSettle();

        expect(find.text('Tandai Semua'), findsNothing);

        // Kembali ke ChatListScreen -> badge angka merah lonceng kini hilang (0)
        await tester.tap(find.byIcon(Icons.arrow_back_rounded));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('bell-badge-empty')), findsOneWidget);
      },
    );

    testWidgets(
      'Klik notifikasi tipe chat di NotificationsScreen menandai terbaca dan membuka ChatRoomScreen',
      (tester) async {
        final authProvider = await createTestAuthenticatedAuthProvider();
        await tester.pumpWidget(SwaraApp(authProvider: authProvider));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Chat'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Aktifkan Mode Preview Chat'));
        await tester.pumpAndSettle();

        await tester.tap(find.byIcon(Icons.notifications_rounded));
        await tester.pumpAndSettle();

        // Tap notifikasi chat dari Ayu Pratiwi -> langsung membuka ChatRoomScreen
        await tester.tap(find.text('Pesan Baru dari Ayu Pratiwi'));
        await tester.pumpAndSettle();

        expect(find.text('Jaket Denim Vintage'), findsOneWidget);
        expect(find.byKey(const ValueKey('room-bell-badge-1')), findsOneWidget);
      },
    );
  });
}
