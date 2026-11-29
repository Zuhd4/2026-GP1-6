import 'auth_identity.dart';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';

import 'app_typography.dart';
import 'level_complete_page.dart';
import 'responsive_helper.dart';
import 'widgets/lexia_popup.dart';

class ListenAndSpellPage extends StatefulWidget {
  final int level;
  final String childId;

  const ListenAndSpellPage({
    super.key,
    required this.level,
    required this.childId,
  });

  @override
  State<ListenAndSpellPage> createState() => _ListenAndSpellPageState();
}

class _ListenAndSpellPageState extends State<ListenAndSpellPage> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FlutterTts _flutterTts = FlutterTts();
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
  Set<String> usedWordsInSession = {};

  int currentWordIndex = 0;
  int attemptsForCurrentWord = 0;
  int stars = 0;
  int correctWithoutHelp = 0;

  String targetWord = "";
  List<String> selectedLetters = [];

  bool isLoading = true;
  bool isChecking = false;
  bool isSpeaking = false;
  bool useOpenDyslexic = false;
  String? errorMessage;

  @override
  void initState() {
    super.initState();
    _initTts();
    loadNewRound();
  }

  Future<void> _initTts() async {
    try {
      await _flutterTts.awaitSpeakCompletion(true);
      await _flutterTts.setQueueMode(0);

      try {
        final engines = await _flutterTts.getEngines;
        if (engines is List && engines.contains("com.google.android.tts")) {
          await _flutterTts.setEngine("com.google.android.tts");
        }
      } catch (e) {
        debugPrint("Google TTS engine is unavailable: $e");
      }

      await _flutterTts.setLanguage("en-US");
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      final voices = await _flutterTts.getVoices;
      if (voices is List) {
        final englishVoices = voices.whereType<Map>().where((voice) {
          final locale = (voice["locale"] ?? "")
              .toString()
              .replaceAll("_", "-")
              .toLowerCase();
          return locale == "en-us" || locale.startsWith("en-us-");
        }).toList();

        Map? selectedVoice;

        for (final voice in englishVoices) {
          final name = (voice["name"] ?? "").toString().toLowerCase();
          final networkRequired =
              voice["network_required"] == true ||
              voice["networkRequired"] == true;

          if (!networkRequired &&
              !name.contains("low") &&
              !name.contains("compact")) {
            selectedVoice = voice;
            break;
          }
        }

        selectedVoice ??= englishVoices.isNotEmpty ? englishVoices.first : null;

        if (selectedVoice != null) {
          await _flutterTts.setVoice({
            "name": selectedVoice["name"],
            "locale": selectedVoice["locale"],
          });
        }
      }

      _flutterTts.setStartHandler(() {
        if (mounted) {
          setState(() => isSpeaking = true);
        }
      });

      void finishSpeaking() {
        if (mounted) {
          setState(() => isSpeaking = false);
        }
      }

      _flutterTts.setCompletionHandler(finishSpeaking);
      _flutterTts.setCancelHandler(finishSpeaking);
      _flutterTts.setErrorHandler((message) {
        debugPrint("TTS error: $message");
        finishSpeaking();
      });
    } catch (e) {
      debugPrint("TTS initialization error: $e");
    }
  }

  @override
  void dispose() {
    _flutterTts.stop();
    super.dispose();
  }

  Future<List<Map<String, String>>> _fetchRoundWords() async {
    const collectionName = 'vocabulary_test';
    final randomValue = _random.nextDouble();

    QuerySnapshot<Map<String, dynamic>> snapshot = await _firestore
        .collection(collectionName)
        .where('status', isEqualTo: 'done')
        .where('validation_status', isEqualTo: 'done')
        .where('is_safe', isEqualTo: true)
        .where('is_educational', isEqualTo: true)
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
          .where('is_safe', isEqualTo: true)
          .where('is_educational', isEqualTo: true)
          .where('level', isEqualTo: widget.level)
          .orderBy('shuffle_key')
          .limit(30)
          .get();
    }

    final allFetchedDocs = snapshot.docs
        .map((doc) {
          final data = doc.data();
          final word = (data['word'] ?? '').toString().trim().toLowerCase();
          return {'word': word};
        })
        .where((item) => (item['word'] ?? '').isNotEmpty)
        .toList();

    final unusedWords = allFetchedDocs
        .where((item) => !usedWordsInSession.contains(item['word']))
        .toList();

    List<Map<String, String>> selected = [];

    if (unusedWords.length >= totalWordsPerRound) {
      unusedWords.shuffle();
      selected = unusedWords.take(totalWordsPerRound).toList();
    } else {
      selected.addAll(unusedWords);
      final reused =
          allFetchedDocs
              .where((item) => usedWordsInSession.contains(item['word']))
              .toList()
            ..shuffle();

      for (var w in reused) {
        if (selected.length >= totalWordsPerRound) break;
        selected.add(w);
      }
    }

    return selected;
  }

  Future<void> loadNewRound() async {
    if (!mounted) return;

    setState(() {
      isLoading = true;
      isChecking = false;
      errorMessage = null;

      roundWords.clear();
      usedWordsInSession.clear();
      currentWordIndex = 0;
      attemptsForCurrentWord = 0;
      stars = 0;
      correctWithoutHelp = 0;

      targetWord = "";
      selectedLetters.clear();
    });

    try {
      final fetchedWords = await _fetchRoundWords();

      if (fetchedWords.length < totalWordsPerRound) {
        if (!mounted) return;
        setState(() {
          errorMessage = "Not enough words found for this level.";
          isLoading = false;
        });
        return;
      }

      if (!mounted) return;

      for (var item in fetchedWords) {
        if (item['word'] != null) {
          usedWordsInSession.add(item['word']!);
        }
      }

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
    attemptsForCurrentWord = 0;
    selectedLetters = [];
  }

  Future<void> _speakWord({required bool slow}) async {
    if (targetWord.isEmpty || isSpeaking) return;

    try {
      await _flutterTts.stop();
      await _flutterTts.setVolume(1.0);
      await _flutterTts.setPitch(1.0);

      if (slow) {
        await _flutterTts.setSpeechRate(0.15);
      } else {
        await _flutterTts.setSpeechRate(0.40);
      }

      await _flutterTts.speak(targetWord, focus: true);
    } catch (e) {
      debugPrint("TTS error for '$targetWord': $e");

      if (mounted) {
        setState(() {
          isSpeaking = false;
        });
      }
    }
  }

  void _onKeyTap(String letter) {
    if (isLoading || isChecking) return;
    if (selectedLetters.length >=
        targetWord.replaceAll(RegExp(r'\s+'), '').length)
      return;

    setState(() {
      selectedLetters.add(letter);
    });
  }

  void _removeLastLetter() {
    if (isLoading || isChecking || selectedLetters.isEmpty) return;
    setState(() {
      selectedLetters.removeLast();
    });
  }

  void _resetWord() {
    if (isLoading || isChecking) return;
    setState(() {
      selectedLetters.clear();
    });
  }

  Future<void> _checkAnswer() async {
    if (targetWord.isEmpty || isChecking || isLoading) return;

    final userAnswer = selectedLetters.join().toLowerCase();
    final correctAnswer = targetWord.replaceAll(' ', '').toLowerCase();

    if (userAnswer.length != correctAnswer.length) {
      await _showSimpleDialog(
        title: "Arrange all letters",
        message:
            "Arrange all letters to form the correct word before checking.",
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
          message: "The correct spelling is: '${targetWord.toUpperCase()}'",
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
      await _finishRound();
    }
  }

  Future<void> _saveListenAndSpellProgress() async {
    final String uid = AuthIdentity.parentUid;
    if (uid.isEmpty || widget.childId.isEmpty) return;

    final childRef = _firestore
        .collection('users')
        .doc(uid)
        .collection('children')
        .doc(widget.childId);

    final String levelKey = 'level_${widget.level}';
    final doc = await childRef.get();
    final data = doc.data();

    final Map<String, dynamic> currentProgress = Map<String, dynamic>.from(
      data?['gameProgress'] ?? {},
    );

    final Map<String, dynamic> currentLevelProgress = Map<String, dynamic>.from(
      currentProgress[levelKey] ?? {},
    );

    final Map<String, dynamic> oldGame = Map<String, dynamic>.from(
      currentLevelProgress['listenAndSpell'] ?? {},
    );

    final int oldBestStars = ((oldGame['bestStars'] as num?)?.toInt() ?? 0);
    final int oldCompletedCount =
        ((oldGame['completedCount'] as num?)?.toInt() ?? 0);
    final int newBestStars = stars > oldBestStars ? stars : oldBestStars;

    currentLevelProgress['listenAndSpell'] = {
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
        await _saveListenAndSpellProgress();
      } catch (e) {
        debugPrint("Failed to save progress: $e");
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
            "You earned $stars/3 stars. You need at least 2 stars to complete the game.",

        icon: Icons.lock_outline_rounded,
        iconColor: primaryPurple,
      );

      await loadNewRound();
    }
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

  List<String> get currentAnswerWords {
    if (targetWord.trim().isEmpty) return [];
    var selectedIndex = 0;
    return targetWord.trim().split(RegExp(r'\s+')).map((word) {
      final letters = <String>[];
      for (var i = 0; i < word.length; i++) {
        if (selectedIndex < selectedLetters.length) {
          letters.add(selectedLetters[selectedIndex].toUpperCase());
          selectedIndex++;
        } else {
          letters.add('_');
        }
      }
      return letters.join(' ');
    }).toList();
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
                        ? _buildErrorState(useOpenDyslexic)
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
                                  R.adaptiveSpace(10),
                                  R.adaptivePagePad,
                                  R.safeBottom + R.adaptiveSpace(24),
                                ),
                                child: Column(
                                  children: [
                                    _buildProgressHeader(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(14)),
                                    _buildAudioCard(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(18)),
                                    _buildSpellingDisplay(),
                                    SizedBox(height: R.adaptiveSpace(18)),
                                    _buildKeyboard(),
                                    SizedBox(height: R.adaptiveSpace(16)),
                                    _buildActionButtons(useOpenDyslexic),
                                    SizedBox(height: R.adaptiveSpace(14)),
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
              "Listen and Spell",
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

  Widget _buildAudioCard(bool useOpenDyslexic) {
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
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: isSpeaking ? null : () => _speakWord(slow: false),
                child: Container(
                  width: R.adaptiveIcon(72),
                  height: R.adaptiveIcon(72),
                  decoration: BoxDecoration(
                    color: isSpeaking
                        ? primaryPurple.withOpacity(0.55)
                        : primaryPurple,
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primaryPurple.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    isSpeaking
                        ? Icons.graphic_eq_rounded
                        : Icons.volume_up_rounded,
                    color: Colors.white,
                    size: R.adaptiveIcon(36),
                  ),
                ),
              ),
              SizedBox(width: R.adaptiveSpace(16)),
              GestureDetector(
                onTap: isSpeaking ? null : () => _speakWord(slow: true),
                child: Container(
                  width: R.adaptiveIcon(56),
                  height: R.adaptiveIcon(56),
                  decoration: BoxDecoration(
                    color: primaryPurple.withOpacity(0.12),
                    shape: BoxShape.circle,
                  ),
                  child: Center(
                    child: Text(
                      '🐢',
                      style: TextStyle(fontSize: R.adaptiveIcon(31)),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: R.adaptiveSpace(12)),
          Text(
            "Tap to listen to the word",
            style: AppTypography.getStyle(
              useOpenDyslexic: useOpenDyslexic,
              fontSize: R.adaptiveText(13),
              fontWeight: FontWeight.w600,
              color: textDark.withOpacity(0.6),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSpellingDisplay() {
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: R.adaptiveSpace(16),
        vertical: R.adaptiveSpace(14),
      ),
      decoration: BoxDecoration(
        color: primaryPurple.withOpacity(0.06),
        borderRadius: BorderRadius.circular(R.adaptiveRadius(20)),
      ),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: R.adaptiveSpace(24),
        runSpacing: R.adaptiveSpace(12),
        children: currentAnswerWords
            .map(
              (word) => Text(
                word,
                textAlign: TextAlign.center,
                style: GoogleFonts.fredoka(
                  fontSize: R.adaptiveText(22),
                  fontWeight: FontWeight.bold,
                  letterSpacing: R.adaptiveSpace(2),
                  color: primaryPurple,
                ),
              ),
            )
            .toList(),
      ),
    );
  }

  Widget _buildKeyboard() {
    const letters = [
      'a',
      'b',
      'c',
      'd',
      'e',
      'f',
      'g',
      'h',
      'i',
      'j',
      'k',
      'l',
      'm',
      'n',
      'o',
      'p',
      'q',
      'r',
      's',
      't',
      'u',
      'v',
      'w',
      'x',
      'y',
      'z',
    ];
    const rowColors = [
      Color(0xFFFFE3E3), // soft pink
      Color(0xFFFFE9C8), // soft peach
      Color(0xFFDDF3E4), // soft mint
      Color(0xFFDFE9FF), // soft blue
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        const lettersPerRow = 7;
        final spacing = R.adaptiveSpace(6);
        final keySize = min(
          R.adaptiveIcon(48),
          (constraints.maxWidth - spacing * (lettersPerRow - 1)) /
              lettersPerRow,
        );

        return Column(
          children: List.generate((letters.length / lettersPerRow).ceil(), (
            rowIndex,
          ) {
            final start = rowIndex * lettersPerRow;
            final rowLetters = letters.skip(start).take(lettersPerRow).toList();

            return Padding(
              padding: EdgeInsets.only(
                bottom: rowIndex == 3 ? 0 : R.adaptiveSpace(8),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: rowLetters.map((letter) {
                  return Padding(
                    padding: EdgeInsets.symmetric(horizontal: spacing / 2),
                    child: GestureDetector(
                      onTap: () => _onKeyTap(letter),
                      child: Container(
                        width: keySize - spacing,
                        height: R.adaptiveIcon(50),
                        decoration: BoxDecoration(
                          color: rowColors[rowIndex],
                          borderRadius: BorderRadius.circular(
                            R.adaptiveRadius(12),
                          ),
                          border: Border.all(
                            color: primaryPurple.withOpacity(0.12),
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.035),
                              blurRadius: 5,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            letter.toUpperCase(),
                            style: GoogleFonts.fredoka(
                              fontSize: R.adaptiveText(23),
                              fontWeight: FontWeight.bold,
                              color: textDark,
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
            );
          }),
        );
      },
    );
  }

  Widget _buildActionButtons(bool useOpenDyslexic) {
    return Row(
      children: [
        Expanded(
          child: SizedBox(
            height: (R.buttonH(48) * R.adaptiveScale),
            child: ElevatedButton.icon(
              onPressed: _removeLastLetter,
              icon: Icon(Icons.backspace_outlined, size: R.adaptiveIcon(18)),
              label: Text(
                "Delete",
                style: AppTypography.getStyle(
                  useOpenDyslexic: useOpenDyslexic,
                  fontWeight: FontWeight.w600,
                  fontSize: R.adaptiveText(13),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: const Color(0xFFD94B43),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
                  side: BorderSide(color: Colors.black.withOpacity(0.05)),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: R.adaptiveSpace(12)),
        Expanded(
          child: SizedBox(
            height: (R.buttonH(48) * R.adaptiveScale),
            child: ElevatedButton.icon(
              onPressed: _resetWord,
              icon: Icon(Icons.refresh_rounded, size: R.adaptiveIcon(18)),
              label: Text(
                "Reset",
                style: AppTypography.getStyle(
                  useOpenDyslexic: useOpenDyslexic,
                  fontWeight: FontWeight.w600,
                  fontSize: R.adaptiveText(13),
                ),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: primaryPurple,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(R.adaptiveRadius(16)),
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
      height: (R.buttonH(56) * R.adaptiveScale),
      child: ElevatedButton(
        onPressed: _checkAnswer,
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
}
