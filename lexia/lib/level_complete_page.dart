import 'auth_identity.dart';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'app_typography.dart';
import 'responsive_helper.dart';

class LevelCompletePage extends StatefulWidget {
  final int stars;
  final int level;
  final String childId;

  const LevelCompletePage({
    super.key,
    required this.stars,
    required this.level,
    required this.childId,
  });

  @override
  State<LevelCompletePage> createState() => _LevelCompletePageState();
}

class _LevelCompletePageState extends State<LevelCompletePage>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  bool _isSaving = false;
  bool _saved = false;

  static const Color textDark = Color(0xFF2D3142);
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color ivoryWhite = Color(0xFFFFFDFB);
  static const Color paleBlush = Color(0xFFFFF9F9);
  static const Color softCream = Color(0xFFFFFAF5);
  static const Color green = Color(0xFF59A685);

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();

    // Trophies are derived from bestStars of all three games on the map.
    // Child rules permit gameProgress, not trophy counter fields.
  }

  Future<void> _saveTrophy() async {
    if (_saved) return;

    if (widget.stars < 3) {
      _saved = true;
      return;
    }

    final uid = AuthIdentity.parentUid;
    if (uid.isEmpty) return;

    setState(() => _isSaving = true);

    final childRef = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('children')
        .doc(widget.childId);

    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(childRef);
        final data = snapshot.data() ?? {};

        final List completedLevels =
            (data['completedTrophyLevels'] as List?) ?? [];

        final int currentTrophies = ((data['trophies'] as num?)?.toInt() ?? 0);

        if (!completedLevels.contains(widget.level)) {
          transaction.set(childRef, {
            'trophies': currentTrophies + 1,
            'completedTrophyLevels': FieldValue.arrayUnion([widget.level]),
            'lastCompletedLevel': widget.level,
            'updatedAt': FieldValue.serverTimestamp(),
          }, SetOptions(merge: true));
        }
      });

      _saved = true;
    } catch (e) {
      debugPrint('Error saving trophy: $e');
    }

    if (mounted) {
      setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Widget _buildConfetti() {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          painter: ConfettiPainter(progress: _controller.value),
          size: Size.infinite,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    R.init(context);
    final bool isTablet = R.isTablet;
    final double scaleFactor = R.adaptiveScale;
    double adaptive(double value) => value * scaleFactor;

    Widget adaptContent(Widget child) {
      if (!isTablet) return child;
      return LayoutBuilder(
        builder: (context, constraints) => Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: R.adaptiveMaxContentWidth),
            child: SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(child: child),
              ),
            ),
          ),
        ),
      );
    }

    final String uid = AuthIdentity.parentUid;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('children')
          .doc(widget.childId)
          .snapshots(),
      builder: (context, userSnap) {
        final userData = userSnap.data?.data() ?? {};
        final bool useOpenDyslexic = userData['useOpenDyslexicFont'] == true;

        return Scaffold(
          backgroundColor: ivoryWhite,
          body: Stack(
            children: [
              Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [ivoryWhite, paleBlush, softCream, Colors.white],
                  ),
                ),
              ),
              _buildConfetti(),
              SafeArea(
                child: adaptContent(
                  Padding(
                    padding: EdgeInsets.all(adaptive(28)),
                    child: Column(
                      children: [
                        const Spacer(),
                        TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.75, end: 1.0),
                          duration: const Duration(milliseconds: 700),
                          curve: Curves.elasticOut,
                          builder: (context, scale, child) {
                            return Transform.scale(
                              scale: scale,
                              child: Container(
                                width: double.infinity,
                                padding: EdgeInsets.all(adaptive(28)),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(
                                    adaptive(34),
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.05),
                                      blurRadius: 24,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  children: [
                                    Image.asset(
                                      "assets/e_happy.png",
                                      height: adaptive(145),
                                      fit: BoxFit.contain,
                                      errorBuilder:
                                          (context, error, stackTrace) {
                                            return Container(
                                              width: adaptive(120),
                                              height: adaptive(120),
                                              decoration: BoxDecoration(
                                                color: primaryPurple
                                                    .withOpacity(0.08),
                                                shape: BoxShape.circle,
                                              ),
                                              child: Icon(
                                                Icons.celebration_rounded,
                                                size: adaptive(62),
                                                color: primaryPurple,
                                              ),
                                            );
                                          },
                                    ),

                                    const SizedBox(height: 18),

                                    if (widget.stars == 3)
                                      Icon(
                                        Icons.emoji_events_rounded,
                                        size: adaptive(70),
                                        color: Colors.amber,
                                      ),

                                    if (widget.stars == 3)
                                      const SizedBox(height: 12),

                                    Text(
                                      widget.stars == 3
                                          ? "You Got a Trophy!"
                                          : "Level Complete!",
                                      textAlign: TextAlign.center,
                                      style: AppTypography.getStyle(
                                        useOpenDyslexic: useOpenDyslexic,
                                        fontSize: adaptive(28),
                                        fontWeight: FontWeight.bold,
                                        color: textDark,
                                      ),
                                    ),

                                    const SizedBox(height: 10),

                                    Text(
                                      "Amazing work!",
                                      textAlign: TextAlign.center,
                                      style: AppTypography.getStyle(
                                        useOpenDyslexic: useOpenDyslexic,
                                        fontSize: adaptive(15),
                                        fontWeight: FontWeight.w500,
                                        color: textDark.withOpacity(0.65),
                                      ),
                                    ),

                                    const SizedBox(height: 18),

                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: List.generate(3, (index) {
                                        return TweenAnimationBuilder<double>(
                                          tween: Tween(begin: 0.0, end: 1.0),
                                          duration: Duration(
                                            milliseconds: 500 + (index * 150),
                                          ),
                                          curve: Curves.elasticOut,
                                          builder: (context, value, child) {
                                            return Transform.scale(
                                              scale: value,
                                              child: Icon(
                                                index < widget.stars
                                                    ? Icons.star_rounded
                                                    : Icons.star_border_rounded,
                                                size: adaptive(52),
                                                color: index < widget.stars
                                                    ? Colors.amber
                                                    : Colors.grey.shade300,
                                              ),
                                            );
                                          },
                                        );
                                      }),
                                    ),

                                    if (_isSaving) ...[
                                      const SizedBox(height: 12),
                                      Text(
                                        widget.stars == 3
                                            ? "Saving trophy..."
                                            : "Saving progress...",
                                        style: AppTypography.getStyle(
                                          useOpenDyslexic: useOpenDyslexic,
                                          fontSize: adaptive(12),
                                          fontWeight: FontWeight.w600,
                                          color: textDark.withOpacity(0.45),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                        const Spacer(),

                        SizedBox(
                          width: double.infinity,
                          height: adaptive(58),
                          child: ElevatedButton(
                            onPressed: _isSaving
                                ? null
                                : () {
                                    Navigator.pop(context, true);
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: green,
                              foregroundColor: Colors.white,
                              disabledBackgroundColor: green.withOpacity(0.45),
                              elevation: 0,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  adaptive(20),
                                ),
                              ),
                            ),
                            child: Text(
                              "Continue",
                              style: AppTypography.getStyle(
                                useOpenDyslexic: useOpenDyslexic,
                                fontSize: adaptive(17),
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class ConfettiPainter extends CustomPainter {
  final double progress;

  ConfettiPainter({required this.progress});

  final List<Color> colors = const [
    Color(0xFF6A5ACD),
    Color(0xFF59A685),
    Color(0xFFF1B4AF),
    Colors.amber,
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint();
    final random = Random(10);

    for (int i = 0; i < 45; i++) {
      final x = random.nextDouble() * size.width;
      final startY = -80 + random.nextDouble() * 120;
      final y = (startY + progress * (size.height + 180)) % (size.height + 80);

      paint.color = colors[i % colors.length].withOpacity(0.85);

      final rect = Rect.fromCenter(
        center: Offset(x, y),
        width: 8 + random.nextDouble() * 6,
        height: 12 + random.nextDouble() * 8,
      );

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(progress * 6.28 + i);
      canvas.translate(-x, -y);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(3)),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ConfettiPainter oldDelegate) {
    return oldDelegate.progress != progress;
  }
}
