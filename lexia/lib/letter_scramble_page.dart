import 'auth_identity.dart';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_typography.dart';
import 'widgets/lexia_popup.dart';
import 'level_complete_page.dart';
import 'responsive_helper.dart';

class LetterScramblePage extends StatefulWidget {
  final int level;
  final String childId;

  const LetterScramblePage({
    super.key,
    required this.level,
    required this.childId,
  });

  @override
  State<LetterScramblePage> createState() => _LetterScramblePageState();
}

class _LetterScramblePageState extends State<LetterScramblePage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final Random _random = Random();

  static const Color textDark = Color(0xFF2D3142);
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color ivoryWhite = Color(0xFFFFFDFB);
  static const Color paleBlush = Color(0xFFFFF9F9);
  static const Color softCream = Color(0xFFFFFAF5);
  static const Color green = Color(0xFF59A685);

  final int totalWordsPerRound = 3;
  final int maxAttemptsPerWord = 3;
  final int requiredCorrectToPass = 2;

  List<Map<String, String>> roundWords = [];
  Set<String> previousRoundWords = {};

  int currentWordIndex = 0;
  int attemptsForCurrentWord = 0;
  int stars = 0;
  int correctWithoutHelp = 0;

  String targetWord = "";
  String currentImageUrl = "";
  String currentImageStoragePath = "";
  Future<String?>? currentImageFuture;

  List<String> scrambledLetters = [];
  List<String> selectedLetters = [];

  bool isLoading = true;
  bool isChecking = false;
  bool useOpenDyslexic = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    loadNewRound();
  }

  List<String> _buildScrambledLetters(String word) {
    final letters = word.replaceAll(' ', '').split('');
    if (letters.length <= 1) return letters;

    final shuffled = List<String>.from(letters);
    int attempts = 0;

    do {
      shuffled.shuffle();
      attempts++;
    } while (shuffled.join() == word.replaceAll(' ', '') && attempts < 10);

    return shuffled;
  }

  Future<List<Map<String, String>>> _fetchRoundWords() async {
    const collectionName = 'vocabulary_test';
    final randomValue = _random.nextDouble();

    QuerySnapshot<Map<String, dynamic>> snapshot = await _firestore
        .collection(collectionName)
        .where('status', isEqualTo: 'done')
        .where('validation_status', isEqualTo: 'done')
        .where('image_status', isEqualTo: 'done')
        .where('image_validation_status', isEqualTo: 'done')
        .where('is_safe', isEqualTo: true)
        .where('is_educational', isEqualTo: true)
        .where('is_representable', isEqualTo: true)
        .where('level', isEqualTo: widget.level)
        .orderBy('shuffle_key')
        .startAt([randomValue])
        .limit(30)
        .get();

    if (snapshot.docs.length < totalWordsPerRound) {
      snapshot = await _firestore
          .collection(collectionName)
          .where('status', isEqualTo: 'done')
          .where('validation_status', isEqualTo: 'done')
          .where('image_status', isEqualTo: 'done')
          .where('image_validation_status', isEqualTo: 'done')
          .where('is_safe', isEqualTo: true)
          .where('is_educational', isEqualTo: true)
          .where('is_representable', isEqualTo: true)
          .where('level', isEqualTo: widget.level)
          .orderBy('shuffle_key')
          .limit(30)
          .get();
    }

    final words = snapshot.docs
        .map((doc) {
          final data = doc.data();

          final word = (data['word'] ?? '').toString().trim().toLowerCase();

          final imageUrl =
              (data['image_url'] ?? data['imageUrl'] ?? data['image'] ?? '')
                  .toString()
                  .trim();

          final imageStoragePath = (data['image_storage_path'] ?? '')
              .toString()
              .trim();

          return {
            'word': word,
            'imageUrl': imageUrl,
            'imageStoragePath': imageStoragePath,
          };
        })
        .where((item) {
          final word = item['word'] ?? '';
          return word.isNotEmpty && !previousRoundWords.contains(word);
        })
        .toList();

    words.shuffle();

    return words.take(totalWordsPerRound).toList();
  }

  Future<void> loadNewRound() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      isChecking = false;
      errorMessage = null;

      roundWords.clear();
      currentWordIndex = 0;
      attemptsForCurrentWord = 0;
      stars = 0;
      correctWithoutHelp = 0;

      targetWord = "";
      currentImageUrl = "";
      currentImageStoragePath = "";
      currentImageFuture = null;
      selectedLetters.clear();
      scrambledLetters.clear();
    });

    try {
      final fetchedWords = await _fetchRoundWords();

      if (fetchedWords.length < totalWordsPerRound) {
        if (!mounted) return;
        setState(() {
          errorMessage =
              "Not enough new words found for this level. Please add more words.";
          isLoading = false;
        });
        return;
      }

      if (!mounted) return;

      setState(() {
        roundWords = fetchedWords;
        _loadCurrentWord();
        isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        errorMessage = "Failed to load words: $e";
        isLoading = false;
      });
    }
  }

  void _loadCurrentWord() {
    final current = roundWords[currentWordIndex];

    targetWord = current['word'] ?? '';
    currentImageUrl = current['imageUrl'] ?? '';
    currentImageStoragePath = current['imageStoragePath'] ?? '';
    currentImageFuture = _getImageDownloadUrl(
      storagePath: currentImageStoragePath,
      fallbackUrl: currentImageUrl,
    );

    attemptsForCurrentWord = 0;
    selectedLetters = [];
    scrambledLetters = _buildScrambledLetters(targetWord);
  }

  void onLetterTap(int index) {
    if (isLoading || isChecking) return;
    if (index < 0 || index >= scrambledLetters.length) return;
    if (scrambledLetters[index].isEmpty) return;
    if (selectedLetters.length >= targetWord.length) return;

    setState(() {
      selectedLetters.add(scrambledLetters[index]);
      scrambledLetters[index] = "";
    });
  }

  void removeLastLetter() {
    if (isLoading || isChecking) return;
    if (selectedLetters.isEmpty) return;

    setState(() {
      final lastLetter = selectedLetters.removeLast();
      final emptyIndex = scrambledLetters.indexOf("");

      if (emptyIndex != -1) {
        scrambledLetters[emptyIndex] = lastLetter;
      }
    });
  }

  void resetWord() {
    if (isLoading || isChecking) return;
    if (targetWord.isEmpty) return;

    setState(() {
      selectedLetters.clear();
      scrambledLetters = _buildScrambledLetters(targetWord);
    });
  }

  Future<void> checkAnswer() async {
    if (targetWord.isEmpty || isChecking || isLoading) return;

    final userAnswer = selectedLetters.join();
    final correctAnswer = targetWord.replaceAll(' ', '');

    if (userAnswer.length != correctAnswer.length) {
      await _showSimpleDialog(
        title: "Complete the word first",
        message: "Arrange all letters before checking.",
        icon: Icons.edit_rounded,
        iconColor: primaryPurple,
      );
      return;
    }

    setState(() {
      isChecking = true;
    });

    if (userAnswer == correctAnswer) {
      stars++;
      correctWithoutHelp++;

      await _showStarDialog();
      await _goToNextWordOrFinishRound();
    } else {
      attemptsForCurrentWord++;

      if (attemptsForCurrentWord >= maxAttemptsPerWord) {
        await _showSimpleDialog(
          title: "Good try!",
          message: "The correct answer is: $targetWord",
          icon: Icons.lightbulb_rounded,
          iconColor: Colors.amber,
        );

        await _goToNextWordOrFinishRound();
      } else {
        await _showSimpleDialog(
          title: "Try again",
          message:
              "You have ${maxAttemptsPerWord - attemptsForCurrentWord} attempt(s) left.",
          icon: Icons.refresh_rounded,
          iconColor: primaryPurple,
        );

        if (!mounted) return;
        setState(() {
          selectedLetters.clear();
          scrambledLetters = _buildScrambledLetters(targetWord);
          isChecking = false;
        });
      }
    }
  }

  Future<void> _goToNextWordOrFinishRound() async {
    if (!mounted) return;

    if (currentWordIndex < totalWordsPerRound - 1) {
      setState(() {
        currentWordIndex++;
        _loadCurrentWord();
        isChecking = false;
      });
    } else {
      previousRoundWords = roundWords
          .map((item) => item['word'] ?? '')
          .where((word) => word.isNotEmpty)
          .toSet();

      await _finishRound();
    }
  }

  Future<void> _saveLetterScrambleProgress() async {
    final String uid = AuthIdentity.parentUid;

    if (uid.isEmpty || widget.childId.isEmpty) {
      return;
    }

    final DocumentReference<Map<String, dynamic>> childRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('children')
        .doc(widget.childId);

    final String levelKey = 'level_${widget.level}';

    final DocumentSnapshot<Map<String, dynamic>> doc = await childRef.get();
    final Map<String, dynamic>? data = doc.data();

    final Map<String, dynamic> currentProgress = Map<String, dynamic>.from(
      data?['gameProgress'] ?? {},
    );

    final Map<String, dynamic> currentLevelProgress = Map<String, dynamic>.from(
      currentProgress[levelKey] ?? {},
    );

    final Map<String, dynamic> oldLetterScramble = Map<String, dynamic>.from(
      currentLevelProgress['letterScramble'] ?? {},
    );

    final int oldBestStars =
        ((oldLetterScramble['bestStars'] as num?)?.toInt() ?? 0);

    final int oldCompletedCount =
        ((oldLetterScramble['completedCount'] as num?)?.toInt() ?? 0);

    final int newBestStars = stars > oldBestStars ? stars : oldBestStars;

    currentLevelProgress['letterScramble'] = {
      'completed': true,
      'completedCount': oldCompletedCount + 1,
      'stars': stars,
      'bestStars': newBestStars,
      'lastScore': correctWithoutHelp,
      'totalWords': totalWordsPerRound,
      'passedAt': FieldValue.serverTimestamp(),
    };

    currentLevelProgress['updatedAt'] = FieldValue.serverTimestamp();
    currentProgress[levelKey] = currentLevelProgress;

    await childRef.set({
      'gameProgress': currentProgress,
    }, SetOptions(merge: true));
  }

  Future<void> _finishRound() async {
    final passed = correctWithoutHelp >= requiredCorrectToPass;

    if (passed) {
      if (!mounted) return;

      try {
        await _saveLetterScrambleProgress();
      } catch (e) {
        debugPrint("Failed to save Letter Scramble progress: $e");
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text("Could not save your game. Please try again."),
            ),
          );
        }
        return;
      }

      if (!mounted) return;

      final result = await Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => LevelCompletePage(
            stars: stars,
            level: widget.level,
            childId: widget.childId,
          ),
        ),
      );

      if (!mounted) return;

      Navigator.pop(context, result ?? true);
    } else {
      await _showSimpleDialog(
        title: "Try again",

        message:
            "You earned $stars/3 stars. You need at least 2 stars to complete this game. Try again!",

        icon: Icons.lock_outline_rounded,
        iconColor: primaryPurple,
      );

      await loadNewRound();
    }
  }

  List<String> get currentAnswerWords {
    if (targetWord.isEmpty) return [];
    var selectedIndex = 0;
    return targetWord.trim().split(RegExp(r'\s+')).map((word) {
      final display = <String>[];
      for (var i = 0; i < word.length; i++) {
        if (selectedIndex < selectedLetters.length) {
          display.add(selectedLetters[selectedIndex]);
          selectedIndex++;
        } else {
          display.add('_');
        }
      }
      return display.join(' ');
    }).toList();
  }

  Future<void> _showStarDialog() async {
    if (!mounted) return;

    await LexiaPopup.showMessage(
      context: context,
      title: "Awesome!",
      message: "You earned a star",
      icon: Icons.star_rounded,
      iconColor: Colors.amber,
      buttonColor: green,
      buttonText: "Nice!",
      useOpenDyslexic: useOpenDyslexic,
      barrierDismissible: false,
    );
  }

  Future<void> _showSimpleDialog({
    required String title,
    required String message,
    required IconData icon,
    required Color iconColor,
  }) async {
    if (!mounted) return;

    await LexiaPopup.showMessage(
      context: context,
      title: title,
      message: message,
      icon: icon,
      iconColor: iconColor,
      buttonColor: green,
      buttonText: "Got it",
      useOpenDyslexic: useOpenDyslexic,
      barrierDismissible: false,
    );
  }

  @override
  Widget build(BuildContext context) {
    R.init(context);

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
        useOpenDyslexic = userData['useOpenDyslexicFont'] == true;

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
            child: SafeArea(
              child: Column(
                children: [
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: R.adaptivePagePad,
                      vertical: R.adaptiveSpace(10),
                    ),
                    child: _buildHeader(context, useOpenDyslexic),
                  ),

                  Expanded(
                    child: isLoading
                        ? const Center(
                            child: CircularProgressIndicator(
                              color: primaryPurple,
                            ),
                          )
                        : errorMessage != null
                        ? Padding(
                            padding: EdgeInsets.all(R.adaptiveSpace(20)),
                            child: _buildErrorState(useOpenDyslexic),
                          )
                        : Align(
                            alignment: Alignment.topCenter,
                            child: ConstrainedBox(
                              constraints: BoxConstraints(
                                maxWidth: R.adaptiveMaxContentWidth,
                              ),
                              child: SingleChildScrollView(
                                physics: const BouncingScrollPhysics(),
                                padding: EdgeInsets.fromLTRB(
                                  R.adaptivePagePad,
                                  R.adaptiveSpace(14),
                                  R.adaptivePagePad,
                                  R.safeBottom + R.adaptiveSpace(24),
                                ),
                                child: Column(
                                  children: [
                                    _buildProgressHeader(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(14)),
                                    _buildQuestionCard(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(18)),
                                    _buildLetters(),
                                    SizedBox(height: R.adaptiveSpace(18)),
                                    _buildActionButtons(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(16)),
                                    _buildCheckButton(useOpenDyslexic),
                                  ],
                                ),
                              ),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context, bool useOpenDyslexic) {
    return Row(
      children: [
        SizedBox(
          width: R.adaptiveIcon(40),
          child: IconButton(
            onPressed: () => Navigator.pop(context),
            icon: Icon(
              Icons.arrow_back_ios_new_rounded,
              size: R.adaptiveIcon(20),
              color: textDark,
            ),
          ),
        ),
        Expanded(
          child: Center(
            child: Text(
              "Letter Scramble",
              style: AppTypography.getStyle(
                useOpenDyslexic: useOpenDyslexic,
                fontSize: R.adaptiveText(18),
                fontWeight: FontWeight.w500,
                color: textDark,
              ),
            ),
          ),
        ),
        SizedBox(width: R.adaptiveIcon(40)),
      ],
    );
  }

  Widget _buildProgressHeader(bool useOpenDyslexic) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          "Word ${currentWordIndex + 1}/$totalWordsPerRound",
          style: AppTypography.getStyle(
            useOpenDyslexic: useOpenDyslexic,
            fontSize: R.adaptiveText(17),
            fontWeight: FontWeight.w800,
            color: textDark,
          ),
        ),
        Row(
          children: List.generate(3, (index) {
            return Icon(
              index < stars ? Icons.star_rounded : Icons.star_border_rounded,
              color: index < stars ? Colors.amber : textDark.withOpacity(0.25),
              size: R.adaptiveIcon(28),
            );
          }),
        ),
      ],
    );
  }

  Widget _buildErrorState(bool useOpenDyslexic) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            errorMessage!,
            textAlign: TextAlign.center,
            style: AppTypography.getStyle(
              useOpenDyslexic: useOpenDyslexic,
              fontSize: R.adaptiveText(15),
              fontWeight: FontWeight.w600,
              color: Colors.redAccent,
            ),
          ),
          SizedBox(height: R.adaptiveSpace(16)),
          ElevatedButton(
            onPressed: loadNewRound,
            style: ElevatedButton.styleFrom(
              backgroundColor: primaryPurple,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
              ),
            ),
            child: Text(
              "Try Again",
              style: AppTypography.getStyle(
                useOpenDyslexic: useOpenDyslexic,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuestionCard(bool useOpenDyslexic) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(R.adaptiveSpace(16)),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(R.adaptiveRadius(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.035),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        children: [
          _buildRoundedImageFrame(),
          SizedBox(height: R.adaptiveSpace(16)),
          Text(
            "Arrange the letters to form the correct word",
            textAlign: TextAlign.center,
            style: AppTypography.getStyle(
              useOpenDyslexic: useOpenDyslexic,
              fontSize: R.adaptiveText(15.5),
              height: 1.35,
              fontWeight: FontWeight.w700,
              color: textDark,
            ),
          ),
          SizedBox(height: R.adaptiveSpace(8)),
          Text(
            "Attempt ${attemptsForCurrentWord + 1}/$maxAttemptsPerWord",
            style: AppTypography.getStyle(
              useOpenDyslexic: useOpenDyslexic,
              fontSize: R.adaptiveText(12),
              fontWeight: FontWeight.w500,
              color: textDark.withOpacity(0.38),
            ),
          ),
          SizedBox(height: R.adaptiveSpace(16)),
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(
              horizontal: R.adaptiveSpace(10),
              vertical: R.adaptiveSpace(12),
            ),
            decoration: BoxDecoration(
              color: primaryPurple.withOpacity(0.06),
              borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
            ),
            child: Wrap(
              alignment: WrapAlignment.center,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: R.adaptiveSpace(22),
              runSpacing: R.adaptiveSpace(12),
              children: currentAnswerWords
                  .map(
                    (word) => Text(
                      word,
                      textAlign: TextAlign.center,
                      style: GoogleFonts.fredoka(
                        fontSize: R.adaptiveText(22),
                        fontWeight: FontWeight.bold,
                        letterSpacing: R.adaptiveSpace(1.5),
                        color: primaryPurple,
                      ),
                    ),
                  )
                  .toList(),
            ),
          ),
        ],
      ),
    );
  }

  Future<String?> _getImageDownloadUrl({
    required String storagePath,
    required String fallbackUrl,
  }) async {
    try {
      if (storagePath.isNotEmpty) {
        return await FirebaseStorage.instance.ref(storagePath).getDownloadURL();
      }

      if (fallbackUrl.isNotEmpty) {
        return fallbackUrl;
      }

      return null;
    } catch (e) {
      debugPrint("Failed to get image URL: $e");
      return null;
    }
  }

  Widget _buildRoundedImageFrame() {
    return Center(
      child: Container(
        width: R.adaptiveIcon(150),
        height: R.adaptiveIcon(150),
        padding: EdgeInsets.all(R.adaptiveSpace(7)),
        decoration: BoxDecoration(
          color: softCream,
          borderRadius: BorderRadius.circular(R.adaptiveRadius(30)),
          border: Border.all(
            color: primaryPurple.withOpacity(0.08),
            width: 1.5,
          ),
          boxShadow: [
            BoxShadow(
              color: primaryPurple.withOpacity(0.06),
              blurRadius: 16,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(R.adaptiveRadius(24)),
          child: Container(
            color: Colors.white.withOpacity(0.65),
            child: FutureBuilder<String?>(
              key: ValueKey(currentImageStoragePath + currentImageUrl),
              future: currentImageFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(
                    child: CircularProgressIndicator(color: primaryPurple),
                  );
                }

                final imageUrl = snapshot.data;

                if (imageUrl == null || imageUrl.isEmpty) {
                  return _buildImagePlaceholder();
                }

                return Image.network(
                  imageUrl,
                  width: double.infinity,
                  height: double.infinity,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    debugPrint("Failed to display image: $error");
                    return _buildImagePlaceholder();
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildImagePlaceholder() {
    return Center(
      child: Icon(
        Icons.image_rounded,
        size: R.adaptiveIcon(42),
        color: primaryPurple.withOpacity(0.35),
      ),
    );
  }

  Widget _buildLetters() {
    return Wrap(
      spacing: R.adaptiveSpace(10),
      runSpacing: R.adaptiveSpace(10),
      alignment: WrapAlignment.center,
      children: List.generate(scrambledLetters.length, (index) {
        final letter = scrambledLetters[index];

        return GestureDetector(
          onTap: () => onLetterTap(index),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            width: R.adaptiveIcon(44),
            height: R.adaptiveIcon(44),
            decoration: BoxDecoration(
              color: letter.isEmpty
                  ? Colors.white.withOpacity(0.65)
                  : primaryPurple,
              borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
              border: Border.all(
                color: letter.isEmpty
                    ? primaryPurple.withOpacity(0.08)
                    : Colors.transparent,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.035),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Center(
              child: Text(
                letter,
                style: GoogleFonts.fredoka(
                  fontSize: R.adaptiveText(25),
                  fontWeight: FontWeight.bold,
                  color: letter.isEmpty ? Colors.transparent : Colors.white,
                ),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildActionButtons(bool useOpenDyslexic) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: (R.buttonH(52) * R.adaptiveScale),
            child: ElevatedButton.icon(
              onPressed: removeLastLetter,
              icon: Icon(Icons.backspace_outlined, size: R.adaptiveIcon(19)),
              label: Text(
                "Delete",
                style: AppTypography.getStyle(
                  useOpenDyslexic: useOpenDyslexic,
                  fontWeight: FontWeight.w600,
                  fontSize: R.adaptiveText(14),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFFD94B43),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(R.adaptiveRadius(17)),
                  side: BorderSide(color: Colors.black.withOpacity(0.05)),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: R.adaptiveSpace(10)),
        Expanded(
          child: SizedBox(
            height: (R.buttonH(52) * R.adaptiveScale),
            child: ElevatedButton.icon(
              onPressed: resetWord,
              icon: Icon(Icons.refresh_rounded, size: R.adaptiveIcon(19)),
              label: Text(
                "Reset",
                style: AppTypography.getStyle(
                  useOpenDyslexic: useOpenDyslexic,
                  fontWeight: FontWeight.w600,
                  fontSize: R.adaptiveText(14),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: primaryPurple,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(R.adaptiveRadius(17)),
                  side: BorderSide(color: Colors.black.withOpacity(0.05)),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCheckButton(bool useOpenDyslexic) {
    return SizedBox(
      width: double.infinity,
      height: (R.buttonH(58) * R.adaptiveScale),
      child: ElevatedButton(
        onPressed: checkAnswer,
        style: ElevatedButton.styleFrom(
          backgroundColor: green,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(R.adaptiveRadius(20)),
          ),
        ),
        child: Text(
          "Check Answer",
          style: AppTypography.getStyle(
            useOpenDyslexic: useOpenDyslexic,
            fontSize: R.adaptiveText(16),
            fontWeight: FontWeight.w800,
            color: Colors.white,
          ),
        ),
      ),
    );
  }
}
