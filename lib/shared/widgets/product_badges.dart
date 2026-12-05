import 'package:flutter/material.dart';
import 'package:blukios_marketplace/config/app_theme.dart';
import 'package:blukios_marketplace/core/utils/currency_formatter.dart';

/// "Resmi" (verified store) then "Terlaris", as on the web's ProductCard.
/// Renders nothing when neither applies. Solid backgrounds: on a card these
/// sit on top of the product photo.
class ProductBadges extends StatelessWidget {
  final bool isVerified;
  final bool isBestSeller;

  const ProductBadges({
    super.key,
    required this.isVerified,
    required this.isBestSeller,
  });

  @override
  Widget build(BuildContext context) {
    if (!isVerified && !isBestSeller) return const SizedBox.shrink();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Wrap(
      spacing: 4,
      runSpacing: 4,
      children: [
        if (isVerified)
          _Chip(
            'Resmi',
            background: isDark ? AppTheme.darkAccent : AppTheme.primaryLight,
            foreground: isDark ? const Color(0xFF93C5FD) : AppTheme.primary,
          ),
        if (isBestSeller)
          _Chip(
            'Terlaris',
            background: isDark ? const Color(0xFF45280B) : const Color(0xFFFFFBEB),
            foreground: isDark ? const Color(0xFFFCD34D) : const Color(0xFFB45309),
          ),
      ],
    );
  }
}

/// `-N%` plus the struck-through "harga sebelum diskon", shown under (card) or
/// next to (detail) the selling price. [percent] is the API's
/// `discount_percent`; nothing here computes a discount.
class DiscountLine extends StatelessWidget {
  final int percent;
  final int? compareAtPrice;
  final double fontSize;

  const DiscountLine({
    super.key,
    required this.percent,
    required this.compareAtPrice,
    this.fontSize = 11,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? AppTheme.darkTextSecondary : AppTheme.textSecondary;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _Chip(
          '-$percent%',
          fontSize: fontSize,
          background: isDark ? const Color(0xFF4C1D1D) : const Color(0xFFFEF2F2),
          foreground: isDark ? const Color(0xFFF87171) : const Color(0xFFDC2626),
        ),
        if (compareAtPrice != null) ...[
          const SizedBox(width: 4),
          Flexible(
            child: Text(
              CurrencyFormatter.formatRupiah(compareAtPrice),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTheme.labelSm.copyWith(
                fontSize: fontSize,
                color: muted,
                decoration: TextDecoration.lineThrough,
                decorationColor: muted,
              ),
            ),
          ),
        ],
      ],
    );
  }
}

/// A box as high as [lines] lines of a card's product name at the system
/// text size, with [child] at its top. The height comes from laying out that
/// many lines of an invisible letter, not from font size x line height: the
/// text engine rounds each line, and an empty line differently again.
///
/// A card gives the name two lines, or one plus a [DiscountLine] in a
/// one-line box. Its text block is then equally high with and without a
/// discount, and as high as `productCardExtraHeight` expects.
class ProductCardLines extends StatelessWidget {
  final int lines;
  final Widget child;

  const ProductCardLines({super.key, required this.lines, required this.child});

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        ExcludeSemantics(
          child: Text(
            List.filled(lines, 'A').join('\n'),
            maxLines: lines,
            style: AppTheme.bodySm.copyWith(color: Colors.transparent),
          ),
        ),
        child,
      ],
    );
  }
}

class ProductCardName extends StatelessWidget {
  final String name;
  final int lines;

  const ProductCardName(this.name, {super.key, required this.lines});

  @override
  Widget build(BuildContext context) {
    return ProductCardLines(
      lines: lines,
      child: Text(
        name,
        maxLines: lines,
        overflow: TextOverflow.ellipsis,
        style: AppTheme.bodySm,
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String label;
  final Color background;
  final Color foreground;
  final double fontSize;

  const _Chip(
    this.label, {
    required this.background,
    required this.foreground,
    this.fontSize = 10,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: AppTheme.labelSm.copyWith(
          fontSize: fontSize,
          fontWeight: FontWeight.w600,
          color: foreground,
        ),
      ),
    );
  }
}
