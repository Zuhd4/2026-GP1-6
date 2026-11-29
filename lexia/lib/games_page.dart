import 'auth_identity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_typography.dart';
import 'responsive_helper.dart';
import 'widgets/trail_painter.dart';
import 'widgets/level_node.dart';

class GamesPage extends StatelessWidget {
  final String childId;

  const GamesPage({super.key, required this.childId});

  static const Color ivoryWhite = Color(0xFFFFFDFB);
  static const Color paleBlush = Color(0xFFFFF9F9);
  static const Color softCream = Color(0xFFFFFAF5);
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color textDark = Color(0xFF2D3142);

  @override
  Widget build(BuildContext context) {
    R.init(context);

    final String uid = AuthIdentity.parentUid;

    if (uid.isEmpty) {
      return const Scaffold(body: Center(child: Text("User not logged in")));
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('children')
          .doc(childId)
          .snapshots(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _emptyMessage(context, 'Could not load game progress', false);
        }
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            backgroundColor: Colors.transparent,
            body: Center(
              child: CircularProgressIndicator(color: primaryPurple),
            ),
          );
        }
        if (!snapshot.hasData || !snapshot.data!.exists) {
          return _emptyMessage(context, 'Child profile not found', false);
        }
        final childData = snapshot.data!.data() ?? {};
        return _GamesMapContent(
          childId: childId,
          childData: childData,
          useOpenDyslexic: childData['useOpenDyslexicFont'] == true,
        );
      },
    );
  }

  Widget _emptyMessage(
    BuildContext context,
    String message,
    bool useOpenDyslexic,
  ) {
    R.init(context);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [ivoryWhite, paleBlush, softCream, Colors.white],
          ),
        ),
        child: Center(
          child: Text(
            message,
            style: AppTypography.getStyle(
              useOpenDyslexic: useOpenDyslexic,
              fontSize: R.text(16),
              fontWeight: FontWeight.w600,
              color: textDark,
            ),
          ),
        ),
      ),
    );
  }
}

class _GamesMapContent extends StatefulWidget {
  final String childId;
  final Map<String, dynamic> childData;
  final bool useOpenDyslexic;

  const _GamesMapContent({
    required this.childId,
    required this.childData,
    required this.useOpenDyslexic,
  });

  @override
  State<_GamesMapContent> createState() => _GamesMapContentState();
}

class _GamesMapContentState extends State<_GamesMapContent> {
  final ScrollController _scrollController = ScrollController();
  bool _didAutoScroll = false;

  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color textDark = Color(0xFF2D3142);

  Map<String, dynamic> get childData => widget.childData;
  String get childId => widget.childId;

  Map<String, dynamic> get _gameProgress {
    return Map<String, dynamic>.from(childData['gameProgress'] ?? {});
  }

  Map<String, dynamic> _levelProgress(int level) {
    final String levelKey = 'level_$level';
    return Map<String, dynamic>.from(_gameProgress[levelKey] ?? {});
  }

  Map<String, dynamic> _gameData(int level, String gameKey) {
    final levelProgress = _levelProgress(level);
    return Map<String, dynamic>.from(levelProgress[gameKey] ?? {});
  }

  bool _isGameCompleted(int level, String gameKey) {
    final game = _gameData(level, gameKey);
    return game['completed'] == true;
  }

  int _gameBestStars(int level, String gameKey) {
    final game = _gameData(level, gameKey);
    return ((game['bestStars'] as num?)?.toInt() ?? 0).clamp(0, 3);
  }

  bool _isLevelFullyCompleted(int level) {
    return _isGameCompleted(level, 'letterScramble') &&
        _isGameCompleted(level, 'wordMatching') &&
        _isGameCompleted(level, 'listenAndSpell');
  }

  int _levelAverageStars(int level) {
    final sumStars =
        _gameBestStars(level, 'letterScramble') +
        _gameBestStars(level, 'wordMatching') +
        _gameBestStars(level, 'listenAndSpell');

    return (sumStars ~/ 3).clamp(0, 3);
  }

  int get _totalStars {
    int total = 0;

    for (int level = 1; level <= 6; level++) {
      total += _gameBestStars(level, 'letterScramble');
      total += _gameBestStars(level, 'wordMatching');
      total += _gameBestStars(level, 'listenAndSpell');
    }

    return total;
  }

  bool _hasLevelTrophy(int level) {
    return _gameBestStars(level, 'letterScramble') == 3 &&
        _gameBestStars(level, 'wordMatching') == 3 &&
        _gameBestStars(level, 'listenAndSpell') == 3;
  }

  int get _totalTrophies {
    int trophyCount = 0;

    for (int level = 1; level <= 6; level++) {
      if (_hasLevelTrophy(level)) {
        trophyCount++;
      }
    }

    return trophyCount;
  }

  String _levelStatus(int level) {
    if (level == 1) {
      return _isLevelFullyCompleted(1) ? "completed" : "current";
    }

    final previousLevelCompleted = _isLevelFullyCompleted(level - 1);

    if (!previousLevelCompleted) return "locked";

    final currentLevelCompleted = _isLevelFullyCompleted(level);

    if (currentLevelCompleted) return "completed";

    return "current";
  }

  int get _currentLevel {
    for (int level = 1; level <= 6; level++) {
      if (_levelStatus(level) == "current") return level;
    }

    return 6;
  }

  bool get _adaptiveMap => R.isTablet;
  double get _mapScale => R.adaptiveScale;
  double _mapSpace(double value) =>
      _adaptiveMap ? value * _mapScale : R.gameSpace(value);

  Offset _roadPoint(int level, Size size) {
    final metric = TrailPainter.roadPath(size).computeMetrics().first;
    final fraction = 0.80 - (level - 1) * 0.135;
    final targetY = size.height * fraction;
    double low = 0;
    double high = metric.length;
    for (int i = 0; i < 30; i++) {
      final mid = (low + high) / 2;
      final point = metric.getTangentForOffset(mid)!.position;
      if (point.dy > targetY) {
        low = mid;
      } else {
        high = mid;
      }
    }
    return metric.getTangentForOffset((low + high) / 2)!.position;
  }

  double get _mapHeight => _mapSpace(1580);

  double _levelYPosition(int level) {
    switch (level) {
      case 1:
        return _mapSpace(1210);
      case 2:
        return _mapSpace(1010);
      case 3:
        return _mapSpace(800);
      case 4:
        return _mapSpace(590);
      case 5:
        return _mapSpace(380);
      case 6:
        return _mapSpace(175);
      default:
        return _mapSpace(1210);
    }
  }

  double _levelXPosition(int level, double mapWidth) {
    switch (level) {
      case 1:
        return mapWidth * 0.45;
      case 2:
        return mapWidth * 0.25;
      case 3:
        return mapWidth * 0.65;
      case 4:
        return mapWidth * 0.30;
      case 5:
        return mapWidth * 0.60;
      case 6:
        return mapWidth * 0.45;
      default:
        return mapWidth * 0.45;
    }
  }

  void _scrollToCurrentLevel(double topPadding, {double? roadY}) {
    if (_didAutoScroll) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;

      final screenHeight = MediaQuery.of(context).size.height;
      final targetY = roadY ?? (_levelYPosition(_currentLevel) + topPadding);

      final targetOffset = (targetY - (screenHeight * 0.45)).clamp(
        0.0,
        _scrollController.position.maxScrollExtent,
      );

      _scrollController.animateTo(
        targetOffset,
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
      );

      _didAutoScroll = true;
    });
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    R.init(context);

    final double topPadding = R.safeTop + R.gameSpace(62);
    final double outerPad = _mapSpace(9);
    final double mapSidePad = _mapSpace(12);

    if (!_adaptiveMap) _scrollToCurrentLevel(topPadding);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Container(
        width: double.infinity,
        height: double.infinity,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color(0xFFFFF7FB),
              Color(0xFFFFFAF0),
              Color(0xFFF7F3FF),
              Colors.white,
            ],
          ),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            mapSidePad,
            outerPad,
            mapSidePad,
            outerPad,
          ),
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFFCF6),
                  Color(0xFFFFF7FB),
                  Color(0xFFF7F3FF),
                  Colors.white,
                ],
              ),
              borderRadius: BorderRadius.circular(
                (_adaptiveMap ? R.adaptiveRadius(30) : R.gameRadius(30)),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 18,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(
                (_adaptiveMap ? R.adaptiveRadius(30) : R.gameRadius(30)),
              ),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final double mapWidth = constraints.maxWidth;
                  final mapSize = Size(
                    mapWidth,
                    _mapHeight + topPadding + _mapSpace(110),
                  );
                  if (_adaptiveMap) {
                    _scrollToCurrentLevel(
                      topPadding,
                      roadY: _roadPoint(_currentLevel, mapSize).dy,
                    );
                  }

                  return Stack(
                    children: [
                      SingleChildScrollView(
                        controller: _scrollController,
                        physics: const BouncingScrollPhysics(),
                        child: SizedBox(
                          height: _mapHeight + topPadding + _mapSpace(110),
                          width: double.infinity,
                          child: Stack(
                            children: [
                              Positioned.fill(
                                child: CustomPaint(
                                  painter: TrailPainter(
                                    currentLevel: _currentLevel,
                                    adaptiveScale: _adaptiveMap
                                        ? _mapScale
                                        : null,
                                  ),
                                ),
                              ),
                              _node(
                                1,
                                _levelStatus(1),
                                const Color(0xFF7D99D4),
                                _adaptiveMap
                                    ? _roadPoint(1, mapSize).dx
                                    : _levelXPosition(1, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(1, mapSize).dy
                                    : _levelYPosition(1),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                              _node(
                                2,
                                _levelStatus(2),
                                const Color(0xFFF1B0AB),
                                _adaptiveMap
                                    ? _roadPoint(2, mapSize).dx
                                    : _levelXPosition(2, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(2, mapSize).dy
                                    : _levelYPosition(2),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                              _node(
                                3,
                                _levelStatus(3),
                                const Color(0xFF59A685),
                                _adaptiveMap
                                    ? _roadPoint(3, mapSize).dx
                                    : _levelXPosition(3, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(3, mapSize).dy
                                    : _levelYPosition(3),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                              _node(
                                4,
                                _levelStatus(4),
                                primaryPurple,
                                _adaptiveMap
                                    ? _roadPoint(4, mapSize).dx
                                    : _levelXPosition(4, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(4, mapSize).dy
                                    : _levelYPosition(4),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                              _node(
                                5,
                                _levelStatus(5),
                                const Color(0xFFF1B4AF),
                                _adaptiveMap
                                    ? _roadPoint(5, mapSize).dx
                                    : _levelXPosition(5, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(5, mapSize).dy
                                    : _levelYPosition(5),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                              _node(
                                6,
                                _levelStatus(6),
                                const Color(0xFFFACC15),
                                _adaptiveMap
                                    ? _roadPoint(6, mapSize).dx
                                    : _levelXPosition(6, mapWidth),
                                _adaptiveMap
                                    ? _roadPoint(6, mapSize).dy
                                    : _levelYPosition(6),
                                _adaptiveMap ? 0.0 : topPadding,
                              ),
                            ],
                          ),
                        ),
                      ),
                      Positioned(
                        top: topPadding + _mapSpace(8),
                        left: _mapSpace(12),
                        child: _buildProgressCards(widget.useOpenDyslexic),
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  LevelNode _node(
    int level,
    String status,
    Color color,
    double x,
    double y,
    double topPadding,
  ) {
    return LevelNode(
      level: level,
      status: status,
      color: color,
      position: Offset(x, y + topPadding),
      childId: childId,
      hasTrophy: _hasLevelTrophy(level),
      stars: _levelAverageStars(level),
      adaptiveScale: _adaptiveMap ? _mapScale : null,
    );
  }

  Widget _buildProgressCards(bool useOpenDyslexic) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _miniCard(
          icon: Icons.emoji_events_rounded,
          iconColor: Colors.amber,
          title: "Trophies",
          value: "$_totalTrophies/6",
          bgColor: const Color(0xFFFFF8E1),
          useOpenDyslexic: useOpenDyslexic,
        ),
        SizedBox(height: _mapSpace(5)),
        _miniCard(
          icon: Icons.star_rounded,
          iconColor: Colors.amber,
          title: "Stars",
          value: "$_totalStars",
          bgColor: const Color(0xFFFFF3F7),
          useOpenDyslexic: useOpenDyslexic,
        ),
      ],
    );
  }

  Widget _miniCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String value,
    required Color bgColor,
    required bool useOpenDyslexic,
  }) {
    return Container(
      width: _mapSpace(95),
      padding: EdgeInsets.symmetric(
        horizontal: _mapSpace(8),
        vertical: _mapSpace(7),
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(
          (_adaptiveMap ? R.adaptiveRadius(14) : R.gameRadius(14)),
        ),
        border: Border.all(color: iconColor.withOpacity(0.25), width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: (_adaptiveMap ? R.adaptiveIcon(28) : R.gameIcon(28)),
            height: (_adaptiveMap ? R.adaptiveIcon(28) : R.gameIcon(28)),
            decoration: BoxDecoration(color: bgColor, shape: BoxShape.circle),
            child: Icon(
              icon,
              color: iconColor,
              size: (_adaptiveMap ? R.adaptiveIcon(17) : R.gameIcon(17)),
            ),
          ),
          SizedBox(width: R.space(6)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  value,
                  style: AppTypography.getStyle(
                    useOpenDyslexic: useOpenDyslexic,
                    fontSize: (_adaptiveMap
                        ? R.adaptiveText(14)
                        : R.gameText(14)),
                    fontWeight: FontWeight.bold,
                    color: textDark,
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
