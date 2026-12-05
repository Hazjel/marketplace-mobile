import 'package:blukios_marketplace/features/seller/product/models/seller_product_model.dart';

/// A newly-picked-but-not-yet-uploaded product image, held as a local file
/// path until the form is submitted.
class SellerProductNewImage {
  final String localPath;
  final bool isThumbnail;

  const SellerProductNewImage({
    required this.localPath,
    required this.isThumbnail,
  });

  SellerProductNewImage copyWith({bool? isThumbnail}) {
    return SellerProductNewImage(
      localPath: localPath,
      isThumbnail: isThumbnail ?? this.isThumbnail,
    );
  }
}

/// A whole number written in decimal digits, or null. The one parse behind the
/// price fields' checks and what is saved: a plain `int.tryParse` also reads
/// "0x186a0" (hexadecimal), which `double.tryParse` does not.
int? parseWholeNumber(String text) => int.tryParse(text.trim(), radix: 10);

const _compareAtMustBeHigher =
    'Harga sebelum diskon harus lebih tinggi dari harga jual. Naikkan atau kosongkan harga sebelum diskon.';
const _compareAtMaxDiscount =
    'Diskon maksimal 90%. Periksa lagi harga sebelum diskon.';

/// The API's `Product::MAX_PRICE`.
const maxPrice = 1000000000000;
const _compareAtAboveMax =
    'Harga sebelum diskon tidak boleh lebih besar dari Rp1.000.000.000.000.';

/// The API's `CompareAtPrice` rule with its messages (web:
/// `compareAtPriceError`) and its price cap, on the raw field texts: optional,
/// a whole number up to [maxPrice], above the selling price, at most 90% off.
/// Returns null when [compareAt] is acceptable. A [price] that is not a whole
/// number is its own field's error, so nothing is compared against it.
String? compareAtPriceError(String price, String compareAt) {
  final text = compareAt.trim();
  if (text.isEmpty) return null;

  final value = parseWholeNumber(text);
  if (value == null || value < 1) return _compareAtMustBeHigher;
  if (value > maxPrice) return _compareAtAboveMax;

  final sellingPrice = parseWholeNumber(price);
  if (sellingPrice == null) return null;
  if (value <= sellingPrice) return _compareAtMustBeHigher;
  if ((value - sellingPrice) * 100 > value * 90) return _compareAtMaxDiscount;
  return null;
}

/// Everything [SellerProductRepository.createProduct] /
/// `updateProduct` need, assembled by the form screen from its controllers.
class SellerProductPayload {
  final String storeId;
  final String categoryId;
  final String name;
  final String description;
  final String condition; // 'new' | 'second'
  final double price;

  /// "Harga sebelum diskon" of a product without variants (a variant product
  /// takes it from its variants); null for none.
  final int? compareAtPrice;

  /// Whether the seller changed [compareAtPrice] in the form. Only then is
  /// the key sent (null clears the stored value). Otherwise it is left out
  /// and the API keeps what it has, so saving the form never wipes a harga
  /// coret the seller did not touch.
  final bool compareAtPriceChanged;
  final double weight;
  final int stock;

  /// New images to upload. On create this is the full image set (at least
  /// one, exactly one marked thumbnail). On update, the API only accepts
  /// *new* images here — it has no way to replace or re-flag existing ones,
  /// so this may be empty when the seller didn't add any.
  final List<SellerProductNewImage> newImages;

  /// Whether the seller is selling this product as a set of variants
  /// rather than a single price/stock. When true, [variants] must be
  /// non-empty — the API (`ProductRepository::create`/`update`) recomputes
  /// [price] as the minimum variant price and [stock] as the sum of variant
  /// stocks, so the top-level price/stock the seller entered end up
  /// informational only in that case (still required by validation, so we
  /// always send them).
  final bool hasVariants;

  /// Each entry with a non-null [SellerProductVariantModel.id] updates that
  /// existing variant; entries with a null id are created as new variants
  /// (update-only — on create every variant is necessarily new).
  final List<SellerProductVariantModel> variants;

  const SellerProductPayload({
    required this.storeId,
    required this.categoryId,
    required this.name,
    required this.description,
    required this.condition,
    required this.price,
    this.compareAtPrice,
    this.compareAtPriceChanged = false,
    required this.weight,
    required this.stock,
    this.newImages = const [],
    this.hasVariants = false,
    this.variants = const [],
  });
}
