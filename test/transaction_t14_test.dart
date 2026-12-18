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
  });
}
