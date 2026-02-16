import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../models/exam_session_model.dart';
import '../services/exam_grading_service.dart';

class ResultScreen extends StatefulWidget {
  final List<Uint8List> croppedImages;
  final ExamSession examSession;

  const ResultScreen({
    super.key,
    required this.croppedImages,
    required this.examSession,
  });

  @override
  State<ResultScreen> createState() => _ResultScreenState();
}

class _ResultScreenState extends State<ResultScreen> {
  List<ImageResult?> _detectionResults = [];
  List<String> _combinedLetters = [];
  bool _isDetecting = false;
  bool _isGraded = false;
  String _statusMessage = '';
  
  // Store processed images with bounding boxes
  List<Uint8List?> _processedImages = [];
  
  static const String batchUrl = 'https://scantron-flask.onrender.com/detect';
  static const String singleUrl = 'https://scantron-flask.onrender.com/detect_single';
  
  bool _useBatchMode = true;

  @override
  void initState() {
    super.initState();
    _detectionResults = List.filled(widget.croppedImages.length, null);
    _processedImages = List.filled(widget.croppedImages.length, null);
    _detectObjects();
  }

  Future<void> _detectObjects() async {
    if (_useBatchMode) {
      await _detectObjectsBatch();
    } else {
      await _detectObjectsSequentially();
    }
  }

  /// OPTION 1: Send all images in a single request (like Postman)
  Future<void> _detectObjectsBatch() async {
    setState(() {
      _isDetecting = true;
      _combinedLetters = [];
      _detectionResults = List.filled(widget.croppedImages.length, null);
      _processedImages = List.filled(widget.croppedImages.length, null);
      _statusMessage = 'Sending all images in one request...';
    });

    try {
      var request = http.MultipartRequest('POST', Uri.parse(batchUrl));
      
      print('=== BATCH REQUEST DEBUG ===');
      print('URL: $batchUrl');
      print('Number of images: ${widget.croppedImages.length}');
      
      for (int i = 0; i < widget.croppedImages.length; i++) {
        final imageBytes = widget.croppedImages[i];
        
        print('Image $i: ${imageBytes.length} bytes');
        
        request.files.add(
          http.MultipartFile.fromBytes(
            'image',
            imageBytes,
            filename: 'image_${i + 1}.png',
          ),
        );
      }

      setState(() {
        _statusMessage = 'Processing all ${widget.croppedImages.length} images...';
      });

      final startTime = DateTime.now();
      print('Request sent at: $startTime');

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 120),
        onTimeout: () {
          throw Exception('Request timeout');
        },
      );
      
      final response = await http.Response.fromStream(streamedResponse);
      
      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      print('Response received in: ${duration.inSeconds}s');
      print('Response status: ${response.statusCode}');
      print('Response headers: ${response.headers}');
      print('Response body length: ${response.body.length} characters');
      print('========================\n');

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        
        if (mounted) {
          setState(() {
            final results = jsonData['results'] as List;
            _combinedLetters = List<String>.from(jsonData['combined_letters'] ?? []);
            
            print('Parsed results count: ${results.length}');
            print('Combined letters count: ${_combinedLetters.length}');
            
            for (int i = 0; i < results.length && i < widget.croppedImages.length; i++) {
              final resultData = results[i];
              
              _detectionResults[i] = ImageResult(
                filename: resultData['filename'] as String,
                letters: List<String>.from(resultData['letters'] ?? []),
                imageUrl: resultData['image_url'] as String? ?? '',
                totalDetections: (resultData['detections'] as List?)?.length ?? 0,
              );
              
              print('Image $i results: ${_detectionResults[i]?.letters.length} letters detected');
              
              // Fetch the processed image with bounding boxes from URL
              final imageUrl = resultData['image_url'] as String?;
              if (imageUrl != null && imageUrl.isNotEmpty) {
                _fetchProcessedImage(i, imageUrl);
              }
            }
            
            _statusMessage = 'Detected ${_combinedLetters.length} total answers!';
          });
          
          print('Total combined letters: ${_combinedLetters.length}');
          print('Combined letters: $_combinedLetters');
        }
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('❌ Batch detection error: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: $e'),
            backgroundColor: Colors.red,
            duration: const Duration(seconds: 5),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isDetecting = false;
        });
      }
    }
  }

  /// OPTION 2: Send images one by one
  Future<void> _detectObjectsSequentially() async {
    setState(() {
      _isDetecting = true;
      _combinedLetters = [];
      _detectionResults = List.filled(widget.croppedImages.length, null);
      _processedImages = List.filled(widget.croppedImages.length, null);
    });

    for (int i = 0; i < widget.croppedImages.length; i++) {
      if (!mounted) break;

      setState(() {
        _statusMessage = 'Processing image ${i + 1} of ${widget.croppedImages.length}...';
      });

      try {
        await _detectSingleImage(i);
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Error processing image ${i + 1}: $e'),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 3),
            ),
          );
        }
      }

      if (i < widget.croppedImages.length - 1) {
        await Future.delayed(const Duration(milliseconds: 500));
      }
    }

    if (mounted) {
      setState(() {
        _isDetecting = false;
        _statusMessage = 'All images processed! Total: ${_combinedLetters.length} answers';
      });
    }
  }

  Future<void> _detectSingleImage(int index) async {
    try {
      final imageBytes = widget.croppedImages[index];
      
      print('=== SINGLE IMAGE REQUEST DEBUG ===');
      print('Image index: $index');
      print('Image size: ${imageBytes.length} bytes');
      
      var request = http.MultipartRequest('POST', Uri.parse(singleUrl));
      
      request.files.add(
        http.MultipartFile.fromBytes(
          'image',
          imageBytes,
          filename: 'image_${index + 1}.png',
        ),
      );

      final startTime = DateTime.now();
      print('Request sent at: $startTime');

      final streamedResponse = await request.send().timeout(
        const Duration(seconds: 60),
        onTimeout: () {
          throw Exception('Request timeout');
        },
      );
      
      final response = await http.Response.fromStream(streamedResponse);

      final endTime = DateTime.now();
      final duration = endTime.difference(startTime);
      print('Response received in: ${duration.inSeconds}s');
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      print('==================================\n');

      if (response.statusCode == 200) {
        final jsonData = json.decode(response.body);
        
        if (mounted) {
          setState(() {
            final resultData = jsonData;
            
            if (resultData['success'] == true) {
              final detectedLetters = List<String>.from(resultData['detected_letters']);
              
              print('Image ${index + 1}: Detected ${detectedLetters.length} answers: $detectedLetters');
              
              _detectionResults[index] = ImageResult(
                filename: resultData['filename'] as String,
                letters: detectedLetters,
                imageUrl: resultData['image_url'] as String,
                totalDetections: resultData['total_detections'] as int,
              );
              
              _combinedLetters.addAll(detectedLetters);
              
              // Fetch the processed image with bounding boxes from URL
              final imageUrl = resultData['image_url'] as String?;
              if (imageUrl != null && imageUrl.isNotEmpty) {
                _fetchProcessedImage(index, imageUrl);
              }
            } else {
              _detectionResults[index] = ImageResult(
                filename: 'image_${index + 1}.png',
                letters: [],
                imageUrl: '',
                totalDetections: 0,
              );
            }
          });
        }
      } else {
        throw Exception('Server error: ${response.statusCode} - ${response.body}');
      }
    } catch (e) {
      print('❌ Single image detection error: $e');
      if (mounted) {
        setState(() {
          _detectionResults[index] = ImageResult(
            filename: 'image_${index + 1}.png',
            letters: [],
            imageUrl: '',
            totalDetections: 0,
          );
        });
      }
      rethrow;
    }
  }

  /// Fetch the processed image with bounding boxes from server URL
  Future<void> _fetchProcessedImage(int index, String imageUrl) async {
    try {
      print('Fetching processed image $index from: $imageUrl');
      
      final response = await http.get(Uri.parse(imageUrl)).timeout(
        const Duration(seconds: 30),
        onTimeout: () {
          throw Exception('Image fetch timeout');
        },
      );

      if (response.statusCode == 200) {
        if (mounted) {
          setState(() {
            _processedImages[index] = response.bodyBytes;
          });
          print('✅ Successfully fetched processed image $index (${response.bodyBytes.length} bytes)');
        }
      } else {
        print('❌ Failed to fetch image $index: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ Error fetching processed image $index: $e');
    }
  }

  // Grade exam and show results
  Future<void> _gradeExam() async {
    if (_combinedLetters.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No detected answers to grade')),
      );
      return;
    }

    setState(() => _isGraded = true);

    try {
      // Grade the exam
      final gradingResult = ExamGradingService.gradeExam(
        widget.examSession.questions,
        _combinedLetters,
      );

      // Save to database
      await ExamGradingService.saveToDatabase(
        gradingResult['totalCorrect'],
        gradingResult['totalQuestions'],
        widget.examSession.durationSeconds,
        gradingResult['correctPerCourse'],
        gradingResult['totalPerCourse'],
      );

      // Show spider chart
      if (!mounted) return;
      ExamGradingService.showResultDialog(
        context,
        gradingResult['totalCorrect'],
        gradingResult['totalQuestions'],
        gradingResult['correctPerCourse'],
        gradingResult['totalPerCourse'],
      );
    } catch (e) {
      if (mounted) {
        setState(() => _isGraded = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error grading exam: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Answer Detection Results'),
        centerTitle: true,
        elevation: 2,
        actions: [
          IconButton(
            icon: Icon(_useBatchMode ? Icons.bolt : Icons.line_axis),
            tooltip: _useBatchMode ? 'Batch Mode' : 'Sequential Mode',
            onPressed: () {
              setState(() {
                _useBatchMode = !_useBatchMode;
              });
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(_useBatchMode 
                    ? 'Switched to Batch Mode (all at once)' 
                    : 'Switched to Sequential Mode (one by one)'),
                  duration: const Duration(seconds: 2),
                ),
              );
            },
          ),
          if (!_isDetecting)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'Re-detect',
              onPressed: _detectObjects,
            ),
        ],
      ),
      body: widget.croppedImages.isEmpty
          ? const Center(child: Text('No images'))
          : CustomScrollView(
              slivers: [
                SliverToBoxAdapter(
                  child: Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: _useBatchMode ? Colors.blue.shade50 : Colors.orange.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: _useBatchMode ? Colors.blue : Colors.orange,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          _useBatchMode ? Icons.bolt : Icons.line_axis,
                          color: _useBatchMode ? Colors.blue : Colors.orange,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _useBatchMode
                                ? 'Batch Mode: Sends all ${widget.croppedImages.length} images in ONE request (faster, more accurate)'
                                : 'Sequential Mode: Sends ${widget.croppedImages.length} separate requests (slower)',
                            style: TextStyle(
                              color: _useBatchMode ? Colors.blue.shade900 : Colors.orange.shade900,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                
                if (_isDetecting)
                  SliverToBoxAdapter(
                    child: _buildProgressCard(),
                  ),
                
                // MAIN: Combined answers card - shown first when detection completes
                if (_combinedLetters.isNotEmpty && !_isDetecting)
                  SliverToBoxAdapter(
                    child: _buildCombinedAnswersCard(),
                  ),

                // Check Now button - shown after detection, before grading
                if (_combinedLetters.isNotEmpty && !_isDetecting && !_isGraded)
                  SliverToBoxAdapter(
                    child: Container(
                      margin: const EdgeInsets.all(16),
                      child: ElevatedButton.icon(
                        onPressed: _gradeExam,
                        icon: const Icon(Icons.check_circle),
                        label: const Text('Check Now'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue.shade700,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          minimumSize: const Size(double.infinity, 56),
                        ),
                      ),
                    ),
                  ),
                
                // Individual detection results
                SliverPadding(
                  padding: const EdgeInsets.all(16),
                  sliver: SliverList(
                    delegate: SliverChildBuilderDelegate(
                      (context, index) => _buildDetectionCard(index),
                      childCount: widget.croppedImages.length,
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  Widget _buildProgressCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.blue.shade700, Colors.blue.shade500],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(
                  strokeWidth: 3,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  _statusMessage,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: LinearProgressIndicator(
              backgroundColor: Colors.white.withValues(alpha: 0.3),
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
              minHeight: 8,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCombinedAnswersCard() {
    return Container(
      margin: const EdgeInsets.all(16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.green.shade700, Colors.green.shade500],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.green.withValues(alpha: 0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.check_circle,
                  color: Colors.green.shade700,
                  size: 24,
                ),
              ),
              const SizedBox(width: 12),
              const Text(
                'All Detected Answers',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 12,
              children: _combinedLetters.asMap().entries.map((entry) {
                final index = entry.key;
                final letter = entry.value;
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                  decoration: BoxDecoration(
                    color: letter == '?' ? Colors.grey.shade200 : Colors.green.shade50,
                    border: Border.all(
                      color: letter == '?' ? Colors.grey : Colors.green.shade700,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${index + 1}.',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        letter,
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: letter == '?' ? Colors.grey.shade700 : Colors.green.shade700,
                        ),
                      ),
                    ],
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info_outline, color: Colors.white, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Total: ${_combinedLetters.length} answers detected across ${_detectionResults.where((r) => r != null).length} image(s)',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetectionCard(int index) {
    final result = _detectionResults[index];
    final isCompleted = result != null;
    final processedImage = _processedImages[index];

    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 24),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isCompleted 
                    ? [Colors.green.shade700, Colors.green.shade500]
                    : [Colors.grey.shade600, Colors.grey.shade400],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.max,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          '#${index + 1}',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isCompleted 
                                ? Colors.green.shade700 
                                : Colors.grey.shade700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          result?.filename ?? 'Image ${index + 1}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                          overflow: TextOverflow.ellipsis,
                          maxLines: 1,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: isCompleted
                        ? (result!.letters.isNotEmpty ? Colors.green : Colors.orange)
                        : Colors.grey,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    isCompleted
                        ? '${result!.letters.length} answers'
                        : 'Waiting...',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ),

          if (isCompleted) ...[
            // Image with bounding boxes
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.blue.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.blue.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.crop_free, size: 16, color: Colors.blue.shade700),
                        const SizedBox(width: 6),
                        Text(
                          processedImage != null 
                              ? 'Detections with Bounding Boxes' 
                              : 'Loading processed image...',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: processedImage != null
                        ? GestureDetector(
                            onTap: () {
                              // Show fullscreen image on tap
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => FullscreenImageView(
                                    imageBytes: processedImage,
                                    title: result.filename,
                                  ),
                                ),
                              );
                            },
                            child: Image.memory(
                              processedImage,
                              fit: BoxFit.contain,
                              width: double.infinity,
                            ),
                          )
                        : Container(
                            height: 200,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  SizedBox(
                                    width: 40,
                                    height: 40,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 3,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.blue.shade400,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 16),
                                  Text(
                                    'Loading processed image...',
                                    style: TextStyle(
                                      color: Colors.grey.shade600,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),

            // Detected letters
            if (result.letters.isNotEmpty)
              Container(
                margin: const EdgeInsets.symmetric(horizontal: 16),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.abc, color: Colors.green.shade700, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          'Detected Answers',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.grey.shade800,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: result.letters.asMap().entries.map((entry) {
                        final letter = entry.value;
                        return Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: letter == '?' 
                                ? Colors.orange.shade100 
                                : Colors.green.shade100,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: letter == '?' 
                                  ? Colors.orange 
                                  : Colors.green,
                              width: 2,
                            ),
                          ),
                          child: Text(
                            letter,
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                              color: letter == '?' 
                                  ? Colors.orange.shade700 
                                  : Colors.green.shade700,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
          ],

          const SizedBox(height: 12),
        ],
      ),
    );
  }
}

// Fullscreen image viewer
class FullscreenImageView extends StatelessWidget {
  final Uint8List imageBytes;
  final String title;

  const FullscreenImageView({
    super.key,
    required this.imageBytes,
    required this.title,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: Text(title),
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
      ),
      body: InteractiveViewer(
        minScale: 0.5,
        maxScale: 4.0,
        child: Center(
          child: Image.memory(imageBytes),
        ),
      ),
    );
  }
}

// Model class
class ImageResult {
  final String filename;
  final List<String> letters;
  final String imageUrl;
  final int totalDetections;

  ImageResult({
    required this.filename,
    required this.letters,
    required this.imageUrl,
    required this.totalDetections,
  });
}