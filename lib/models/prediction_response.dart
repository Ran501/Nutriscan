import 'nutrition_data.dart';

class PredictionResponse {
  final String predictedFood;
  final double confidence;
  final NutritionData nutritionData;
  final bool success;
  final String? error;

  const PredictionResponse({
    required this.predictedFood,
    required this.confidence,
    required this.nutritionData,
    required this.success,
    this.error,
  });

  factory PredictionResponse.fromJson(Map<String, dynamic> json) {
    return PredictionResponse(
      predictedFood: json['predictedFood'] ?? '',
      confidence: (json['confidence'] ?? 0).toDouble(),
      nutritionData: NutritionData.fromJson(json['nutritionData'] ?? {}),
      success: json['success'] ?? false,
      error: json['error'],
    );
  }

  factory PredictionResponse.error(String errorMessage) {
    return PredictionResponse(
      predictedFood: '',
      confidence: 0.0,
      nutritionData: const NutritionData(
        foodName: '',
        calories: 0,
        carbohydrates: 0,
        protein: 0,
        fat: 0,
      ),
      success: false,
      error: errorMessage,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'predictedFood': predictedFood,
      'confidence': confidence,
      'nutritionData': nutritionData.toJson(),
      'success': success,
      'error': error,
    };
  }
}