import 'auth_identity.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'app_typography.dart';
import 'letter_scramble_page.dart';
import 'responsive_helper.dart';
import 'word_matching_page.dart';
import 'listen_and_spell_page.dart';

class GamesSelectionPage extends StatefulWidget {
  final int level;
  final String childId;

  const GamesSelectionPage({
    super.key,
    required this.level,
    required this.childId,
  });

  @override
  State<GamesSelectionPage> createState() => _GamesSelectionPageState();
}

class _GamesSelectionPageState extends State<GamesSelectionPage> {
  static const Color textDark = Color(0xFF2D3142);
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color ivoryWhite = Color(0xFFFFFDFB);
  static const Color paleBlush = Color(0xFFFFF9F9);
  static const Color softCream = Color(0xFFFFFAF5);

  static const Color coral = Color.fromARGB(255, 230, 157, 153);
  static const Color blue = Color(0xFF5B96CA);
  static const Color green = Color(0xFF59A685); // Used for completed state
  static const Color listenPurple = Color(0xFF8B6FD6);

  bool letterScrambleCompleted = false;
  bool wordMatchingCompleted = false;
  bool listenAndSpellCompleted = false;

  String get _uid => AuthIdentity.parentUid;

  DocumentReference<Map<String, dynamic>>? get _childRef {
    if (_uid.isEmpty || widget.childId.isEmpty) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(_uid)
        .collection('children')
        .doc(widget.childId);
  }

  bool _readLetterScrambleCompleted(Map<String, dynamic>? data) {
    if (data == null) return false;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final letterScramble = Map<String, dynamic>.from(
      levelProgress['letterScramble'] ?? {},
    );
    return letterScramble['completed'] == true;
  }

  int _readLetterScrambleBestStars(Map<String, dynamic>? data) {
    if (data == null) return 0;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final letterScramble = Map<String, dynamic>.from(
      levelProgress['letterScramble'] ?? {},
    );
    return ((letterScramble['bestStars'] as num?)?.toInt() ?? 0).clamp(0, 3);
  }

  bool _readWordMatchingCompleted(Map<String, dynamic>? data) {
    if (data == null) return false;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final wordMatching = Map<String, dynamic>.from(
      levelProgress['wordMatching'] ?? {},
    );
    return wordMatching['completed'] == true;
  }

  int _readWordMatchingBestStars(Map<String, dynamic>? data) {
    if (data == null) return 0;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final wordMatching = Map<String, dynamic>.from(
      levelProgress['wordMatching'] ?? {},
    );
    return ((wordMatching['bestStars'] as num?)?.toInt() ?? 0).clamp(0, 3);
  }

  bool _readListenAndSpellCompleted(Map<String, dynamic>? data) {
    if (data == null) return false;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final listenAndSpell = Map<String, dynamic>.from(
      levelProgress['listenAndSpell'] ?? {},
    );
    return listenAndSpell['completed'] == true;
  }

  int _readListenAndSpellBestStars(Map<String, dynamic>? data) {
    if (data == null) return 0;
    final gameProgress = Map<String, dynamic>.from(data['gameProgress'] ?? {});
    final levelKey = 'level_${widget.level}';
    final levelProgress = Map<String, dynamic>.from(
      gameProgress[levelKey] ?? {},
    );
    final listenAndSpell = Map<String, dynamic>.from(
      levelProgress['listenAndSpell'] ?? {},
    );
    return ((listenAndSpell['bestStars'] as num?)?.toInt() ?? 0).clamp(0, 3);
  }

  Future<void> _openLetterScramble() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            LetterScramblePage(level: widget.level, childId: widget.childId),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      setState(() {
        letterScrambleCompleted = true;
      });
    }
  }

  Future<void> _openWordMatching() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            WordMatchingPage(level: widget.level, childId: widget.childId),
      ),
    );

    if (!mounted) return;

    if (result == true) {
      setState(() {
        wordMatchingCompleted = true;
      });
    }
  }

  Future<void> _openListenAndSpell() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) =>
            ListenAndSpellPage(level: widget.level, childId: widget.childId),
      ),
    );

    if (!mounted) return;
    if (result == true) {
      setState(() {
        listenAndSpellCompleted = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    R.init(context);

    final childRef = _childRef;

    final double horizontalPad = R.adaptivePagePad;
    final double topMargin = R.safeTop + R.adaptiveSpace(35);
    final double bottomMargin = R.safeBottom + R.adaptiveSpace(120);

    if (childRef == null) {
      return const Scaffold(
        backgroundColor: ivoryWhite,
        body: Center(child: Text("Child profile not found")),
      );
    }

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: FirebaseFirestore.instance
          .collection('users')
          .doc(_uid)
          .collection('children')
          .doc(widget.childId)
          .snapshots(),
      builder: (context, userSnap) {
        final userData = userSnap.data?.data() ?? {};
        final bool useOpenDyslexic = userData['useOpenDyslexicFont'] == true;

        return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
          stream: childRef.snapshots(),
          builder: (context, snapshot) {
            final data = snapshot.data?.data();

            final bool isLetterScrambleCompleted =
                _readLetterScrambleCompleted(data) || letterScrambleCompleted;
            final int lsBestStars = _readLetterScrambleBestStars(data);

            final bool isWordMatchingCompleted =
                _readWordMatchingCompleted(data) || wordMatchingCompleted;
            final int wmBestStars = _readWordMatchingBestStars(data);

            final bool isListenAndSpellCompleted =
                _readListenAndSpellCompleted(data) || listenAndSpellCompleted;
            final int lasBestStars = _readListenAndSpellBestStars(data);

            return Scaffold(
              backgroundColor: ivoryWhite,
              body: Container(
                width: double.infinity,
                height: double.infinity,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [ivoryWhite, paleBlush, softCream, Colors.white],
                    stops: [0.0, 0.4, 0.7, 1.0],
                  ),
                ),
                child: Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: R.adaptiveMaxContentWidth,
                    ),
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(
                        horizontalPad,
                        topMargin,
                        horizontalPad,
                        bottomMargin,
                      ),
                      child: Column(
                        children: [
                          _buildTopBar(context, useOpenDyslexic),
                          SizedBox(height: R.adaptiveSpace(14)),

                          Text(
                            "Level ${widget.level} Games",
                            textAlign: TextAlign.center,
                            style: AppTypography.getStyle(
                              useOpenDyslexic: useOpenDyslexic,
                              fontSize: R.adaptiveText(26),
                              fontWeight: FontWeight.bold,
                              color: primaryPurple,
                              height: 1.05,
                            ),
                          ),

                          SizedBox(height: R.adaptiveSpace(5)),

                          Text(
                            "Choose a game to practice",
                            textAlign: TextAlign.center,
                            style: AppTypography.getStyle(
                              useOpenDyslexic: useOpenDyslexic,
                              fontSize: R.adaptiveText(12),
                              fontWeight: FontWeight.w500,
                              color: textDark.withOpacity(0.55),
                            ),
                          ),

                          SizedBox(height: R.adaptiveSpace(18)),

                          _buildCharacter(),

                          SizedBox(height: R.adaptiveSpace(20)),

                          _GameCard(
                            title: "Letter Scramble",
                            subtitle: isLetterScrambleCompleted
                                ? "Completed! Score: $lsBestStars/3 stars."
                                : "Arrange the letters to form the correct word.",
                            emoji: "🧩",
                            color: coral,
                            isLarge: true,
                            buttonText: isLetterScrambleCompleted
                                ? "Play Again"
                                : "Play",
                            isCompleted: isLetterScrambleCompleted,
                            useOpenDyslexic: useOpenDyslexic,
                            onTap: _openLetterScramble,
                          ),

                          SizedBox(height: R.adaptiveSpace(14)),

                          _GameCard(
                            title: "Listen and Spell",
                            subtitle: isListenAndSpellCompleted
                                ? "Completed! Score: $lasBestStars/3 stars."
                                : "Listen carefully and spell the word.",
                            emoji: "🎧",
                            color: listenPurple,
                            isLarge: true,
                            buttonText: isListenAndSpellCompleted
                                ? "Play Again"
                                : "Play",
                            isCompleted: isListenAndSpellCompleted,
                            useOpenDyslexic: useOpenDyslexic,
                            onTap: _openListenAndSpell,
                          ),

                          SizedBox(height: R.adaptiveSpace(14)),

                          _GameCard(
                            title: "Word Matching",
                            subtitle: isWordMatchingCompleted
                                ? "Completed! Score: $wmBestStars/3 stars."
                                : "Match the word with the picture.",
                            emoji: "✨",
                            color: blue,
                            isLarge: true,
                            buttonText: isWordMatchingCompleted
                                ? "Play Again"
                                : "Play",
                            isCompleted: isWordMatchingCompleted,
                            useOpenDyslexic: useOpenDyslexic,
                            onTap: _openWordMatching,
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
      },
    );
  }

  Widget _buildTopBar(BuildContext context, bool useOpenDyslexic) {
    return Row(
      children: [
        SizedBox(
          width: R.adaptiveSpace(48),
          height: R.adaptiveSpace(48),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            iconSize: R.adaptiveIcon(20),
            icon: const Icon(Icons.arrow_back_ios_new_rounded, color: textDark),
          ),
        ),
        const Expanded(child: SizedBox.shrink()),
        SizedBox(width: R.adaptiveSpace(48)),
      ],
    );
  }

  Widget _buildCharacter() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: R.adaptiveSpace(12)),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.55),
        borderRadius: BorderRadius.circular(R.adaptiveRadius(26)),
      ),
      child: Image.asset(
        "assets/e_happy.png",
        height: R.adaptiveSpace(105),
        fit: BoxFit.contain,
      ),
    );
  }
}

class _GameCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final String emoji;
  final Color color;
  final String buttonText;
  final bool isLocked;
  final bool isLarge;
  final bool isCompleted;
  final bool useOpenDyslexic;
  final VoidCallback onTap;

  const _GameCard({
    required this.title,
    required this.subtitle,
    required this.emoji,
    required this.color,
    required this.buttonText,
    required this.onTap,
    this.isLocked = false,
    this.isLarge = false,
    this.isCompleted = false,
    this.useOpenDyslexic = false,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        children: [
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(
              isLarge ? R.adaptiveSpace(16) : R.adaptiveSpace(12),
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(R.adaptiveRadius(22)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.025),
                  blurRadius: 12,
                  offset: const Offset(0, 5),
                ),
              ],
              border: Border.all(
                color: isCompleted
                    ? const Color(0xFF59A685)
                    : color.withOpacity(0.12),
                width: isCompleted ? 1.4 : 1,
              ),
            ),
            child: isLarge ? _largeLayout() : _smallLayout(),
          ),
        ],
      ),
    );
  }

  Widget _largeLayout() {
    return Row(
      children: [
        _iconBox(58),
        SizedBox(width: R.adaptiveSpace(14)),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _titleText(fontSize: 18),
              // Removed: SizedBox(height: R.adaptiveSpace(5)),
              // Removed: _subtitleText(),
              SizedBox(height: R.adaptiveSpace(12)),
              Row(
                children: [
                  Expanded(child: _button()),
                  if (isCompleted) ...[
                    SizedBox(width: R.adaptiveSpace(8)),
                    Container(
                      width: R.adaptiveIcon(28),
                      height: R.adaptiveIcon(28),
                      decoration: const BoxDecoration(
                        color: Color(0xFF59A685),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.check_rounded,
                        size: R.adaptiveIcon(18),
                        color: Colors.white,
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _smallLayout() {
    return Column(
      children: [
        _iconBox(46),
        SizedBox(height: R.adaptiveSpace(8)),
        _titleText(fontSize: 15, center: true),
        // Removed: SizedBox(height: R.adaptiveSpace(6)),
        // Removed: _subtitleText(center: true),
        SizedBox(height: R.adaptiveSpace(12)),
        _button(),
      ],
    );
  }

  Widget _iconBox(double size) {
    return Container(
      width: R.adaptiveIcon(size),
      height: R.adaptiveIcon(size),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
      ),
      child: Stack(
        children: [
          Center(
            child: Opacity(
              opacity: isLocked ? 0.3 : 1.0,
              child: Text(
                emoji,
                style: TextStyle(fontSize: R.adaptiveText(size * 0.40)),
              ),
            ),
          ),
          if (isLocked)
            Center(
              child: Icon(
                Icons.lock_outline_rounded,
                color: const Color(0xFF2D3142).withOpacity(0.4),
                size: R.adaptiveIcon(24),
              ),
            ),
        ],
      ),
    );
  }

  Widget _titleText({required double fontSize, bool center = false}) {
    return Text(
      title,
      textAlign: center ? TextAlign.center : TextAlign.start,
      maxLines: isLarge ? 2 : 3,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.getStyle(
        useOpenDyslexic: useOpenDyslexic,
        fontSize: R.adaptiveText(fontSize),
        fontWeight: FontWeight.bold,
        height: 1.1,
        color: color,
      ),
    );
  }

  Widget _subtitleText({bool center = false}) {
    return Text(
      subtitle,
      textAlign: center ? TextAlign.center : TextAlign.start,
      maxLines: isLarge ? 2 : 3,
      overflow: TextOverflow.ellipsis,
      style: AppTypography.getStyle(
        useOpenDyslexic: useOpenDyslexic,
        fontSize: isLarge ? R.adaptiveText(11.5) : R.adaptiveText(10),
        fontWeight: FontWeight.w400,
        height: 1.3,
        color: const Color(0xFF2D3142).withOpacity(0.55),
      ),
    );
  }

  Widget _button() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(
        vertical: isLarge ? R.adaptiveSpace(10) : R.adaptiveSpace(8),
      ),
      decoration: BoxDecoration(
        color: isLocked
            ? Colors.grey.shade300
            : isCompleted
            ? const Color(0xFF59A685)
            : color,
        borderRadius: BorderRadius.circular(R.adaptiveRadius(15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          if (isCompleted) ...[
            Icon(
              Icons.replay_rounded,
              size: isLarge ? R.adaptiveIcon(17) : R.adaptiveIcon(14),
              color: Colors.white,
            ),
            SizedBox(width: R.adaptiveSpace(6)),
          ],
          Flexible(
            child: Text(
              buttonText,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.getStyle(
                useOpenDyslexic: useOpenDyslexic,
                fontSize: isLarge ? R.adaptiveText(12.5) : R.adaptiveText(10),
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
