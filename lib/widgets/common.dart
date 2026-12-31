import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/reminders.dart';
import '../core/strings.dart';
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

/// Large one-line title at the top of a tab; shrinks if there is no room.
class ScreenTitle extends StatelessWidget {
  const ScreenTitle(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text,
            style: const TextStyle(fontSize: 30, fontWeight: FontWeight.w800)),
      );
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

/// List row that can be swiped away, with undo handled by the caller.
class SwipeToDelete extends StatelessWidget {
  const SwipeToDelete(
      {required Key super.key, required this.child, required this.onDelete});
  final Widget child;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Dismissible(
      key: key!,
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 24),
        margin: const EdgeInsets.symmetric(vertical: 2),
        decoration: BoxDecoration(
          color: scheme.errorContainer,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Icon(Icons.delete_outline, color: scheme.onErrorContainer),
      ),
      onDismissed: (_) => onDelete(),
      child: child,
    );
  }
}

/// Turns the daily reminder on if the phone allows it.
Future<void> turnOnReminders(BuildContext context) async {
  final s = S.of(context);
  final app = AppScope.read(context);
  final allowed = await Reminders.instance.allow();
  if (!context.mounted) return;
  if (!allowed) {
    return showToast(context, s.remindBlocked,
        actionLabel: s.openSettings, onAction: Reminders.instance.openSettings);
  }
  app.remind = true;
  showToast(context, s.remindOn(timeOfDay(app.remindAt).format(context)));
}

/// The time that is [minutes] after midnight.
TimeOfDay timeOfDay(int minutes) =>
    TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

/// Asks before deleting a whole list; true when the user agrees.
Future<bool> confirmDelete(BuildContext context, String question) async {
  final s = S.of(context);
  final ok = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      icon: const Icon(Icons.delete_sweep_outlined),
      title: Text(question),
      content: Text(s.cannotUndo),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(s.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(s.delete)),
      ],
    ),
  );
  return ok == true;
}
