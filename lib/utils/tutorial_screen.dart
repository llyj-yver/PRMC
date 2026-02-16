import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:video_player/video_player.dart';
import '../home_page.dart';

class TutorialScreen extends StatefulWidget {
  const TutorialScreen({super.key});

  @override
  State<TutorialScreen> createState() => _TutorialScreenState();
}

class _TutorialScreenState extends State<TutorialScreen> {
  final PageController _pageController = PageController();
  int _currentPage = 0;
  VideoPlayerController? _videoController;

  // ==================== BLUE & WHITE COLORS ====================
  static const Color primaryBlue = Color(0xFF2196F3);
  static const Color darkBlue = Color(0xFF1976D2);
  static const Color lightBlue = Color(0xFF64B5F6);
  static const Color bgWhite = Colors.white;
  static const Color cardWhite = Color(0xFFFAFAFA);
  static const Color textDark = Color(0xFF212121);
  static const Color textGray = Color(0xFF757575);
  static const Color borderGray = Color(0xFFE0E0E0);

  final List<TutorialPage> _pages = [
    // Introduction Card
    TutorialPage(
      title: 'Welcome to Reviewer App',
      description:
          'Your ultimate companion for exam preparation! This app helps you master your subjects through interactive tests, detailed analytics, and smart learning tools. Let\'s explore what you can do!',
      imagePath: 'assets/images/home.jpg', // Edit this path
      icon: Icons.celebration,
      iconColor: primaryBlue,
    ),
    // Assessments
    TutorialPage(
      title: 'Assessments',
      description:
          'Take comprehensive tests with hyper-correction feedback. When you answer incorrectly, the app provides detailed explanations to help you understand your mistakes and learn from them effectively.',
      imagePath: 'assets/images/assessment.jpg', // Edit this path
      icon: Icons.assessment,
      iconColor: const Color(0xFF4CAF50),
    ),
    // Review Materials
    TutorialPage(
      title: 'Review Materials',
      description:
          'Access all your study materials in one place. Browse through comprehensive notes, summaries, and resources organized by subject to reinforce your learning and prepare thoroughly.',
      imagePath: 'assets/images/revmat.jpg', // Edit this path
      icon: Icons.menu_book,
      iconColor: const Color(0xFF9C27B0),
    ),
    // Pre-Board
    TutorialPage(
      title: 'Pre-Board Exams',
      description:
          'Take full-length pre-board examinations that analyze your performance and identify your weak areas in major subjects. Get personalized insights to focus your study efforts where they matter most.',
      imagePath: 'assets/images/preboard.jpg', // Edit this path
      icon: Icons.quiz,
      iconColor: const Color(0xFFFF9800),
    ),
    // Statistics
    TutorialPage(
      title: 'Statistics & Analytics',
      description:
          'Track your progress with detailed performance metrics, visual charts, and trend analysis. Monitor your improvement over time and see which subjects need more attention.',
      imagePath: 'assets/images/stats.jpg', // Edit this path
      icon: Icons.bar_chart,
      iconColor: const Color(0xFF00BCD4),
    ),
    // Scantron (Video)
    TutorialPage(
      title: 'Scantron Scanner',
      description:
          'Use your camera to scan traditional scantron answer sheets. The app automatically reads your answers and provides instant results, making it easy to check multiple-choice tests quickly.',
      videoPath:
          'assets/tutorial/scantron_demo.mp4', // Edit this path - VIDEO FILE
      icon: Icons.camera_alt,
      iconColor: const Color(0xFFF44336),
      isVideo: true,
    ),
    // Settings
    TutorialPage(
      title: 'Settings & More',
      description:
          'Customize your learning experience, manage your account, view app information, and access support. Everything you need to personalize the app is right here.',
      imagePath: 'assets/tutorial/settings.png', // Edit this path
      icon: Icons.settings,
      iconColor: textGray,
    ),
  ];

  @override
  void dispose() {
    _pageController.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _completeIntroduction() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('tutorial_completed', true);

    if (mounted) {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomePage()),
      );
    }
  }

  void _onNextPressed() {
    if (_currentPage < _pages.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeInOut,
      );
    } else {
      _completeIntroduction();
    }
  }

  void _onSkipPressed() {
    _completeIntroduction();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: bgWhite,
      body: SafeArea(
        child: Column(
          children: [
            // Skip Button
            Padding(
              padding: const EdgeInsets.all(16),
              child: Align(
                alignment: Alignment.topRight,
                child: TextButton(
                  onPressed: _onSkipPressed,
                  child: Text(
                    'Skip',
                    style: TextStyle(
                      color: textGray,
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),

            // Page Content
            Expanded(
              child: PageView.builder(
                controller: _pageController,
                onPageChanged: (index) {
                  setState(() {
                    _currentPage = index;
                  });

                  // Dispose previous video controller if exists
                  _videoController?.dispose();
                  _videoController = null;

                  // Initialize video if current page has video
                  if (_pages[index].isVideo &&
                      _pages[index].videoPath != null) {
                    _initializeVideo(_pages[index].videoPath!);
                  }
                },
                itemCount: _pages.length,
                itemBuilder: (context, index) {
                  return _buildTutorialCard(_pages[index]);
                },
              ),
            ),

            // Page Indicator
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: List.generate(
                  _pages.length,
                  (index) => AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    margin: const EdgeInsets.symmetric(horizontal: 4),
                    width: _currentPage == index ? 24 : 8,
                    height: 8,
                    decoration: BoxDecoration(
                      color: _currentPage == index ? primaryBlue : borderGray,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ),
            ),

            // Next Button
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _onNextPressed,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: primaryBlue,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 2,
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        _currentPage == _pages.length - 1
                            ? 'Get Started'
                            : 'Next',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _currentPage == _pages.length - 1
                            ? Icons.check
                            : Icons.arrow_forward,
                        size: 20,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTutorialCard(TutorialPage page) {
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          // Icon Badge
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: page.iconColor.withValues(alpha: 0.1),
              shape: BoxShape.circle,
            ),
            child: Icon(page.icon, size: 48, color: page.iconColor),
          ),

          const SizedBox(height: 24),

          // Title
          Text(
            page.title,
            style: const TextStyle(
              color: textDark,
              fontSize: 24,
              fontWeight: FontWeight.bold,
            ),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 16),

          // Description
          Text(
            page.description,
            style: TextStyle(color: textGray, fontSize: 15, height: 1.5),
            textAlign: TextAlign.center,
          ),

          const SizedBox(height: 32),

          // Image or Video
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 300),
            decoration: BoxDecoration(
              color: cardWhite,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: borderGray, width: 1),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.08),
                  blurRadius: 20,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: page.isVideo
                  ? _buildVideoPlayer()
                  : _buildImageDisplay(page.imagePath!),
            ),
          ),

          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildImageDisplay(String imagePath) {
    return Image.asset(
      imagePath,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 300,
          color: cardWhite,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.image_outlined,
                size: 64,
                color: textGray.withValues(alpha: 0.5),
              ),
              const SizedBox(height: 16),
              Text(
                'Image placeholder',
                style: TextStyle(color: textGray, fontSize: 14),
              ),
              const SizedBox(height: 8),
              Text(
                'Add image at:\n$imagePath',
                style: TextStyle(
                  color: textGray.withValues(alpha: 0.7),
                  fontSize: 11,
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildVideoPlayer() {
    if (_videoController == null) {
      return Container(
        height: 300,
        color: cardWhite,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.play_circle_outline,
              size: 64,
              color: textGray.withValues(alpha: 0.5),
            ),
            const SizedBox(height: 16),
            Text(
              'Video placeholder',
              style: TextStyle(color: textGray, fontSize: 14),
            ),
            const SizedBox(height: 8),
            Text(
              'Add video at:\nassets/tutorial/scantron_demo.mp4',
              style: TextStyle(
                color: textGray.withValues(alpha: 0.7),
                fontSize: 11,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        AspectRatio(
          aspectRatio: _videoController!.value.aspectRatio,
          child: VideoPlayer(_videoController!),
        ),
        // Play/Pause Button
        if (!_videoController!.value.isPlaying)
          IconButton(
            onPressed: () {
              setState(() {
                _videoController!.play();
              });
            },
            icon: Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.6),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow,
                color: Colors.white,
                size: 32,
              ),
            ),
          ),
      ],
    );
  }

  void _initializeVideo(String videoPath) {
    _videoController = VideoPlayerController.asset(videoPath)
      ..initialize()
          .then((_) {
            setState(() {});
          })
          .catchError((error) {
            // Video failed to load - this is okay, placeholder will show
          });
  }
}

// Tutorial Page Model
class TutorialPage {
  final String title;
  final String description;
  final String? imagePath;
  final String? videoPath;
  final IconData icon;
  final Color iconColor;
  final bool isVideo;

  TutorialPage({
    required this.title,
    required this.description,
    this.imagePath,
    this.videoPath,
    required this.icon,
    required this.iconColor,
    this.isVideo = false,
  });
}
