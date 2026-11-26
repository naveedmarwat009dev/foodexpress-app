double _d(dynamic v) => (v as num?)?.toDouble() ?? 0.0;
int _i(dynamic v) => (v as num?)?.toInt() ?? 0;

class Food {
  final int id;
  final String name;
  final String description;
  final double price;
  final int categoryId;
  final String category;
  final String imageUrl;
  final double rating;
  final int reviewCount;
  final int prepTimeMins;
  final bool isVeg;
  final bool isSpicy;
  final bool isAvailable;
  bool isFavorite;

  Food({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.categoryId,
    required this.category,
    required this.imageUrl,
    required this.rating,
    required this.reviewCount,
    required this.prepTimeMins,
    required this.isVeg,
    required this.isSpicy,
    required this.isAvailable,
    required this.isFavorite,
  });

  factory Food.fromJson(Map<String, dynamic> j) => Food(
        id: _i(j['id']),
        name: j['name'] ?? '',
        description: j['description'] ?? '',
        price: _d(j['price']),
        categoryId: _i(j['category_id']),
        category: j['category'] ?? '',
        imageUrl: j['image_url'] ?? '',
        rating: _d(j['rating']),
        reviewCount: _i(j['review_count']),
        prepTimeMins: _i(j['prep_time_mins']),
        isVeg: j['is_veg'] == true,
        isSpicy: j['is_spicy'] == true,
        isAvailable: j['is_available'] != false,
        isFavorite: j['is_favorite'] == true,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'description': description,
        'price': price,
        'category_id': categoryId,
        'category': category,
        'image_url': imageUrl,
        'rating': rating,
        'review_count': reviewCount,
        'prep_time_mins': prepTimeMins,
        'is_veg': isVeg,
        'is_spicy': isSpicy,
        'is_available': isAvailable,
        'is_favorite': isFavorite,
      };

  /// Payload for admin create/update.
  Map<String, dynamic> toUpsertJson() => {
        'name': name,
        'description': description,
        'price': price,
        'category_id': categoryId,
        'image_url': imageUrl,
        'prep_time_mins': prepTimeMins,
        'is_veg': isVeg,
        'is_spicy': isSpicy,
        'is_available': isAvailable,
      };
}

class Category {
  final int id;
  final String name;
  final String icon;
  final int itemCount;

  Category({required this.id, required this.name, required this.icon, required this.itemCount});

  factory Category.fromJson(Map<String, dynamic> j) => Category(
        id: _i(j['id']),
        name: j['name'] ?? '',
        icon: j['icon'] ?? '🍽️',
        itemCount: _i(j['item_count']),
      );
}

class Review {
  final int id;
  final String userName;
  final int rating;
  final String comment;
  final String createdAt;
  final bool verified;

  Review({
    required this.id,
    required this.userName,
    required this.rating,
    required this.comment,
    required this.createdAt,
    required this.verified,
  });

  factory Review.fromJson(Map<String, dynamic> j) => Review(
        id: _i(j['id']),
        userName: j['user_name'] ?? 'Customer',
        rating: _i(j['rating']),
        comment: j['comment'] ?? '',
        createdAt: j['created_at'] ?? '',
        verified: j['verified'] == true,
      );
}
