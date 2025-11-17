import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import '../models/prediction_response.dart';
import '../models/nutrition_data.dart';
import 'ml_service.dart';

class ApiService {
  static const String _baseUrl = 'https://api.nutriscan.app';
  static const String _usdaApiKey = 'Ofx71F2K9um0b78WN6e3V3iHaafwHtXvvlZrtBdE';
  static const String _usdaBaseUrl = 'https://api.nal.usda.gov/fdc/v1';

  // Predict food from image using local TensorFlow Lite model
  static Future<PredictionResponse> predictFood(XFile imageFile) async {
    try {
      // Use local ML model for prediction
      final mlResult = await MLService.classifyFood(imageFile);
      
      if (mlResult['success'] == true) {
        final foodName = mlResult['label'] as String;
        final confidence = mlResult['confidence'] as double;
        
        // Get nutrition data for the predicted food
        final nutritionData = await getNutritionData(foodName) ?? _getMockNutritionData(foodName);
        
        return PredictionResponse(
          predictedFood: foodName,
          confidence: confidence,
          nutritionData: nutritionData,
          success: true,
        );
      } else {
        return PredictionResponse.error(
          mlResult['error'] as String? ?? 'Food classification failed',
        );
      }
    } catch (e) {
      print('Error in ML prediction: $e');
      // Return error instead of mock data to see real issues
      return PredictionResponse.error(
        'ML Model Error: $e',
      );
    }
  }

  // Get nutrition data from USDA API
  static Future<NutritionData?> getNutritionData(String foodName) async {
    try {
      print('🔍 Fetching nutrition data for: $foodName');
      
      final encodedFoodName = Uri.encodeComponent(foodName);
      final uri = Uri.parse(
        '$_usdaBaseUrl/foods/search?query=$encodedFoodName&api_key=$_usdaApiKey&pageSize=5&dataType=Foundation,SR Legacy',
      );

      print('📡 USDA API Request: $uri');
      final response = await http.get(uri);

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        final foods = jsonData['foods'] as List?;

        if (foods != null && foods.isNotEmpty) {
          // Try to find the best match
          final food = _findBestMatch(foods, foodName);
          final nutrients = food['foodNutrients'] as List?;
          final description = food['description'] ?? foodName;

          print('✅ Found USDA food: $description');
          
          if (nutrients != null) {
            return _parseNutritionData(description, nutrients);
          }
        } else {
          print('⚠️ No USDA results found for: $foodName');
        }
      } else {
        print('❌ USDA API Error: ${response.statusCode} - ${response.body}');
      }
      
      // Return mock data if USDA API fails or returns no results
      print('🔄 Using fallback nutrition data for: $foodName');
      return _getMockNutritionData(foodName);
    } catch (e) {
      print('❌ USDA API Exception: $e');
      // Return mock data for demo purposes
      return _getMockNutritionData(foodName);
    }
  }

  // Find the best matching food from USDA results
  static Map<String, dynamic> _findBestMatch(List<dynamic> foods, String searchTerm) {
    // Simple scoring: prefer shorter descriptions and exact matches
    double bestScore = 0;
    Map<String, dynamic> bestMatch = foods.first;
    
    for (final food in foods) {
      final description = (food['description'] ?? '').toString().toLowerCase();
      final searchLower = searchTerm.toLowerCase();
      
      double score = 0;
      
      // Exact match gets highest score
      if (description.contains(searchLower)) {
        score += 100;
      }
      
      // Prefer shorter, more specific descriptions
      score += 50 / (description.length + 1);
      
      // Prefer Foundation and SR Legacy data types
      final dataType = food['dataType'] ?? '';
      if (dataType == 'Foundation' || dataType == 'SR Legacy') {
        score += 10;
      }
      
      if (score > bestScore) {
        bestScore = score;
        bestMatch = food;
      }
    }
    
    return bestMatch;
  }

  // Parse nutrition data from USDA response
  static NutritionData _parseNutritionData(
    String foodName,
    List<dynamic> nutrients,
  ) {
    double calories = 0;
    double carbs = 0;
    double protein = 0;
    double fat = 0;
    double fiber = 0;
    double sugar = 0;
    double sodium = 0;
    double vitaminC = 0;

    print('📊 Parsing ${nutrients.length} nutrients for: $foodName');

    for (final nutrient in nutrients) {
      final nutrientId = nutrient['nutrientId'];
      final value = (nutrient['value'] ?? 0).toDouble();
      final nutrientName = nutrient['nutrientName'] ?? 'Unknown';

      switch (nutrientId) {
        case 1008: // Energy (calories)
          calories = value;
          break;
        case 1005: // Carbohydrates
          carbs = value;
          break;
        case 1003: // Protein
          protein = value;
          break;
        case 1004: // Total lipid (fat)
          fat = value;
          break;
        case 1079: // Fiber
          fiber = value;
          break;
        case 2000: // Total sugars
          sugar = value;
          break;
        case 1093: // Sodium
          sodium = value;
          break;
        case 1162: // Vitamin C
          vitaminC = value;
          break;
      }
    }

    print('✅ Parsed nutrition: ${calories}kcal, ${carbs}g carbs, ${protein}g protein, ${fat}g fat');

    return NutritionData(
      foodName: foodName,
      calories: calories,
      carbohydrates: carbs,
      protein: protein,
      fat: fat,
    );
  }

  // Mock prediction response for demo/testing purposes
  static PredictionResponse _getMockPredictionResponse() {
    return PredictionResponse(
      predictedFood: 'Apple',
      confidence: 0.95,
      nutritionData: const NutritionData(
        foodName: 'Apple',
        calories: 52,
        carbohydrates: 14,
        protein: 0.3,
        fat: 0.2,
      ),
      success: true,
    );
  }

  // Mock nutrition data for demo/testing purposes
  static NutritionData _getMockNutritionData(String foodName) {
    // Return different mock data based on food name
    switch (foodName.toLowerCase()) {
      case 'apple':
        return const NutritionData(
          foodName: 'Apple',
          calories: 52,
          carbohydrates: 14,
          protein: 0.3,
          fat: 0.2,
        );
      case 'banana':
        return const NutritionData(
          foodName: 'Banana',
          calories: 89,
          carbohydrates: 23,
          protein: 1.1,
          fat: 0.3,
        );
      case 'orange':
        return const NutritionData(
          foodName: 'Orange',
          calories: 47,
          carbohydrates: 12,
          protein: 0.9,
          fat: 0.1,
        );
      default:
        return NutritionData(
          foodName: foodName,
          calories: 50,
          carbohydrates: 12,
          protein: 1,
          fat: 0.5,
        );
    }
  }
}