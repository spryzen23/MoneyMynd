import 'package:flutter/material.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import 'package:moneymynd/constants.dart';
import '../main.dart';

class OnboardingPage extends StatefulWidget {
  const OnboardingPage({Key? key}) : super(key: key);

  @override
  State<OnboardingPage> createState() => _OnboardingPageState();
}

class _OnboardingPageState extends State<OnboardingPage> {
  final PageController _controller = PageController();
  bool isLastPage = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _finishOnboarding() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (_) => const MyHomePage(title: 'MoneyMynd Home'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Container(
          padding: const EdgeInsets.only(bottom: 80),
          child: PageView(
            controller: _controller,
            onPageChanged: (index) {
              setState(() => isLastPage = index == 3);
            },
            children: [
              _buildPage(
                image: 'assets/images/notebook.png',
                title: 'Personal Notebooks',
                description: 'Track your personal expenses effortlessly in your own digital notebook.',
              ),
              _buildPage(
                image: 'assets/images/group.png',
                title: 'Shared Groups',
                description: 'Create groups with friends to seamlessly split bills and shared expenses.',
              ),
              _buildPage(
                image: 'assets/images/nosettle.png',
                title: 'Settle Up',
                description: 'Keep track of who owes whom and settle debts with a single tap.',
              ),
              _buildPage(
                image: 'assets/images/connecting.png',
                title: 'Ready, Set...',
                description: 'Experience life without petty liabilities. Let\'s get started!',
              ),
            ],
          ),
        ),
      ),
      bottomSheet: Container(
        color: AppColors.background,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        height: 80,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            // Skip Button
            TextButton(
              onPressed: _finishOnboarding,
              child: const Text(
                'Skip',
                style: TextStyle(
                  fontFamily: 'Montserrat_500',
                  color: AppColors.textMuted,
                ),
              ),
            ),

            // Page Indicator
            SmoothPageIndicator(
              controller: _controller,
              count: 4,
              effect: const WormEffect(
                spacing: 12,
                dotColor: AppColors.lightgrey,
                activeDotColor: AppColors.primary,
                dotHeight: 8,
                dotWidth: 8,
              ),
              onDotClicked: (index) => _controller.animateToPage(
                index,
                duration: const Duration(milliseconds: 500),
                curve: Curves.easeIn,
              ),
            ),

            // Next / Get Started Button
            TextButton(
              onPressed: () {
                if (isLastPage) {
                  _finishOnboarding();
                } else {
                  _controller.nextPage(
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeIn,
                  );
                }
              },
              child: Text(
                isLastPage ? 'Start' : 'Next',
                style: const TextStyle(
                  fontFamily: 'Montserrat_600',
                  color: AppColors.primary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPage({
    required String image,
    required String title,
    required String description,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Image with a subtle color filter to match aesthetic
          ColorFiltered(
            colorFilter: const ColorFilter.matrix(<double>[
              0.2126, 0.7152, 0.0722, 0, 0,
              0.2126, 0.7152, 0.0722, 0, 0,
              0.2126, 0.7152, 0.0722, 0, 0,
              0, 0, 0, 1, 0,
            ]),
            child: Image.asset(
              image,
              height: 250,
              fit: BoxFit.contain,
            ),
          ),
          const SizedBox(height: 64),
          Text(
            title,
            style: const TextStyle(
              color: AppColors.black,
              fontSize: 24,
              fontFamily: 'Montserrat_600',
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Text(
            description,
            style: const TextStyle(
              color: AppColors.textMuted,
              fontSize: 14,
              fontFamily: 'Montserrat_400',
              height: 1.5,
            ),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }
}
