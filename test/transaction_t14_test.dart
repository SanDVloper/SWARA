import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/features/transaction/models/dispute_model.dart';
import 'package:swara/features/transaction/models/offer_model.dart';
import 'package:swara/features/transaction/providers/transaction_provider.dart';
import 'package:swara/features/transaction/repositories/transaction_repository.dart';
import 'package:swara/features/transaction/screens/escrow_screen.dart';

class _FakeTransactionRepository extends TransactionRepository {
  _FakeTransactionRepository({this.offers = const []});

  final List<OfferModel> offers;

  @override
  String? get currentUserId => 'user-proposer';

  @override
  Future<List<OfferModel>> fetchUserOffers() async => offers;

  @override
  Future<OfferModel?> fetchOfferById(String offerId) async {
    for (final offer in offers) {
      if (offer.id == offerId) return offer;
    }
    return null;
  }

  @override
  Future<OfferModel> updateLogisticsMethod({
    required OfferModel offer,
    required String logisticsType,
  }) async {
    return offer.copyWith(logisticsType: logisticsType);
  }
}

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('OfferModel Escrow & COD (T14)', () {
    test('menghitung jaminan Escrow untuk mode barter, tukar_tambah, beli, dan COD', () {
      const target = OfferItemSummary(
        id: 'item-target',
        title: 'Keychron K2',
        estimatedValue: 500000,
        status: 'reserved',
        logisticsType: LogisticsType.ekspedisi,
      );
      const offered = OfferItemSummary(
        id: 'item-offered',
        title: 'Jaket Denim',
        estimatedValue: 300000,
        status: 'reserved',
        logisticsType: LogisticsType.ekspedisi,
      );

      const barterOffer = OfferModel(
        id: 'o-barter',
        type: OfferType.barter,
        proposerId: 'u1',
        targetOwnerId: 'u2',
        targetItemId: 'item-target',
        offeredItemId: 'item-offered',
        status: OfferStatus.accepted,
        targetItem: target,
        offeredItem: offered,
      );
      expect(barterOffer.effectiveProposerDeposit, 60000); // 20% * 300rb
      expect(barterOffer.effectiveTargetDeposit, 100000); // 20% * 500rb

      const tradeInOffer = OfferModel(
        id: 'o-tt',
        type: OfferType.tukarTambah,
        proposerId: 'u1',
        targetOwnerId: 'u2',
        targetItemId: 'item-target',
        offeredItemId: 'item-offered',
        cashTopup: 200000,
        status: OfferStatus.accepted,
        targetItem: target,
        offeredItem: offered,
      );
      expect(tradeInOffer.effectiveProposerDeposit, 260000); // 60rb + 200rb
      expect(tradeInOffer.effectiveTargetDeposit, 100000);

      const buyOffer = OfferModel(
        id: 'o-beli',
        type: OfferType.beli,
        proposerId: 'u1',
        targetOwnerId: 'u2',
        targetItemId: 'item-target',
        cashTopup: 450000,
        status: OfferStatus.accepted,
        targetItem: target,
      );
      expect(buyOffer.effectiveProposerDeposit, 450000);
      expect(buyOffer.effectiveTargetDeposit, 0);
      expect(buyOffer.isTargetPaymentSatisfied, isTrue);

      final codOffer = barterOffer.copyWith(logisticsType: LogisticsType.cod);
      expect(codOffer.effectiveProposerDeposit, 0);
      expect(codOffer.effectiveTargetDeposit, 0);
    });

    test('barang > 5 kg atau bulky memaksa COD dan mengunci opsi Escrow', () {
      const heavyTarget = OfferItemSummary(
        id: 'item-heavy',
        title: 'Meja Belajar Kayu',
        estimatedValue: 400000,
        status: 'reserved',
        logisticsType: LogisticsType.cod,
        weightKg: 8.5,
      );
      const offer = OfferModel(
        id: 'o-heavy',
        type: OfferType.beli,
        proposerId: 'u1',
        targetOwnerId: 'u2',
        targetItemId: 'item-heavy',
        logisticsType: LogisticsType.cod,
        status: OfferStatus.accepted,
        targetItem: heavyTarget,
      );

      expect(offer.mustUseCod, isTrue);
      expect(offer.canChangeLogisticsMethod, isFalse);
    });
  });

  group('DisputeModel (T14)', () {
    test('memetakan status dan evidence photo dengan benar', () {
      final dispute = DisputeModel.fromJson({
        'id': 'd1',
        'offer_id': 'o1',
        'reporter_id': 'u1',
        'reason': 'Barang lecet tidak sesuai survey',
        'evidence_photo_url': 'https://example.com/foto.jpg',
        'status': DisputeStatus.open,
      });

      expect(dispute.isOpen, isTrue);
      expect(dispute.hasEvidencePhoto, isTrue);
      expect(dispute.statusLabel, 'Menunggu Putusan Admin Escrow');
    });
  });

  group('TransactionProvider state terpisah & EscrowScreen', () {
    test('memisahkan state detail T14 dari state daftar T13', () async {
      const acceptedOffer = OfferModel(
        id: 'offer-1',
        type: OfferType.barter,
        proposerId: 'user-proposer',
        targetOwnerId: 'user-owner',
        targetItemId: 'item-2',
        status: OfferStatus.accepted,
      );

      final repo = _FakeTransactionRepository(offers: [acceptedOffer]);
      final provider = TransactionProvider(repository: repo);

      await provider.loadOffers();
      await provider.loadOfferDetail('offer-1');

      final switched = await provider.changeLogisticsMethod(
        offer: provider.activeOffer!,
        logisticsType: LogisticsType.cod,
      );

      expect(switched, isTrue);
      expect(provider.activeOffer?.isCod, isTrue);
      expect(provider.detailActionMessage, isNotNull);
      expect(provider.actionMessage, isNull); // tidak bocor ke banner T13
    });

    testWidgets('EscrowScreen menampilkan empty state aman bila offerId kosong', (tester) async {
      final provider = TransactionProvider(
        repository: _FakeTransactionRepository(),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: EscrowScreen(offerId: null, provider: provider),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Escrow & COD'), findsOneWidget);
      expect(find.text('Belum ada transaksi dipilih'), findsOneWidget);
    });

    testWidgets('EscrowScreen menampilkan visual kode QRIS dan opsi OVO/Transfer', (tester) async {
      const target = OfferItemSummary(
        id: 'item-tas-1',
        title: 'Tas Ransel Canvas',
        estimatedValue: 300000,
        status: 'reserved',
        logisticsType: LogisticsType.ekspedisi,
      );
      const acceptedOffer = OfferModel(
        id: 'offer-qris-1',
        type: OfferType.beli,
        proposerId: 'user-proposer',
        targetOwnerId: 'user-owner',
        targetItemId: 'item-tas-1',
        cashTopup: 300000,
        logisticsType: LogisticsType.ekspedisi,
        status: OfferStatus.accepted,
        paymentMethod: PaymentChannel.qris,
        targetItem: target,
      );

      final provider = TransactionProvider(
        repository: _FakeTransactionRepository(offers: [acceptedOffer]),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: EscrowScreen(offerId: 'offer-qris-1', provider: provider),
        ),
      );
      await tester.pumpAndSettle();

      // Scroll ke panel pembayaran untuk memastikan QRIS visual tampil
      await tester.drag(find.byType(ListView), const Offset(0, -450));
      await tester.pumpAndSettle();

      expect(find.text('QRIS'), findsWidgets);
      expect(find.byKey(const ValueKey('swara-qris-visual')), findsOneWidget);
      expect(find.text('SWARA Escrow'), findsOneWidget);

      // Pindah ke kanal Transfer VA
      await tester.tap(find.text('Transfer'));
      await tester.pumpAndSettle();
      expect(find.text('Nomor Virtual Account'), findsOneWidget);
    });

    testWidgets('EscrowScreen membatasi tombol Tandai Dikirim pada mode Beli untuk pembeli', (tester) async {
      const target = OfferItemSummary(
        id: 'item-tas-2',
        title: 'Tas Selempang Kulit',
        estimatedValue: 250000,
        status: 'reserved',
        logisticsType: LogisticsType.ekspedisi,
      );
      const inEscrowBuyOffer = OfferModel(
        id: 'offer-buy-escrow',
        type: OfferType.beli,
        proposerId: 'user-proposer', // currentUserId pada _FakeTransactionRepository = pembeli
        targetOwnerId: 'user-owner',
        targetItemId: 'item-tas-2',
        cashTopup: 250000,
        logisticsType: LogisticsType.ekspedisi,
        status: OfferStatus.inEscrow,
        proposerPaid: true,
        targetItem: target,
      );

      final provider = TransactionProvider(
        repository: _FakeTransactionRepository(offers: [inEscrowBuyOffer]),
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: EscrowScreen(offerId: 'offer-buy-escrow', provider: provider),
        ),
      );
      await tester.pumpAndSettle();

      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();

      // Pembeli tidak boleh menekan Tandai Barang Dikirim pada transaksi Beli
      expect(find.text('Tandai Barang Dikirim'), findsNothing);
      expect(
        find.textContaining('Menunggu penjual mengirim barang'),
        findsOneWidget,
      );
    });
  });
}
