import '../auth_identity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../app_typography.dart';
import '../games_selection_page.dart';

class LevelNode extends StatelessWidget {
  final int level;
  final String status;
  final Color color;
  final Offset position;
  final String childId;
  final bool hasTrophy;
  final int stars;
  final double? adaptiveScale;

  const LevelNode({
    super.key,
    required this.level,
    required this.status,
    required this.color,
    required this.position,
    required this.childId,
    required this.hasTrophy,
    required this.stars,
    this.adaptiveScale,
  });

  void _handleTap(BuildContext context) {
    if (status == "locked") return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) =>
            GamesSelectionPage(level: level, childId: childId),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = adaptiveScale ?? 1.0;
    final isLocked = status == "locked";
    final isCompleted = status == "completed";
    final isCurrent = status == "current";
    final String uid = AuthIdentity.parentUid;

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('children')
          .doc(childId)
          .snapshots(),
      builder: (context, userSnap) {
        final userData = userSnap.data?.data() ?? {};
        final bool useOpenDyslexic = userData['useOpenDyslexicFont'] == true;

        return Positioned(
          left: adaptiveScale == null ? position.dx : position.dx - 65 * s,
          width: adaptiveScale == null ? null : 130 * s,
          top: adaptiveScale == null
              ? position.dy
              : position.dy - (isCurrent ? 48 : 38) * s,
          child: GestureDetector(
            onTap: () => _handleTap(context),
            child: Column(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  alignment: Alignment.center,
                  children: [
                    if (isCurrent)
                      Container(
                        width: 96 * s,
                        height: 96 * s,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: color.withOpacity(0.14),
                        ),
                      ),

                    if (isCurrent)
                      Positioned(
                        top: -33 * s,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 10 * s,
                            vertical: 5 * s,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(18 * s),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.06),
                                blurRadius: 8 * s,
                              ),
                            ],
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.directions_car_filled_rounded,
                                color: Color(0xFF6A5ACD),
                                size: 18 * s,
                              ),
                              SizedBox(width: 4),
                              Text(
                                "Go!",
                                style: AppTypography.getStyle(
                                  useOpenDyslexic: useOpenDyslexic,
                                  fontSize: 13 * s,
                                  fontWeight: FontWeight.bold,
                                  color: const Color(0xFF2D3142),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                    Container(
                      width: 76 * s,
                      height: 76 * s,
                      decoration: BoxDecoration(
                        color: isLocked ? Colors.grey.shade400 : color,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 4),
                        boxShadow: [
                          BoxShadow(
                            color: isLocked
                                ? Colors.black.withOpacity(0.08)
                                : color.withOpacity(0.30),
                            blurRadius: 16 * s,
                            offset: const Offset(0, 7),
                          ),
                        ],
                      ),
                      child: Center(
                        child: isLocked
                            ? Icon(
                                Icons.lock_rounded,
                                color: Colors.white,
                                size: 30 * s,
                              )
                            : isCompleted
                            ? Icon(
                                Icons.check_rounded,
                                color: Colors.white,
                                size: 34 * s,
                              )
                            : Text(
                                "$level",
                                style: AppTypography.getStyle(
                                  useOpenDyslexic: useOpenDyslexic,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 24 * s,
                                ),
                              ),
                      ),
                    ),

                    if (hasTrophy)
                      Positioned(
                        top: -9 * s,
                        right: -8 * s,
                        child: Container(
                          width: 33 * s,
                          height: 33 * s,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.amber,
                            border: Border.all(color: Colors.white, width: 3),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.amber.withOpacity(0.35),
                                blurRadius: 8 * s,
                                offset: const Offset(0, 3),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.emoji_events_rounded,
                            color: Colors.white,
                            size: 18 * s,
                          ),
                        ),
                      ),
                  ],
                ),

                SizedBox(height: 8),

                Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: 12 * s,
                    vertical: 5 * s,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.94),
                    borderRadius: BorderRadius.circular(18 * s),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 8 * s,
                      ),
                    ],
                  ),
                  child: Text(
                    "Level $level",
                    style: AppTypography.getStyle(
                      useOpenDyslexic: useOpenDyslexic,
                      fontSize: 13 * s,
                      fontWeight: FontWeight.bold,
                      color: isLocked ? Colors.grey : const Color(0xFF2D3142),
                    ),
                  ),
                ),

                if (!isLocked) ...[
                  SizedBox(height: 5),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: List.generate(3, (index) {
                      return Icon(
                        index < stars
                            ? Icons.star_rounded
                            : Icons.star_border_rounded,
                        color: index < stars
                            ? Colors.amber
                            : Colors.grey.shade300,
                        size: 17 * s,
                      );
                    }),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
