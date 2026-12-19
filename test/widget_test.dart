import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:swara/core/theme/app_theme.dart';
import 'package:swara/core/utils/business_rules.dart';
import 'package:swara/core/utils/currency_formatter.dart';
import 'package:swara/core/widgets/main_shell.dart';

void main() {
  setUpAll(() {
    GoogleFonts.config.allowRuntimeFetching = false;
  });

  group('BusinessRules SWARA V1', () {
    test('deteksi usia di bawah 17 tahun dan batas transaksi Rp 500.000', () {
      final today = DateTime(2026, 12, 14);
      final under17Birth = DateTime(2010, 5, 10);
      final adultBirth = DateTime(2005, 5, 10);

      expect(BusinessRules.isUnder17(under17Birth, now: today), isTrue);
      expect(BusinessRules.isUnder17(adultBirth, now: today), isFalse);

      expect(
        BusinessRules.isAllowedForAge(
          isUnder17User: true,
          transactionValue: 500000,
        ),
        isTrue,
      );
      expect(
        BusinessRules.isAllowedForAge(
          isUnder17User: true,
          transactionValue: 500001,
        ),
        isFalse,
      );
      expect(
        BusinessRules.isAllowedForAge(
          isUnder17User: false,
          transactionValue: 2000000,
        ),
        isTrue,
      );
    });

    test('klasifikasi otomatis logistik Ekspedisi vs COD', () {
      expect(
        BusinessRules.determineLogisticsType(weightKg: 2.0, isBulky: false),
        'ekspedisi',
      );
      expect(
        BusinessRules.determineLogisticsType(weightKg: 6.5, isBulky: false),
        'cod',
      );
      expect(
        BusinessRules.determineLogisticsType(weightKg: 1.5, isBulky: true),
        'cod',
      );
    });

    test('peringatan ketimpangan nilai barter di atas 20%', () {
      expect(
        BusinessRules.hasSignificantValueGap(
          offeredValue: 250000,
          targetValue: 300000,
        ),
        isFalse,
      );
      expect(
        BusinessRules.hasSignificantValueGap(
          offeredValue: 200000,
          targetValue: 300000,
        ),
        isTrue,
      );
    });

    test('format mata uang Rupiah', () {
      expect(CurrencyFormatter.formatRupiah(280000), 'Rp 280.000');
      expect(CurrencyFormatter.formatEstimated(280000), 'Est. Rp 280.000');
    });
  });

  testWidgets('MainShell menampilkan 5 tab navigasi utama termasuk Transaksi', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const MainShell(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('SWARA'), findsOneWidget);
    expect(find.text('Beranda'), findsOneWidget);
    expect(find.text('Upload'), findsOneWidget);
    expect(find.text('Transaksi'), findsOneWidget);
    expect(find.text('Chat'), findsOneWidget);
    expect(find.text('Profil'), findsOneWidget);

    // Pindah ke tab Transaksi untuk cek akses langsung persetujuan transaksi
    await tester.tap(find.text('Transaksi'));
    await tester.pumpAndSettle();
    expect(find.text('Penawaran & Transaksi'), findsWidgets);

    // Pindah ke tab Upload untuk cek transisi AnimatedSwitcher
    await tester.tap(find.text('Upload'));
    await tester.pumpAndSettle();
    expect(find.text('Upload & Validation Survey'), findsWidgets);
  });
}
