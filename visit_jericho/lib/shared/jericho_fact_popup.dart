import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'jericho_facts.dart';

class JerichoFactPopup {
  static const String _factIndexKey = 'jericho_fact_index';

  // يمنع ظهور النافذة أكثر من مرة خلال الجلسة نفسها.
  static bool _shownDuringCurrentSession = false;

  static Future<void> show({
    required BuildContext context,
    required bool isArabic,
    bool forceShow = false,
  }) async {
    if (!forceShow && _shownDuringCurrentSession) {
      return;
    }

    if (jerichoFacts.isEmpty) {
      return;
    }

    _shownDuringCurrentSession = true;

    final preferences = await SharedPreferences.getInstance();

    final savedIndex = preferences.getInt(_factIndexKey) ?? 0;
    final currentIndex = savedIndex % jerichoFacts.length;
    final fact = jerichoFacts[currentIndex];

    // في المرة القادمة تظهر المعلومة التالية.
    final nextIndex = (currentIndex + 1) % jerichoFacts.length;
    await preferences.setInt(_factIndexKey, nextIndex);

    if (!context.mounted) {
      return;
    }

    await showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) {
        final theme = Theme.of(dialogContext);
        final colorScheme = theme.colorScheme;

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 24,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(28),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: 430,
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 20, 22, 20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Align(
                    alignment: isArabic
                        ? Alignment.centerLeft
                        : Alignment.centerRight,
                    child: IconButton(
                      tooltip: isArabic ? 'إغلاق' : 'Close',
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                      },
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ),
                  Container(
                    width: 82,
                    height: 82,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Text(
                      fact.emoji,
                      style: const TextStyle(fontSize: 42),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    isArabic ? 'هل تعلم؟' : 'Did You Know?',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w900,
                      color: colorScheme.primary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      fact.category(isArabic),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    fact.fact(isArabic),
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge?.copyWith(
                      height: 1.55,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 22),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: () {
                        Navigator.of(dialogContext).pop();
                      },
                      icon: const Icon(Icons.explore_rounded),
                      label: Text(
                        isArabic
                            ? 'لنبدأ الاستكشاف'
                            : 'Start Exploring',
                      ),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    isArabic
                        ? 'ستظهر لك معلومة جديدة في زيارتك القادمة.'
                        : 'A new fact will appear on your next visit.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.textTheme.bodySmall?.color
                          ?.withValues(alpha: 0.65),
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

  // تستخدم فقط للتجربة؛ تسمح بإظهار النافذة مرة أخرى.
  static void resetSession() {
    _shownDuringCurrentSession = false;
  }
}