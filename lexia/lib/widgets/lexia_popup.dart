import 'package:flutter/material.dart';

import '../app_typography.dart';
import '../responsive_helper.dart';

class LexiaPopup {
  static const Color textDark = Color(0xFF2D3142);
  static const Color primaryPurple = Color(0xFF6A5ACD);
  static const Color green = Color(0xFF59A685);

  static Future<void> showMessage({
    required BuildContext context,
    required String title,
    required String message,
    IconData? icon,
    String? emoji,
    Color iconColor = primaryPurple,
    Color buttonColor = green,
    String buttonText = "Got it",
    bool barrierDismissible = true,
    bool useOpenDyslexic = false,
    VoidCallback? onDone,
  }) async {
    R.init(context);

    if (!context.mounted) return;

    await showDialog(
      context: context,
      barrierDismissible: barrierDismissible,
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.0)),
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          insetPadding: EdgeInsets.symmetric(
            horizontal: R.adaptiveSpace(28),
            vertical: R.adaptiveSpace(24),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(R.adaptiveRadius(24)),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: (340.0 * R.adaptiveScale)
                  .clamp(0.0, R.adaptiveMaxContentWidth)
                  .toDouble(),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.all(R.adaptiveSpace(22)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: R.adaptiveIcon(60),
                      height: R.adaptiveIcon(60),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF9E6),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: emoji != null
                            ? Text(
                                emoji,
                                style: TextStyle(fontSize: R.adaptiveText(28)),
                              )
                            : Icon(
                                icon ?? Icons.info_outline_rounded,
                                color: iconColor,
                                size: R.adaptiveIcon(32),
                              ),
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(16)),

                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.getStyle(
                        useOpenDyslexic: useOpenDyslexic,
                        fontSize: R.adaptiveText(17),
                        fontWeight: FontWeight.w600,
                        color: textDark,
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(8)),

                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: AppTypography.getStyle(
                        useOpenDyslexic: useOpenDyslexic,
                        fontSize: R.adaptiveText(12),
                        fontWeight: FontWeight.w400,
                        color: Colors.black45,
                        height: 1.35,
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(22)),

                    SizedBox(
                      width: double.infinity,
                      height: R.buttonH(48) * R.adaptiveScale,
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          onDone?.call();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: buttonColor,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              R.adaptiveRadius(14),
                            ),
                          ),
                        ),
                        child: Text(
                          buttonText,
                          style: AppTypography.getStyle(
                            useOpenDyslexic: useOpenDyslexic,
                            fontSize: R.adaptiveText(13),
                            fontWeight: FontWeight.w600,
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
        ),
      ),
    );
  }

  static Future<bool> showConfirm({
    required BuildContext context,
    required String title,
    required String message,
    String cancelText = "Cancel",
    String confirmText = "Confirm",
    Color confirmColor = primaryPurple,
    IconData icon = Icons.help_outline_rounded,
    Color iconColor = primaryPurple,
    bool useOpenDyslexic = false,
  }) async {
    R.init(context);

    if (!context.mounted) return false;

    final result = await showDialog<bool>(
      context: context,
      builder: (context) => MediaQuery(
        data: MediaQuery.of(
          context,
        ).copyWith(textScaler: const TextScaler.linear(1.0)),
        child: Dialog(
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.white,
          insetPadding: EdgeInsets.symmetric(
            horizontal: R.adaptiveSpace(28),
            vertical: R.adaptiveSpace(24),
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(R.adaptiveRadius(24)),
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: (340.0 * R.adaptiveScale)
                  .clamp(0.0, R.adaptiveMaxContentWidth)
                  .toDouble(),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Padding(
                padding: EdgeInsets.all(R.adaptiveSpace(22)),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: R.adaptiveIcon(60),
                      height: R.adaptiveIcon(60),
                      decoration: const BoxDecoration(
                        color: Color(0xFFFFF9E6),
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          icon,
                          color: iconColor,
                          size: R.adaptiveIcon(32),
                        ),
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(16)),

                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppTypography.getStyle(
                        useOpenDyslexic: useOpenDyslexic,
                        fontSize: R.adaptiveText(17),
                        fontWeight: FontWeight.w600,
                        color: textDark,
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(8)),

                    Text(
                      message,
                      textAlign: TextAlign.center,
                      style: AppTypography.getStyle(
                        useOpenDyslexic: useOpenDyslexic,
                        fontSize: R.adaptiveText(12),
                        fontWeight: FontWeight.w400,
                        color: Colors.black45,
                        height: 1.35,
                      ),
                    ),

                    SizedBox(height: R.adaptiveSpace(22)),

                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: Text(
                              cancelText,
                              style: AppTypography.getStyle(
                                useOpenDyslexic: useOpenDyslexic,
                                fontSize: R.adaptiveText(12),
                                fontWeight: FontWeight.w500,
                                color: Colors.black38,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(width: R.adaptiveSpace(10)),

                        Expanded(
                          child: SizedBox(
                            height: R.buttonH(46) * R.adaptiveScale,
                            child: ElevatedButton(
                              onPressed: () => Navigator.pop(context, true),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: confirmColor,
                                foregroundColor: Colors.white,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    R.adaptiveRadius(14),
                                  ),
                                ),
                              ),
                              child: Text(
                                confirmText,
                                style: AppTypography.getStyle(
                                  useOpenDyslexic: useOpenDyslexic,
                                  fontSize: R.adaptiveText(12),
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );

    return result == true;
  }
}
