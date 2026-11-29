import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

import 'responsive_helper.dart';
import 'app_typography.dart';

/// Displays OCR text and highlights Medium/Hard words using the Python analyzer.
class ScanResultPage extends StatefulWidget {
  final String documentName;
  final String extractedText;
  final Map<String, String> initialDifficulties;
  final bool useOpenDyslexic;
  final ValueChanged<Map<String, String>>? onDifficultiesUpdated;

  const ScanResultPage({
    super.key,
    required this.documentName,
    required this.extractedText,
    this.initialDifficulties = const {},
    this.useOpenDyslexic = false,
    this.onDifficultiesUpdated,
  });

  @override
  State<ScanResultPage> createState() => _ScanResultPageState();
}

class _ScanResultPageState extends State<ScanResultPage> {
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color textDark = Color(0xFF2D3142);
  static const Color ivoryWhite = Color(0xFFFFFDFB);
  static const Color paleBlush = Color(0xFFFFF9F9);
  static const Color softCream = Color(0xFFFFFAF5);
  static const Color mediumHighlight = Color(0xFFFFF176);
  static const Color hardHighlight = Color(0xFFFFB74D);
  static final Uri _analyzerUrl = Uri.parse(
    'https://lexia-word-analyzer-100861482313.me-central1.run.app/analyze',
  );
  static final RegExp _wordPattern = RegExp(r"[A-Za-z]+(?:['’][A-Za-z]+)?");

  final Map<String, String> _difficultyByWord = {};
  bool _isAnalyzing = false;
  int _analyzedCount = 0;
  int _totalUniqueWords = 0;
  int _failedCount = 0;
  final FlutterTts _tts = FlutterTts();
  double _readingFontSize = 15;
  bool _isSpeaking = false;

  Future<void> _setupTts() async {
    _tts.setCompletionHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setCancelHandler(() {
      if (mounted) setState(() => _isSpeaking = false);
    });
    _tts.setErrorHandler((_) {
      if (mounted) setState(() => _isSpeaking = false);
    });
    try {
      await _tts.setLanguage('en-US');
      await _tts.setSpeechRate(0.43);
      await _tts.setPitch(1.0);
    } catch (_) {
      // Keep text available if text-to-speech setup fails.
    }
  }

  Future<void> _toggleSpeech() async {
    if (_isSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _isSpeaking = false);
      return;
    }
    final text = widget.extractedText.trim();
    if (text.isEmpty) return;
    setState(() => _isSpeaking = true);
    try {
      await _tts.speak(text);
    } catch (_) {
      if (mounted) {
        setState(() => _isSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to read text aloud.')),
        );
      }
    }
  }

  @override
  void dispose() {
    _tts.stop();
    super.dispose();
  }

  Map<String, String> _validCachedDifficulties(Map<String, String> cached) {
    final words = _wordPattern
        .allMatches(widget.extractedText)
        .map((match) => match.group(0)!.toLowerCase().replaceAll('’', "'"))
        .toSet();
    final result = <String, String>{};
    cached.forEach((word, difficulty) {
      final key = word.toLowerCase().replaceAll('’', "'");
      final value = difficulty.toLowerCase();
      if (words.contains(key) &&
          (value == 'easy' || value == 'medium' || value == 'hard')) {
        result[key] = value;
      }
    });
    return result;
  }

  @override
  void initState() {
    super.initState();
    _setupTts();
    _difficultyByWord.addAll(
      _validCachedDifficulties(widget.initialDifficulties),
    );
    _analyzeExtractedText();
  }

  @override
  void didUpdateWidget(covariant ScanResultPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.extractedText != widget.extractedText) {
      _tts.stop();
      _isSpeaking = false;
      _difficultyByWord
        ..clear()
        ..addAll(_validCachedDifficulties(widget.initialDifficulties));
      _analyzeExtractedText();
    }
  }

  Future<void> _analyzeExtractedText() async {
    final words = _wordPattern
        .allMatches(widget.extractedText)
        .map((match) => match.group(0)!.toLowerCase().replaceAll('’', "'"))
        .toSet()
        .toList();
    // Only submit words missing a saved result; never redo successful analyses.
    final missingWords = words
        .where((word) => !_difficultyByWord.containsKey(word))
        .toList();
    final requestedText = widget.extractedText;
    setState(() {
      _isAnalyzing = missingWords.isNotEmpty;
      _analyzedCount = 0;
      _totalUniqueWords = missingWords.length;
      _failedCount = 0;
    });

    for (var start = 0; start < missingWords.length; start += 3) {
      final batch = missingWords.skip(start).take(3).toList();
      final results = await Future.wait(batch.map(_analyzeWord));
      if (!mounted || widget.extractedText != requestedText) return;
      setState(() {
        for (var i = 0; i < batch.length; i++) {
          final difficulty = results[i];
          if (difficulty != null) {
            _difficultyByWord[batch[i]] = difficulty;
          } else {
            _failedCount++;
          }
        }
        _analyzedCount += batch.length;
      });
      widget.onDifficultiesUpdated?.call(
        Map<String, String>.from(_difficultyByWord),
      );
    }
    if (mounted && widget.extractedText == requestedText) {
      setState(() => _isAnalyzing = false);
      if (missingWords.isNotEmpty) {
        widget.onDifficultiesUpdated?.call(
          Map<String, String>.from(_difficultyByWord),
        );
      }
    }
  }

  Future<String?> _analyzeWord(String word) async {
    try {
      final response = await http
          .post(
            _analyzerUrl,
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({'word': word}),
          )
          .timeout(const Duration(seconds: 25));
      if (response.statusCode != 200) return null;
      final result = jsonDecode(response.body);
      if (result is! Map<String, dynamic>) return null;
      final difficulty = result['difficulty']?.toString().toLowerCase();
      if (difficulty == 'easy' ||
          difficulty == 'medium' ||
          difficulty == 'hard') {
        return difficulty;
      }
    } catch (_) {
      // Keep OCR text visible even if a request fails.
    }
    return null;
  }

  List<InlineSpan> _highlightedSpans() {
    final text = widget.extractedText;
    final spans = <InlineSpan>[];
    var lastEnd = 0;
    for (final match in _wordPattern.allMatches(text)) {
      if (match.start > lastEnd) {
        spans.add(TextSpan(text: text.substring(lastEnd, match.start)));
      }
      final originalWord = match.group(0)!;
      final key = originalWord.toLowerCase().replaceAll('’', "'");
      final difficulty = _difficultyByWord[key];
      final Color? highlight = difficulty == 'medium'
          ? mediumHighlight
          : difficulty == 'hard'
          ? hardHighlight
          : null;
      if (highlight == null) {
        spans.add(TextSpan(text: originalWord));
      } else {
        spans.add(
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Container(
              margin: EdgeInsets.symmetric(
                horizontal: R.adaptiveSpace(2),
                vertical: R.adaptiveSpace(4),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: R.adaptiveSpace(5),
                vertical: R.adaptiveSpace(3),
              ),
              decoration: BoxDecoration(
                color: highlight,
                borderRadius: BorderRadius.circular(R.adaptiveRadius(9)),
              ),
              child: Text(
                originalWord,
                textDirection: TextDirection.ltr,
                style: AppTypography.getStyle(
                  useOpenDyslexic: widget.useOpenDyslexic,
                  fontSize: R.adaptiveText(_readingFontSize),
                  fontWeight: FontWeight.w600,
                  color: textDark,
                  height: 1.2,
                ),
              ),
            ),
          ),
        );
      }
      lastEnd = match.end;
    }
    if (lastEnd < text.length) {
      spans.add(TextSpan(text: text.substring(lastEnd)));
    }
    return spans;
  }

  @override
  Widget build(BuildContext context) {
    R.init(context);
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: AppBar(
        toolbarHeight: R.isTablet ? 56 * R.adaptiveScale : null,
        leadingWidth: R.isTablet ? 56 * R.adaptiveScale : null,
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(
          color: textDark,
          size: R.isTablet ? R.adaptiveIcon(24) : null,
        ),
        leading: _isAnalyzing ? const SizedBox.shrink() : null,
        title: Text(
          widget.documentName,
          style: GoogleFonts.montserrat(
            fontSize: R.adaptiveText(16),
            fontWeight: FontWeight.w500,
            color: textDark,
          ),
        ),
      ),
      extendBodyBehindAppBar: true,
      body: Stack(
        children: [
          Container(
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
              child: SingleChildScrollView(
                physics: const BouncingScrollPhysics(),
                padding: EdgeInsets.fromLTRB(
                  R.pagePad,
                  R.adaptiveSpace(16),
                  R.pagePad,
                  R.adaptiveSpace(40),
                ),
                child: widget.extractedText.trim().isEmpty
                    ? _emptyState()
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (!_isAnalyzing && _failedCount > 0) ...[
                            TextButton.icon(
                              onPressed: _analyzeExtractedText,
                              icon: const Icon(Icons.refresh),
                              label: Text(
                                '$_failedCount words could not be analyzed. Retry',
                              ),
                            ),
                            SizedBox(height: R.adaptiveSpace(10)),
                          ],
                          Wrap(
                            spacing: R.adaptiveSpace(10),
                            runSpacing: R.adaptiveSpace(8),
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _legendItem('Medium', mediumHighlight),
                                  SizedBox(width: R.adaptiveSpace(16)),
                                  _legendItem('Hard', hardHighlight),
                                ],
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    iconSize: R.isTablet
                                        ? R.adaptiveIcon(24)
                                        : null,
                                    tooltip: 'Decrease text size',
                                    onPressed: _readingFontSize <= 12
                                        ? null
                                        : () => setState(
                                            () => _readingFontSize -= 1,
                                          ),
                                    icon: const Icon(
                                      Icons.text_decrease_rounded,
                                    ),
                                    color: primaryPurple,
                                  ),
                                  IconButton(
                                    iconSize: R.isTablet
                                        ? R.adaptiveIcon(24)
                                        : null,
                                    tooltip: 'Increase text size',
                                    onPressed: _readingFontSize >= 23
                                        ? null
                                        : () => setState(
                                            () => _readingFontSize += 1,
                                          ),
                                    icon: const Icon(
                                      Icons.text_increase_rounded,
                                    ),
                                    color: primaryPurple,
                                  ),
                                  IconButton(
                                    iconSize: R.isTablet
                                        ? R.adaptiveIcon(24)
                                        : null,
                                    tooltip: _isSpeaking
                                        ? 'Stop reading'
                                        : 'Read text aloud',
                                    onPressed: _toggleSpeech,
                                    icon: Icon(
                                      _isSpeaking
                                          ? Icons.stop_circle_rounded
                                          : Icons.volume_up_rounded,
                                    ),
                                    color: primaryPurple,
                                  ),
                                ],
                              ),
                            ],
                          ),
                          SizedBox(height: R.adaptiveSpace(12)),
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(R.adaptiveSpace(18)),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(
                                R.adaptiveRadius(22),
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(0.025),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Text.rich(
                              TextSpan(
                                style: AppTypography.getStyle(
                                  useOpenDyslexic: widget.useOpenDyslexic,
                                  fontSize: R.adaptiveText(_readingFontSize),
                                  height: 2.0,
                                  color: textDark,
                                ).copyWith(wordSpacing: 0),
                                children: _highlightedSpans(),
                              ),
                              textAlign: TextAlign.left,
                              textDirection: TextDirection.ltr,
                              softWrap: true,
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
          if (_isAnalyzing)
            Positioned.fill(
              child: Stack(
                children: [
                  const Positioned.fill(
                    child: ModalBarrier(
                      dismissible: false,
                      color: Colors.black45,
                    ),
                  ),
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: R.adaptiveSpace(25),
                      ),
                      child: Container(
                        width: double.infinity,
                        constraints: BoxConstraints(
                          maxWidth: 420 * R.adaptiveScale,
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: R.adaptiveSpace(24),
                          vertical: R.adaptiveSpace(28),
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(
                            R.adaptiveRadius(24),
                          ),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const CircularProgressIndicator(
                              color: primaryPurple,
                              strokeWidth: 3,
                            ),
                            SizedBox(height: R.adaptiveSpace(20)),
                            Text(
                              'Analyzing text',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.montserrat(
                                fontSize: R.adaptiveText(20),
                                fontWeight: FontWeight.w500,
                                color: textDark,
                              ),
                            ),
                            SizedBox(height: R.adaptiveSpace(8)),
                            Text(
                              'Lexia is checking word difficulty...',
                              textAlign: TextAlign.center,
                              style: GoogleFonts.montserrat(
                                fontSize: R.adaptiveText(12),
                                color: Colors.black45,
                              ),
                            ),
                            SizedBox(height: R.adaptiveSpace(16)),
                            Text(
                              '$_analyzedCount / $_totalUniqueWords words',
                              style: GoogleFonts.montserrat(
                                fontSize: R.adaptiveText(12),
                                color: primaryPurple,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _legendItem(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: R.adaptiveSpace(13),
          height: R.adaptiveSpace(13),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(R.adaptiveRadius(3)),
          ),
        ),
        SizedBox(width: R.adaptiveSpace(6)),
        Text(
          label,
          style: GoogleFonts.montserrat(
            fontSize: R.adaptiveText(12),
            color: textDark,
          ),
        ),
      ],
    );
  }

  Widget _emptyState() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: R.adaptiveSpace(40)),
      alignment: Alignment.center,
      child: Column(
        children: [
          Icon(
            Icons.text_snippet_outlined,
            color: Colors.black26,
            size: R.adaptiveIcon(36),
          ),
          SizedBox(height: R.adaptiveSpace(10)),
          Text(
            'No text was detected in this image',
            style: GoogleFonts.montserrat(
              fontSize: R.adaptiveText(13),
              color: Colors.black38,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
