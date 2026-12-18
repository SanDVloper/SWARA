import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/transaction/models/admin_models.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';
import 'package:swara/features/transaction/screens/admin_panel_screen.dart';

class _FakeAdminTransactionRepository extends TransactionRepository {
  _FakeAdminTransactionRepository({
    this.isAdmin = true,
    List<DisputeModel>? disputes,
    List<AdminKycSubmission>? kycSubmissions,
    List<AdminModerationItem>? moderationItems,
  })  : _disputes = List.of(disputes ?? const []),
        _kycSubmissions = List.of(kycSubmissions ?? const []),
        _moderationItems = List.of(moderationItems ?? const []);

  final bool isAdmin;
  final List<DisputeModel> _disputes;
  final List<AdminKycSubmission> _kycSubmissions;
  final List<AdminModerationItem> _moderationItems;

  @override
  String? get currentUserId => isAdmin ? 'admin-1' : 'user-1';

  @override
  Future<bool> isCurrentUserAdmin() async => isAdmin;

  @override
  Future<List<DisputeModel>> fetchAdminDisputes() async => List.of(_disputes);

  @override
  Future<List<AdminKycSubmission>> fetchAdminKycQueue() async =>
      List.of(_kycSubmissions);

  @override
  Future<List<AdminModerationItem>> fetchAdminModerationItems() async =>
      List.of(_moderationItems);

  @override
  Future<DisputeResolutionResult> resolveDispute({
    required String disputeId,
    required String resolution,
    String adminNote = '',
  }) async {
    final idx = _disputes.indexWhere((d) => d.id == disputeId);
    if (idx != -1) {
      _disputes[idx] = _disputes[idx].copyWith(
        status: resolution,
        adminNote: adminNote,
      );
    }
    return DisputeResolutionResult(
      disputeId: disputeId,
      resolution: resolution,
    );
  }

  @override
  Future<AdminKycSubmission> reviewKycSubmission({
    required AdminKycSubmission submission,
    required String nextStatus,
    String note = '',
  }) async {
    final updated = submission.copyWith(kycStatus: nextStatus);
    final idx = _kycSubmissions.indexWhere((k) => k.id == submission.id);
    if (idx != -1) _kycSubmissions[idx] = updated;
    return updated;
  }

  @override
  Future<AdminModerationItem> moderateItemStatus({
    required AdminModerationItem item,
    required String nextStatus,
    String reason = '',
  }) async {
    final updated = item.copyWith(status: nextStatus);
    final idx = _moderationItems.indexWhere((i) => i.id == item.id);
    if (idx != -1) _moderationItems[idx] = updated;
    return updated;
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  const sampleDispute = DisputeModel(
    id: 'disp-1',
    offerId: 'offer-1',
    reporterId: 'user-proposer',
    reporterName: 'Intan Lestari',
    reason: 'Keyboard tidak menyala saat dicek setelah paket tiba.',
    status: DisputeStatus.open,
    offer: OfferModel(
      id: 'offer-1',
      type: OfferType.tukarTambah,
      proposerId: 'user-proposer',
      targetOwnerId: 'user-owner',
      targetItemId: 'item-1',
      proposerDeposit: 250000,
      targetDeposit: 120000,
      proposerName: 'Intan Lestari',
      targetOwnerName: 'Guntur Putra',
      targetItem: OfferItemSummary(
        id: 'item-1',
        title: 'Keychron K2 Wireless',
        estimatedValue: 600000,
        status: 'reserved',
        logisticsType: LogisticsType.ekspedisi,
      ),
    ),
  );

  const sampleKyc = AdminKycSubmission(
    id: 'kyc-user-1',
    fullName: 'Putu Adi',
    cityLabel: 'Singaraja, Buleleng',
    isUnder17: true,
    kycStatus: KycStatus.pending,
    kycDocType: 'kartu_pelajar',
  );

  const sampleAvailableItem = AdminModerationItem(
    id: 'item-avail',
    ownerId: 'user-owner',
    ownerName: 'Guntur Putra',
    title: 'Nasi Goreng Beku',
    category: 'rumah_tangga',
    estimatedValue: 50000,
    logisticsType: LogisticsType.cod,
    surveyScore: 70,
    status: ModerationItemStatus.available,
  );

  const sampleReservedItem = AdminModerationItem(
    id: 'item-reserved',
    ownerId: 'user-owner',
    ownerName: 'Guntur Putra',
    title: 'Jaket Denim',
    category: 'fashion',
    estimatedValue: 280000,
    logisticsType: LogisticsType.ekspedisi,
    surveyScore: 92,
    status: ModerationItemStatus.reserved,
  );

  group('Admin Models (T15)', () {
    test('AdminKycSubmission & AdminModerationItem memetakan label dan lock status', () {
      expect(sampleKyc.docTypeLabel, 'Kartu Pelajar / KIA (< 17 th)');
      expect(sampleKyc.statusLabel, 'Menunggu Verifikasi');
      expect(sampleAvailableItem.canBeModerated, isTrue);
      expect(sampleReservedItem.canBeModerated, isFalse);

      final result = DisputeResolutionResult.fromJson({
        'dispute_id': 'disp-1',
        'resolution': DisputeStatus.resolvedRefund,
      });
      expect(result.isRefund, isTrue);
    });
  });

  group('TransactionProvider Admin Escrow (T15)', () {
    test('menolak akses dan mengosongkan antrean jika role bukan admin', () async {
      final provider = TransactionProvider(
        repository: _FakeAdminTransactionRepository(
          isAdmin: false,
          disputes: [sampleDispute],
        ),
      );

      await provider.loadAdminPanel();

      expect(provider.isAdminAuthorized, isFalse);
      expect(provider.adminDisputes, isEmpty);
      expect(provider.adminKycQueue, isEmpty);
      expect(provider.adminModerationItems, isEmpty);
    });

    test('admin dapat memutus sengketa, verifikasi KYC, dan moderasi listing', () async {
      final provider = TransactionProvider(
        repository: _FakeAdminTransactionRepository(
          isAdmin: true,
          disputes: [sampleDispute],
          kycSubmissions: [sampleKyc],
          moderationItems: [sampleAvailableItem, sampleReservedItem],
        ),
      );

      await provider.loadAdminPanel();
      expect(provider.isAdminAuthorized, isTrue);
      expect(provider.openDisputeCount, 1);
      expect(provider.pendingKycCount, 1);

      // Validasi catatan kosong ditolak
      final failedDispute = await provider.resolveAdminDispute(
        dispute: sampleDispute,
        resolution: DisputeStatus.resolvedRefund,
        adminNote: 'ok',
      );
      expect(failedDispute, isFalse);
      expect(provider.adminActionErrorMessage, isNotNull);

      // Putusan valid
      final resolved = await provider.resolveAdminDispute(
        dispute: sampleDispute,
        resolution: DisputeStatus.resolvedRefund,
        adminNote: 'Bukti menunjukkan barang bermasalah.',
      );
      expect(resolved, isTrue);
      expect(provider.openDisputeCount, 0);
      expect(provider.adminDisputes.first.isResolvedRefund, isTrue);
      expect(provider.actionMessage, isNull); // isolasi state T13
      expect(provider.detailActionMessage, isNull); // isolasi state T14

      // Review KYC
      final kycApproved = await provider.reviewAdminKyc(
        submission: sampleKyc,
        nextStatus: KycStatus.verified,
      );
      expect(kycApproved, isTrue);
      expect(provider.pendingKycCount, 0);
      expect(provider.adminKycQueue.first.isVerified, isTrue);

      // Moderasi item
      final moderated = await provider.moderateAdminItem(
        item: sampleAvailableItem,
        nextStatus: ModerationItemStatus.hidden,
        reason: 'Makanan tidak diperbolehkan di SWARA.',
      );
      expect(moderated, isTrue);
      expect(provider.hiddenItemsCount, 1);
    });
  });

  group('AdminPanelScreen Widget (T15)', () {
    testWidgets('menampilkan layar akses ditolak untuk pengguna non-admin', (tester) async {
      final provider = TransactionProvider(
        repository: _FakeAdminTransactionRepository(isAdmin: false),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminPanelScreen(provider: provider),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Akses Khusus Admin Escrow'), findsOneWidget);
      expect(find.text('Sengketa'), findsNothing);
    });

    testWidgets('menampilkan tab Sengketa, KYC, dan Moderasi untuk admin', (tester) async {
      final provider = TransactionProvider(
        repository: _FakeAdminTransactionRepository(
          isAdmin: true,
          disputes: [sampleDispute],
          kycSubmissions: [sampleKyc],
          moderationItems: [sampleAvailableItem],
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: AdminPanelScreen(provider: provider),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Panel Admin Escrow'), findsOneWidget);
      expect(find.text('Sengketa (1)'), findsOneWidget);
      expect(find.text('KYC (1)'), findsOneWidget);
      expect(find.text('Moderasi'), findsOneWidget);
      expect(find.text('Keychron K2 Wireless'), findsOneWidget);
      expect(find.text('Refund'), findsOneWidget);
      expect(find.text('Cairkan Escrow'), findsOneWidget);

      await tester.tap(find.text('KYC (1)'));
      await tester.pumpAndSettle();
      expect(find.text('Putu Adi'), findsOneWidget);

      await tester.tap(find.text('Moderasi'));
      await tester.pumpAndSettle();
      expect(find.text('Nasi Goreng Beku'), findsOneWidget);
    });
  });
}
