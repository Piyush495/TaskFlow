import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../services/extenzy_auth_service.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const _bg = Color(0xFFF8F9FF);
  static const _primary = Color(0xFF0044A5);
  static const _primaryContainer = Color(0xFF0B5BD3);
  static const _onSurface = Color(0xFF0D1C2E);
  static const _onSurfaceVariant = Color(0xFF424654);
  static const _outlineVariant = Color(0xFFC2C6D6);

  bool _busy = false;
  String? _error;
  bool _showingSignUp = false;

  Future<void> _handleAuth() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ExtenzyAuthService.instance.signIn();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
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
          const _Orb(
            top: -200,
            right: -200,
            color: Color(0x334338CA),
            size: 520,
          ),
          const _Orb(
            bottom: -200,
            left: -180,
            color: Color(0x55F472B6),
            size: 480,
          ),
          IgnorePointer(
            child: CustomPaint(
              size: Size.infinite,
              painter: _DotGridPainter(
                color: const Color(0xFF0B5BD3).withValues(alpha: 0.06),
              ),
            ),
          ),
          const _FeatureBackdrop(),
          SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 32,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 460),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(24),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                      child: Container(
                        decoration: BoxDecoration(
                          color: const Color(0xB3FFFFFF),
                          borderRadius: BorderRadius.circular(24),
                          border: Border.all(
                            color: _outlineVariant.withValues(alpha: 0.3),
                          ),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x1F0B5BD3),
                              blurRadius: 40,
                              offset: Offset(0, 20),
                            ),
                          ],
                        ),
                        padding: const EdgeInsets.fromLTRB(32, 36, 32, 32),
                        child: _buildCardContent(),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCardContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [_primaryContainer, _primary],
                ),
                boxShadow: [
                  BoxShadow(
                    color: _primaryContainer.withValues(alpha: 0.35),
                    blurRadius: 16,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              alignment: Alignment.center,
              child: const Icon(
                Icons.lock_outline_rounded,
                color: Colors.white,
                size: 24,
              ),
            ),
            const SizedBox(width: 12),
            Text(
              'TaskFlow',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                color: _onSurface,
                letterSpacing: -0.6,
              ),
            ),
          ],
        ),
        const SizedBox(height: 28),
        Text(
          _showingSignUp ? 'Create your account' : 'Welcome back',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 30,
            fontWeight: FontWeight.w800,
            color: _primary,
            height: 1.15,
            letterSpacing: -1.0,
          ),
        ),
        const SizedBox(height: 10),
        Text(
          _showingSignUp
              ? 'Create your account to sync your tasks across devices and unlock Pro features.'
              : 'Sign in to pick up where you left off.',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 15,
            fontWeight: FontWeight.w500,
            color: _onSurfaceVariant,
            height: 1.5,
          ),
        ),
        const SizedBox(height: 28),
        SizedBox(
          width: double.infinity,
          child: FilledButton(
            onPressed: _busy ? null : _handleAuth,
            style: FilledButton.styleFrom(
              backgroundColor: _primaryContainer,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(vertical: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              elevation: 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_busy)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                else
                  const Icon(Icons.bolt_rounded, size: 20),
                const SizedBox(width: 10),
                Text(
                  _showingSignUp ? 'Sign up' : 'Login',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),
        Center(
          child: TextButton(
            onPressed: _busy
                ? null
                : () => setState(() => _showingSignUp = !_showingSignUp),
            child: RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  color: _onSurfaceVariant,
                  fontWeight: FontWeight.w500,
                ),
                children: [
                  TextSpan(
                    text: _showingSignUp
                        ? 'Already have an account? '
                        : "Don't have an account? ",
                  ),
                  TextSpan(
                    text: _showingSignUp ? 'Sign in' : 'Sign up',
                    style: GoogleFonts.plusJakartaSans(
                      color: _primaryContainer,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFFFDECEC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFE57373)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Color(0xFFC0392B),
                  size: 18,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    _error!,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      color: const Color(0xFF8B2A1F),
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 20),
        Container(height: 1, color: _outlineVariant.withValues(alpha: 0.45)),
        const SizedBox(height: 18),
        Row(
          children: [
            const Icon(
              Icons.shield_outlined,
              size: 18,
              color: _primaryContainer,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'Authentication happens securely in your browser. We never see your password.',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  color: _onSurfaceVariant,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _Orb extends StatelessWidget {
  final double? top;
  final double? bottom;
  final double? left;
  final double? right;
  final double size;
  final Color color;

  const _Orb({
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

class _FeatureBackdrop extends StatelessWidget {
  const _FeatureBackdrop();

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          // Below ~720px wide, the card is centered and the mock cards would
          // crowd it — hide them on narrow screens.
          if (w < 720) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned(
                left: w * 0.04,
                top: h * 0.10,
                child: Transform.rotate(
                  angle: -0.04,
                  child: Opacity(
                    opacity: 0.88,
                    child: _BackgroundFineCard(),
                  ),
                ),
              ),
              Positioned(
                right: w * 0.04,
                bottom: h * 0.06,
                child: Transform.rotate(
                  angle: 0.03,
                  child: Opacity(
                    opacity: 0.88,
                    child: _BackgroundTaskListCard(),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _BackgroundFineCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF0B5BD3).withValues(alpha: 0.22),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A0B5BD3),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.trending_up_rounded,
                  size: 16,
                  color: Color(0xFFDC2626),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                "This week's fines",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0D1C2E),
                ),
              ),
              const Spacer(),
              Text(
                '\$4.20',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFFDC2626),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 90,
            child: CustomPaint(
              size: const Size(double.infinity, 90),
              painter: _SparklinePainter(),
            ),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              for (final d in const ['M', 'T', 'W', 'T', 'F', 'S', 'S'])
                Text(
                  d,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: const Color(0xFF6B7280),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SparklinePainter extends CustomPainter {
  static const _points = <double>[0.10, 0.18, 0.22, 0.36, 0.48, 0.74, 0.88];

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final stepX = w / (_points.length - 1);

    final linePath = Path();
    final fillPath = Path();
    for (var i = 0; i < _points.length; i++) {
      final x = i * stepX;
      final y = h - (_points[i] * h);
      if (i == 0) {
        linePath.moveTo(x, y);
        fillPath.moveTo(x, h);
        fillPath.lineTo(x, y);
      } else {
        linePath.lineTo(x, y);
        fillPath.lineTo(x, y);
      }
    }
    fillPath.lineTo(w, h);
    fillPath.close();

    final fillPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Color(0x550B5BD3), Color(0x000B5BD3)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(fillPath, fillPaint);

    final linePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round
      ..color = const Color(0xFF0B5BD3);
    canvas.drawPath(linePath, linePaint);

    final dotPaint = Paint()..color = const Color(0xFF0B5BD3);
    final lastX = (_points.length - 1) * stepX;
    final lastY = h - (_points.last * h);
    canvas.drawCircle(Offset(lastX, lastY), 3.6, dotPaint);
    canvas.drawCircle(
      Offset(lastX, lastY),
      6,
      Paint()..color = const Color(0x330B5BD3),
    );
  }

  @override
  bool shouldRepaint(covariant _SparklinePainter oldDelegate) => false;
}

class _BackgroundTaskListCard extends StatelessWidget {
  static const _rows = <_BgTaskData>[
    _BgTaskData(
      title: 'Send onboarding email',
      meta: 'Done · 9:42 AM',
      state: _BgTaskState.done,
    ),
    _BgTaskData(
      title: 'Review PR #482',
      meta: 'Overdue +12 min',
      state: _BgTaskState.overdue,
    ),
    _BgTaskData(
      title: 'Write proposal draft',
      meta: 'In progress · due 3:00 PM',
      state: _BgTaskState.inProgress,
    ),
    _BgTaskData(
      title: 'Plan sprint kickoff',
      meta: 'Tomorrow · 10:00 AM',
      state: _BgTaskState.upcoming,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFF0B5BD3).withValues(alpha: 0.22),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x1A0B5BD3),
            blurRadius: 24,
            offset: Offset(0, 12),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: const Color(0xFFDBEAFE),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: const Icon(
                  Icons.checklist_rounded,
                  size: 16,
                  color: Color(0xFF0B5BD3),
                ),
              ),
              const SizedBox(width: 10),
              Text(
                "Today's tasks",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0D1C2E),
                ),
              ),
              const Spacer(),
              Text(
                '4',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF6B7280),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          for (var i = 0; i < _rows.length; i++) ...[
            _BgTaskRow(data: _rows[i]),
            if (i != _rows.length - 1) const SizedBox(height: 8),
          ],
        ],
      ),
    );
  }
}

enum _BgTaskState { done, overdue, inProgress, upcoming }

class _BgTaskData {
  final String title;
  final String meta;
  final _BgTaskState state;

  const _BgTaskData({
    required this.title,
    required this.meta,
    required this.state,
  });
}

class _BgTaskRow extends StatelessWidget {
  final _BgTaskData data;
  const _BgTaskRow({required this.data});

  @override
  Widget build(BuildContext context) {
    final isDone = data.state == _BgTaskState.done;
    final isOverdue = data.state == _BgTaskState.overdue;
    final isInProgress = data.state == _BgTaskState.inProgress;

    final Color metaColor = switch (data.state) {
      _BgTaskState.done => const Color(0xFF10B981),
      _BgTaskState.overdue => const Color(0xFFDC2626),
      _BgTaskState.inProgress => const Color(0xFF0B5BD3),
      _BgTaskState.upcoming => const Color(0xFF6B7280),
    };

    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(
          isDone
              ? Icons.check_circle
              : isOverdue
                  ? Icons.error
                  : isInProgress
                      ? Icons.adjust_rounded
                      : Icons.radio_button_unchecked,
          size: 18,
          color: isDone
              ? const Color(0xFF10B981)
              : isOverdue
                  ? const Color(0xFFDC2626)
                  : isInProgress
                      ? const Color(0xFF0B5BD3)
                      : const Color(0xFF9CA3AF),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                data.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: isDone
                      ? const Color(0xFF9CA3AF)
                      : const Color(0xFF0D1C2E),
                  decoration: isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                data.meta,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: metaColor,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
