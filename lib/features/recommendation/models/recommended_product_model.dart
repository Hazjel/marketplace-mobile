import 'package:blukios_marketplace/core/utils/json.dart';
import 'package:blukios_marketplace/features/home/models/product_model.dart'
    show discountPercentFromJson;

/// A single item returned by the recommendation service
/// (`/recommend/product/{id}/similar` and `/recommend/user/{id}`).
///
/// Deliberately not [ProductModel] — this payload is leaner (no
/// `description`, `weight`, `store`) and uses a flat `category` string
/// instead of a nested category object, so it doesn't fit that model.
class RecommendedProductModel {
  final String id;
  final String slug;
  final String name;
  final double price;
  final String? thumbnail;
  final String condition;
  final int stock;
  final int totalSold;
  final double rating;
  final String categoryId;
  final String category;

  /// Only present on collaborative-source items from `/user/{id}` — omit
  /// or treat as absent otherwise, never rely on its presence.
  final double? score;

  /// The same optional keys the API's product card carries (see
  /// [ProductModel]), read the way the web's shared ProductCard reads them.
  /// The recommendation service sends none of them today, so these stay
  /// empty until it does.
  final int? compareAtPrice;
  final int? discountPercent;
  final bool isBestSeller;
  final bool isVerified;

  RecommendedProductModel({
    required this.id,
    required this.slug,
    required this.name,
    required this.price,
    this.thumbnail,
    required this.condition,
    required this.stock,
    required this.totalSold,
    required this.rating,
    required this.categoryId,
    required this.category,
    this.score,
    this.compareAtPrice,
    this.discountPercent,
    this.isBestSeller = false,
    this.isVerified = false,
  });

  factory RecommendedProductModel.fromJson(Map<String, dynamic> json) {
    final rawScore = json['_score'];
    final compareAt = json['compare_at_price'];
    final store = json['store'];
    return RecommendedProductModel(
      id: json.asString('id'),
      slug: json.asString('slug'),
      name: json.asString('name'),
      price: json.asDouble('price'),
      thumbnail: json.asStringOrNull('thumbnail'),
      condition: json.asString('condition'),
      stock: json.asInt('stock'),
      totalSold: json.asInt('total_sold'),
      rating: json.asDouble('rating'),
      categoryId: json.asString('category_id'),
      category: json.asString('category'),
      score: rawScore is num ? rawScore.toDouble() : null,
      compareAtPrice: compareAt is int ? compareAt : null,
      discountPercent: discountPercentFromJson(json),
      isBestSeller: json['is_best_seller'] == true,
      isVerified: store is Map<String, dynamic> && store.asBool('is_verified'),
    );
  }
}
