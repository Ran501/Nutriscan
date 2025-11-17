import 'dart:io';
import 'package:image/image.dart' as img;
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter/foundation.dart';

class MLService {
  static Interpreter? _interpreter;
  static List<String>? _labels;
  
  // Food labels - matching your actual dataset
  static const List<String> _foodLabels = [
    'Apple',
    'Banana', 
    'Cabbage',
    'Carrot',
    'Cauliflower',
    'Chilli Pepper',
    'Cucumber',
    'Garlic',
    'Ginger',
    'Grapes',
    'Lemon',
    'Lettuce',
    'Mango',
    'Onion',
    'Orange',
    'Pear',
    'Peas',
    'Pineapple',
    'Pomegranate',
    'Potato',
    'Radish',
    'Spinach',
  ];
  
  /// Initialize the MobileNet-based food classification model
  static Future<void> initializeModel() async {
    try {
      print('🚀 Loading MobileNet TensorFlow Lite model...');
      
      // Load the MobileNet-based food classifier model
      _interpreter = await Interpreter.fromAsset('assets/models/food_classifier_model.tflite');
      
      // Set labels
      _labels = _foodLabels;
      
      print('✅ ML Model loaded successfully!');
      print('📊 Input shape: ${_interpreter!.getInputTensor(0).shape}');
      print('📊 Output shape: ${_interpreter!.getOutputTensor(0).shape}');
      print('🏷️ Labels count: ${_labels!.length}');
      
      // Verify the model is working
      final outputSize = _interpreter!.getOutputTensor(0).shape[1];
      if (outputSize != _labels!.length) {
        print('⚠️ Warning: Model outputs $outputSize classes but we have ${_labels!.length} labels');
      }
      
      // Model ready
      
    } catch (e) {
      print('❌ Error loading ML model: $e');
      print('📝 Make sure food_classifier_model.tflite is in assets/models/');
      throw Exception('Failed to load ML model: $e');
    }
  }
  
  /// Classify food from image file
  static Future<Map<String, dynamic>> classifyFood(XFile imageFile) async {
    try {
      if (_interpreter == null) {
        print('⚠️ ML Model not initialized, initializing now...');
        await initializeModel();
      }
      
      if (_interpreter == null) {
        throw Exception('Failed to initialize ML model');
      }
      
      print('📸 Processing image: ${imageFile.name}');
      print('🤖 Model ready - Input shape: ${_interpreter!.getInputTensor(0).shape}');
      
      // Process the image
      Uint8List imageBytes;
      if (kIsWeb) {
        imageBytes = await imageFile.readAsBytes();
      } else {
        imageBytes = await File(imageFile.path).readAsBytes();
      }
      
      // Decode and preprocess the image
      final processedImage = await _preprocessImage(imageBytes);
      
      // Get the actual output shape from the model
      final outputShape = _interpreter!.getOutputTensor(0).shape;
      final outputSize = outputShape[1]; // Number of classes the model outputs
      
      // Run inference with correct output shape
      final output = List.filled(outputSize, 0.0).reshape([1, outputSize]);
      _interpreter!.run(processedImage, output);
      
      // Get the results
      final predictions = output[0] as List<double>;
      
      // Debug logging - Show ALL predictions to see the pattern
      print('🔍 ALL ML Prediction Results:');
      for (int i = 0; i < predictions.length; i++) {
        final label = i < _labels!.length ? _labels![i] : 'Class_$i';
        print('  [$i] $label: ${predictions[i].toStringAsFixed(6)}');
      }
      
      // Find min/max values to understand the distribution
      double minVal = predictions.reduce((a, b) => a < b ? a : b);
      double maxVal = predictions.reduce((a, b) => a > b ? a : b);
      double avgVal = predictions.reduce((a, b) => a + b) / predictions.length;
      print('📊 Prediction stats: min=${minVal.toStringAsFixed(6)}, max=${maxVal.toStringAsFixed(6)}, avg=${avgVal.toStringAsFixed(6)}');
      
      final result = _processOutput(predictions);
      print('🎯 Top Prediction: ${result['label']} (${(result['confidence'] as double).toStringAsFixed(4)})');
      
      return result;
    } catch (e) {
      print('Error during classification: $e');
      return {
        'success': false,
        'error': 'Classification failed: $e',
        'confidence': 0.0,
        'label': 'Unknown',
      };
    }
  }
  
  /// Preprocess image for model input with multiple normalization attempts
  static Future<List<List<List<List<double>>>>> _preprocessImage(Uint8List imageBytes) async {
    try {
      print('📸 Image preprocessing started...');
      print('🔢 Image bytes length: ${imageBytes.length}');
      
      // Decode the image
      final image = img.decodeImage(imageBytes);
      if (image == null) throw Exception('Unable to decode image');
      
      print('🖼️ Original image size: ${image.width}x${image.height}');
      
      // Get model input dimensions
      final inputShape = _interpreter!.getInputTensor(0).shape;
      final inputHeight = inputShape[1];
      final inputWidth = inputShape[2];
      final inputChannels = inputShape[3];
      
      print('🎯 Target model input: ${inputWidth}x${inputHeight}x${inputChannels}');
      print('📐 Input shape: $inputShape');
      
      // Resize image to model input size with better interpolation
      final resized = img.copyResize(
        image, 
        width: inputWidth, 
        height: inputHeight,
        interpolation: img.Interpolation.cubic,
      );
      print('⚙️ Resized image: ${resized.width}x${resized.height}');
      
      // Convert image to the exact format most TensorFlow models expect
      final input = List.generate(
        1, // Batch size
        (batch) => List.generate(
          inputHeight,
          (y) => List.generate(
            inputWidth,
            (x) => List.generate(
              inputChannels,
              (c) {
                final pixel = resized.getPixel(x, y);
                // MobileNet preprocessing: normalize to [-1, 1] range
                switch (c) {
                  case 0: return (pixel.r.toDouble() / 127.5) - 1.0; // Red
                  case 1: return (pixel.g.toDouble() / 127.5) - 1.0; // Green  
                  case 2: return (pixel.b.toDouble() / 127.5) - 1.0; // Blue
                  default: return 0.0;
                }
              },
            ),
          ),
        ),
      );
      
      // Simple verification that different images produce different inputs
      double imageHash = 0.0;
      for (int y = 0; y < inputHeight; y += inputHeight ~/ 10) {
        for (int x = 0; x < inputWidth; x += inputWidth ~/ 10) {
          imageHash += input[0][y][x][0] + input[0][y][x][1] + input[0][y][x][2];
        }
      }
      print('🔑 Image hash: ${imageHash.toStringAsFixed(4)} (should vary for different images)');
      print('✅ Preprocessing complete - Input shape: [1, $inputHeight, $inputWidth, $inputChannels]');
      
      return input;
    } catch (e) {
      print('Error preprocessing image: $e');
      throw Exception('Image preprocessing failed: $e');
    }
  }
  
  /// Process model output to get readable results
  static Map<String, dynamic> _processOutput(List<double> predictions) {
    try {
      // Find the index with highest confidence
      int maxIndex = 0;
      double maxConfidence = predictions[0];
      
      for (int i = 1; i < predictions.length; i++) {
        if (predictions[i] > maxConfidence) {
          maxConfidence = predictions[i];
          maxIndex = i;
        }
      }
      
      // Get the predicted label
      final predictedLabel = maxIndex < _labels!.length 
          ? _labels![maxIndex] 
          : 'Unknown';
      
      return {
        'success': true,
        'label': predictedLabel,
        'confidence': maxConfidence,
        'allPredictions': _buildPredictionMap(predictions),
      };
    } catch (e) {
      print('Error processing output: $e');
      return {
        'success': false,
        'error': 'Output processing failed: $e',
        'confidence': 0.0,
        'label': 'Unknown',
      };
    }
  }
  
  /// Get model info
  static Map<String, dynamic> getModelInfo() {
    if (_interpreter == null) {
      return {'error': 'Model not loaded'};
    }
    
    return {
      'inputShape': _interpreter!.getInputTensor(0).shape,
      'outputShape': _interpreter!.getOutputTensor(0).shape,
      'inputType': _interpreter!.getInputTensor(0).type,
      'outputType': _interpreter!.getOutputTensor(0).type,
      'labelsCount': _labels?.length ?? 0,
    };
  }
  
  /// Build prediction map with available labels
  static Map<String, double> _buildPredictionMap(List<double> predictions) {
    final map = <String, double>{};
    for (int i = 0; i < predictions.length && i < _labels!.length; i++) {
      map[_labels![i]] = predictions[i];
    }
    // If model has more outputs than labels, use generic names
    for (int i = _labels!.length; i < predictions.length; i++) {
      map['Class_$i'] = predictions[i];
    }
    return map;
  }
  
  /// Test the model with different dummy inputs to see if it's working properly
  static Future<void> testModelWithDummyInputs() async {
    if (_interpreter == null) await initializeModel();
    
    final inputShape = _interpreter!.getInputTensor(0).shape;
    final outputShape = _interpreter!.getOutputTensor(0).shape;
    final inputHeight = inputShape[1];
    final inputWidth = inputShape[2];
    final inputChannels = inputShape[3];
    final outputSize = outputShape[1];
    
    print('⚙️ Testing model with different dummy inputs...');
    
    // Test 1: All zeros (black image)
    final blackInput = List.generate(1, (_) => 
      List.generate(inputHeight, (_) => 
        List.generate(inputWidth, (_) => 
          List.generate(inputChannels, (_) => 0.0))));
    
    final blackOutput = List.filled(outputSize, 0.0).reshape([1, outputSize]);
    _interpreter!.run(blackInput, blackOutput);
    final blackPreds = blackOutput[0] as List<double>;
    final blackMax = blackPreds.indexOf(blackPreds.reduce((a, b) => a > b ? a : b));
    print('⬛ Black image -> ${_labels![blackMax]} (${blackPreds[blackMax].toStringAsFixed(4)})');
    
    // Test 2: All ones (white image)
    final whiteInput = List.generate(1, (_) => 
      List.generate(inputHeight, (_) => 
        List.generate(inputWidth, (_) => 
          List.generate(inputChannels, (_) => 1.0))));
    
    final whiteOutput = List.filled(outputSize, 0.0).reshape([1, outputSize]);
    _interpreter!.run(whiteInput, whiteOutput);
    final whitePreds = whiteOutput[0] as List<double>;
    final whiteMax = whitePreds.indexOf(whitePreds.reduce((a, b) => a > b ? a : b));
    print('⬜ White image -> ${_labels![whiteMax]} (${whitePreds[whiteMax].toStringAsFixed(4)})');
    
    // Test 3: Random values
    final randomInput = List.generate(1, (_) => 
      List.generate(inputHeight, (_) => 
        List.generate(inputWidth, (_) => 
          List.generate(inputChannels, (_) => (DateTime.now().millisecondsSinceEpoch % 1000) / 1000.0))));
    
    final randomOutput = List.filled(outputSize, 0.0).reshape([1, outputSize]);
    _interpreter!.run(randomInput, randomOutput);
    final randomPreds = randomOutput[0] as List<double>;
    final randomMax = randomPreds.indexOf(randomPreds.reduce((a, b) => a > b ? a : b));
    print('🎲 Random image -> ${_labels![randomMax]} (${randomPreds[randomMax].toStringAsFixed(4)})');
    
    print('✅ Model test complete!');
  }
  
  /// Dispose of resources
  static void dispose() {
    _interpreter?.close();
    _interpreter = null;
    _labels = null;
  }
}
