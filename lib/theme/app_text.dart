import 'package:flutter/material.dart';

abstract final class AppText {
  static const fontFamily = 'Inter';

  // The display family stays local: opening Grove never needs a network.
  static const ledgerFamily = 'Red Hat Display';
  static const ledgerHeading = TextStyle(
    fontFamily: ledgerFamily,
    fontSize: 28,
    height: 1.15,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation.weight(800)],
    letterSpacing: -.56,
  );
  static const ledgerSection = TextStyle(
    fontFamily: ledgerFamily,
    fontSize: 20,
    height: 1.3,
    fontWeight: FontWeight.w700,
    fontVariations: [FontVariation.weight(700)],
    letterSpacing: -.2,
  );
  static const ledgerDisplay = TextStyle(
    fontFamily: ledgerFamily,
    fontSize: 64,
    height: 1.1,
    fontWeight: FontWeight.w800,
    fontVariations: [FontVariation.weight(800)],
    letterSpacing: -2,
    fontFeatures: _figures,
  );

  // Shared compact chart styles preserve the existing visual density.
  static const chartDaySize = 12.0;
  static const chartCompactValueSize = 10.0;
  static const chartCenterLabelSize = 11.0;
  static const chartCenterValueSize = 13.0;

  /// Days use readable rows when the compact chart would crowd body text.
  static bool useChartDayList(TextScaler scaler) =>
      scaler.scale(body.fontSize!) >= 26;

  static const _figures = [FontFeature.tabularFigures()];
  static const numeralXL = TextStyle(
    fontSize: 44,
    height: 48 / 44,
    fontWeight: FontWeight.w700,
    letterSpacing: -1.5,
    fontFeatures: _figures,
  );
  static const numeralL = TextStyle(
    fontSize: 32,
    height: 36 / 32,
    fontWeight: FontWeight.w700,
    letterSpacing: -1,
    fontFeatures: _figures,
  );
  static const numeralM = TextStyle(
    fontSize: 20,
    height: 1.2,
    fontWeight: FontWeight.w700,
    letterSpacing: -.3,
    fontFeatures: _figures,
  );
  static const title1 = TextStyle(
    fontSize: 28,
    height: 34 / 28,
    fontWeight: FontWeight.w700,
    letterSpacing: -.6,
  );
  static const title1Collapsed = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w600,
  );
  static const title2 = TextStyle(
    fontSize: 18,
    height: 24 / 18,
    fontWeight: FontWeight.w700,
    letterSpacing: -.2,
  );
  static const title3 = TextStyle(
    fontSize: 16,
    height: 22 / 16,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
  static const body = TextStyle(
    fontSize: 15,
    height: 22 / 15,
    letterSpacing: 0,
  );
  static const caption = TextStyle(
    fontSize: 13,
    height: 18 / 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );
  static const label = TextStyle(
    fontSize: 13,
    height: 16 / 13,
    fontWeight: FontWeight.w600,
    letterSpacing: .1,
  );
  static const eyebrow = TextStyle(
    fontSize: 11,
    height: 14 / 11,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.2,
  );
}
