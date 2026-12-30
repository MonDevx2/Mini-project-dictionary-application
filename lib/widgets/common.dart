import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/tts.dart';
import '../screens/word_detail_page.dart';

/// Opens the detail page for [word].
Future<void> openWord(BuildContext context, String word) {
  return Navigator.of(context).push(
    MaterialPageRoute(builder: (_) => WordDetailPage(word: word)),
  );
}

void showToast(BuildContext context, String message,
    {String? actionLabel, VoidCallback? onAction}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(message),
    duration: const Duration(seconds: 3),
    action: actionLabel == null
        ? null
        : SnackBarAction(label: actionLabel, onPressed: onAction ?? () {}),
  ));
}

/// Speaker button that shows a stop icon while its text is being spoken.
class SpeakButton extends StatelessWidget {
  const SpeakButton(this.text, {super.key, this.tooltip, this.filled = false});
  final String text;
  final String? tooltip;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final rate = AppScope.of(context).speechRate;
    return ValueListenableBuilder<String?>(
      valueListenable: Tts.instance.speaking,
      builder: (context, speaking, _) {
        final active = speaking == text;
        final icon =
            Icon(active ? Icons.stop_rounded : Icons.volume_up_rounded);
        void onPressed() =>
            active ? Tts.instance.stop() : Tts.instance.speak(text, rate: rate);
        return filled
            ? IconButton.filledTonal(
                tooltip: tooltip, icon: icon, onPressed: onPressed)
            : IconButton(tooltip: tooltip, icon: icon, onPressed: onPressed);
      },
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState(
      {super.key, required this.icon, required this.title, this.subtitle});
  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: 48, color: scheme.primary),
            ),
            const SizedBox(height: 20),
            Text(title,
                textAlign: TextAlign.center,
                style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600)),
            if (subtitle != null) ...[
              const SizedBox(height: 6),
              Text(subtitle!,
                  textAlign: TextAlign.center,
                  style: text.bodyMedium
                      ?.copyWith(color: scheme.onSurfaceVariant)),
            ],
          ],
        ),
      ),
    );
  }
}

/// Small pill showing a part of speech or language tag.
class TagPill extends StatelessWidget {
  const TagPill(this.label, {super.key, this.color});
  final String label;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = color ?? scheme.secondary;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(label,
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: c, fontWeight: FontWeight.w600)),
    );
  }
}

/// Human readable part of speech.
String posLabel(String pos, bool thai) {
  const en = {
    'N': 'noun',
    'V': 'verb',
    'VT': 'verb (t.)',
    'VI': 'verb (i.)',
    'ADJ': 'adjective',
    'ADV': 'adverb',
    'PREP': 'preposition',
    'PRON': 'pronoun',
    'CONJ': 'conjunction',
    'INT': 'interjection',
    'DET': 'determiner',
    'AUX': 'auxiliary',
    'ABBR': 'abbreviation',
    'IDM': 'idiom',
    'PHRV': 'phrasal verb',
    'CLAS': 'classifier',
  };
  const th = {
    'N': 'คำนาม',
    'V': 'คำกริยา',
    'VT': 'กริยา (มีกรรม)',
    'VI': 'กริยา (ไม่มีกรรม)',
    'ADJ': 'คำคุณศัพท์',
    'ADV': 'คำวิเศษณ์',
    'PREP': 'คำบุพบท',
    'PRON': 'คำสรรพนาม',
    'CONJ': 'คำสันธาน',
    'INT': 'คำอุทาน',
    'DET': 'คำนำหน้านาม',
    'AUX': 'กริยานุเคราะห์',
    'ABBR': 'คำย่อ',
    'IDM': 'สำนวน',
    'PHRV': 'กริยาวลี',
    'CLAS': 'ลักษณนาม',
  };
  return (thai ? th : en)[pos] ?? pos;
}
