class NutritionData {
  final String foodName;
  final double calories;
  final double carbohydrates;
  final double protein;
  final double fat;
  final String? imageUrl;

  const NutritionData({
    required this.foodName,
    required this.calories,
    required this.carbohydrates,
    required this.protein,
    required this.fat,
    this.imageUrl,
  });

  factory NutritionData.fromJson(Map<String, dynamic> json) {
    return NutritionData(
      foodName: json['foodName'] ?? '',
      calories: (json['calories'] ?? 0).toDouble(),
      carbohydrates: (json['carbohydrates'] ?? 0).toDouble(),
      protein: (json['protein'] ?? 0).toDouble(),
      fat: (json['fat'] ?? 0).toDouble(),
      imageUrl: json['imageUrl'],
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'foodName': foodName,
      'calories': calories,
      'carbohydrates': carbohydrates,
      'protein': protein,
      'fat': fat,
      'imageUrl': imageUrl,
    };
  }
}