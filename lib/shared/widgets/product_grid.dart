import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:blukios_marketplace/config/app_theme.dart';

/// How much higher a product card's text block (two name lines, the price and
/// the "terjual" line) is at the system text size than at the default one.
///
/// A card gives its text block the height the lines need and its photo the
/// rest. Whatever gives a card its height adds this, so that larger text makes
/// the card higher instead of taking the photo, which carries the badges.
/// Measured by laying out lines of a letter, as `ProductCardLines` does: the
/// text engine rounds each line, and an empty line differently again.
/// Never negative: smaller text leaves the card as it is.
double productCardExtraHeight(BuildContext context) {
  double textBlock(TextScaler scaler) {
    double lines(TextStyle style, int count) {
      final painter = TextPainter(
        text: TextSpan(
          text: List.filled(count, 'A').join('\n'),
          style: style,
        ),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return lines(AppTheme.bodySm, 2) +
        lines(AppTheme.priceMd, 1) +
        lines(AppTheme.labelSm, 1);
  }

  return math.max(
    0,
    textBlock(MediaQuery.textScalerOf(context)) -
        textBlock(TextScaler.noScaling),
  );
}

/// The grid of product cards: cells 0.62 wide to high at the default text
/// size, higher by [productCardExtraHeight] at a larger one.
class ProductGridDelegate extends SliverGridDelegateWithFixedCrossAxisCount {
  final double extraHeight;

  ProductGridDelegate(
    BuildContext context, {
    required super.crossAxisCount,
    super.mainAxisSpacing = 10,
    super.crossAxisSpacing = 10,
  })  : extraHeight = productCardExtraHeight(context),
        super(childAspectRatio: 0.62);

  @override
  SliverGridLayout getLayout(SliverConstraints constraints) {
    final usable = math.max(
      0.0,
      constraints.crossAxisExtent - crossAxisSpacing * (crossAxisCount - 1),
    );
    final width = usable / crossAxisCount;
    final height = width / childAspectRatio + extraHeight;
    return SliverGridRegularTileLayout(
      crossAxisCount: crossAxisCount,
      mainAxisStride: height + mainAxisSpacing,
      crossAxisStride: width + crossAxisSpacing,
      childMainAxisExtent: height,
      childCrossAxisExtent: width,
      reverseCrossAxis: axisDirectionIsReversed(constraints.crossAxisDirection),
    );
  }

  @override
  bool shouldRelayout(ProductGridDelegate oldDelegate) =>
      super.shouldRelayout(oldDelegate) ||
      oldDelegate.extraHeight != extraHeight;
}
