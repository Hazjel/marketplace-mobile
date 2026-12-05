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

/// A card's product name: two lines when both fit, else one. The card's text
/// block has a fixed height, so a name given only part of a second line would
/// show that line cut in half.
class ProductCardName extends StatelessWidget {
  final String name;

  const ProductCardName(this.name, {super.key});

  @override
  Widget build(BuildContext context) {
    final style = AppTheme.bodySm;
    final lineHeight =
        MediaQuery.textScalerOf(context).scale(style.fontSize!) * style.height!;

    return LayoutBuilder(
      builder: (context, constraints) => Text(
        name,
        maxLines: constraints.maxHeight >= 2 * lineHeight ? 2 : 1,
        overflow: TextOverflow.ellipsis,
        style: style,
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
