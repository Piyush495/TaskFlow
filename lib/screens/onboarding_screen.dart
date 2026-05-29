import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class OnboardingScreen extends StatefulWidget {
  final VoidCallback onDone;

  const OnboardingScreen({super.key, required this.onDone});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _bg = Color(0xFFF8F9FF);
  static const _primary = Color(0xFF0044A5);
  static const _primaryContainer = Color(0xFF0B5BD3);
  static const _onSurface = Color(0xFF0D1C2E);
  static const _onSurfaceVariant = Color(0xFF424654);
  static const _outlineVariant = Color(0xFFC2C6D6);
  static const _surfaceContainerHigh = Color(0xFFDCE9FF);

  final _controller = PageController();
  int _index = 0;

  static const _pages = <_OnboardingPageData>[
    _OnboardingPageData(
      eyebrow: 'TaskFlow',
      eyebrowIcon: Icons.done_all_rounded,
      title: 'Plan your day with intent',
      body:
          'Capture every task with a real deadline. Tags, priorities, and a calm dashboard keep your focus where it belongs.',
      heroIcon: Icons.checklist_rounded,
    ),
    _OnboardingPageData(
      eyebrow: 'Accountability',
      eyebrowIcon: Icons.shield_outlined,
      title: 'Pay yourself for being late',
      body:
          'Set a per-minute fine and watch the cost of delay climb in real time. Your accrued total is visible on every screen.',
      heroIcon: Icons.payments_outlined,
    ),
    _OnboardingPageData(
      eyebrow: "You're ready",
      eyebrowIcon: Icons.rocket_launch_outlined,
      title: 'Ship more, every single day',
      body:
          'Sticky notes on your desktop, smart reminders, and offline-first storage. Everything you need to make today count.',
      heroIcon: Icons.workspace_premium_outlined,
    ),
  ];

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isLast => _index == _pages.length - 1;

  void _goNext() {
    if (_isLast) {
      widget.onDone();
      return;
    }
    _controller.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  Color(0xFFF1F4FF),
                  Color(0xFFF8F9FF),
                  Color(0xFFEEF2FF),
                ],
                stops: [0.0, 0.5, 1.0],
              ),
            ),
            child: SizedBox.expand(),
          ),
          const _DecorOrb(
            top: -160,
            right: -180,
            color: Color(0x330B5BD3),
            size: 560,
          ),
          const _DecorOrb(
            bottom: -180,
            left: -160,
            color: Color(0x80B1C5FF),
            size: 520,
          ),
          const _DecorOrb(
            top: 200,
            left: -120,
            color: Color(0x404338CA),
            size: 320,
          ),
          const _DecorOrb(
            bottom: 100,
            right: -80,
            color: Color(0x3399B6FF),
            size: 260,
          ),
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _DotGridPainter(
                color: const Color(0xFF0B5BD3).withValues(alpha: 0.06),
              ),
            ),
          ),
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: PageView.builder(
                    controller: _controller,
                    itemCount: _pages.length,
                    onPageChanged: (i) => setState(() => _index = i),
                    itemBuilder: (_, i) => _OnboardingCard(
                      data: _pages[i],
                      isLast: i == _pages.length - 1,
                      onNext: _goNext,
                      onSkip: widget.onDone,
                      primary: _primary,
                      primaryContainer: _primaryContainer,
                      onSurface: _onSurface,
                      onSurfaceVariant: _onSurfaceVariant,
                      outlineVariant: _outlineVariant,
                      surfaceContainerHigh: _surfaceContainerHigh,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      for (var i = 0; i < _pages.length; i++)
                        _PageDot(active: i == _index, color: _primary),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _OnboardingPageData {
  final String eyebrow;
  final IconData eyebrowIcon;
  final String title;
  final String body;
  final IconData heroIcon;

  const _OnboardingPageData({
    required this.eyebrow,
    required this.eyebrowIcon,
    required this.title,
    required this.body,
    required this.heroIcon,
  });
}

class _OnboardingCard extends StatelessWidget {
  final _OnboardingPageData data;
  final bool isLast;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  final Color primary;
  final Color primaryContainer;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outlineVariant;
  final Color surfaceContainerHigh;

  const _OnboardingCard({
    required this.data,
    required this.isLast,
    required this.onNext,
    required this.onSkip,
    required this.primary,
    required this.primaryContainer,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outlineVariant,
    required this.surfaceContainerHigh,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide = constraints.maxWidth > 760;
        return Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                  child: Stack(
                    children: [
                      Container(
                        decoration: BoxDecoration(
                          color: const Color(0xB3FFFFFF),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: outlineVariant.withValues(alpha: 0.3),
                            width: 1,
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1F0B5BD3),
                              blurRadius: 40,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        padding: EdgeInsets.fromLTRB(
                          wide ? 48 : 28,
                          wide ? 44 : 32,
                          wide ? 48 : 28,
                          wide ? 44 : 32,
                        ),
                        child: wide
                            ? _buildWide(context)
                            : _buildNarrow(context),
                      ),
                      Positioned(
                        left: 0,
                        top: 0,
                        bottom: 0,
                        child: Container(
                          width: 4,
                          color: primaryContainer,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildWide(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: _content(context)),
        const SizedBox(width: 36),
        SizedBox(
          width: 240,
          height: 240,
          child: _hero(),
        ),
      ],
    );
  }

  Widget _buildNarrow(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 180,
          child: Center(child: _hero()),
        ),
        const SizedBox(height: 16),
        _content(context),
      ],
    );
  }

  Widget _content(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 28,
              height: 28,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: primaryContainer,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(data.eyebrowIcon, color: Colors.white, size: 16),
            ),
            const SizedBox(width: 10),
            Text(
              data.eyebrow,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: onSurface,
                letterSpacing: -0.4,
              ),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Text(
          data.title,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 38,
            fontWeight: FontWeight.w800,
            color: primary,
            height: 1.1,
            letterSpacing: -1.2,
          ),
        ),
        const SizedBox(height: 14),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Text(
            data.body,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w500,
              color: onSurfaceVariant,
              height: 1.55,
              letterSpacing: -0.1,
            ),
          ),
        ),
        const SizedBox(height: 28),
        Row(
          children: [
            FilledButton(
              onPressed: onNext,
              style: FilledButton.styleFrom(
                backgroundColor: primaryContainer,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  horizontal: 26,
                  vertical: 14,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                elevation: 0,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    isLast ? 'Get Started' : 'Next',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Icon(
                    isLast
                        ? Icons.check_rounded
                        : Icons.arrow_forward_rounded,
                    size: 18,
                  ),
                ],
              ),
            ),
            if (!isLast) ...[
              const SizedBox(width: 12),
              OutlinedButton(
                onPressed: onSkip,
                style: OutlinedButton.styleFrom(
                  foregroundColor: primary,
                  side: BorderSide(color: primary, width: 1.4),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(
                  'Skip',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _hero() {
    return Stack(
      alignment: Alignment.center,
      children: [
        TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.96, end: 1.04),
          duration: const Duration(milliseconds: 1800),
          curve: Curves.easeInOut,
          builder: (_, scale, child) =>
              Transform.scale(scale: scale, child: child),
          child: Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xB3FFFFFF),
              border: Border.all(
                color: primary.withValues(alpha: 0.20),
                width: 1.4,
              ),
              boxShadow: [
                BoxShadow(
                  color: primaryContainer.withValues(alpha: 0.18),
                  blurRadius: 28,
                  offset: const Offset(0, 14),
                ),
              ],
            ),
          ),
        ),
        Transform.rotate(
          angle: 0.21,
          child: Container(
            margin: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xCCFFFFFF),
              border: Border.all(
                color: primary.withValues(alpha: 0.30),
                width: 1.2,
              ),
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.all(56),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [primaryContainer, primary],
            ),
            boxShadow: [
              BoxShadow(
                color: primaryContainer.withValues(alpha: 0.45),
                blurRadius: 24,
                offset: const Offset(0, 14),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Icon(
            data.heroIcon,
            color: Colors.white,
            size: 64,
          ),
        ),
      ],
    );
  }
}

class _DecorOrb extends StatelessWidget {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final Color color;

  const _DecorOrb({
    this.top,
    this.bottom,
    this.left,
    this.right,
    required this.size,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top,
      bottom: bottom,
      left: left,
      right: right,
      child: IgnorePointer(
        child: ClipOval(
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 60, sigmaY: 60),
            child: Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: color,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PageDot extends StatelessWidget {
  final bool active;
  final Color color;

  const _PageDot({required this.active, required this.color});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOut,
      margin: const EdgeInsets.symmetric(horizontal: 4),
      width: active ? 28 : 8,
      height: 6,
      decoration: BoxDecoration(
        color: active ? color : const Color(0xFFC2C6D6),
        borderRadius: BorderRadius.circular(999),
      ),
    );
  }
}

class _DotGridPainter extends CustomPainter {
  final Color color;

  _DotGridPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    const spacing = 28.0;
    const radius = 1.1;
    final paint = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += spacing) {
      for (var y = 0.0; y < size.height; y += spacing) {
        canvas.drawCircle(Offset(x, y), radius, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DotGridPainter oldDelegate) =>
      oldDelegate.color != color;
}
