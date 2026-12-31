import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';

import '../core/app_state.dart';
import '../core/backup.dart';
import '../core/outside.dart';
import '../core/profile_picture.dart';
import '../core/strings.dart';
import '../core/tts.dart';
import '../core/updater.dart';
import '../core/word_widget.dart';
import '../main.dart' show appVersion;
import '../widgets/common.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/update_card.dart';
import 'history_page.dart';
import 'memory_page.dart';

/// The "me" tab: progress, search history and settings.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  Future<void> _confirmReset(BuildContext context, S s, AppState app) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.restart_alt_rounded),
        title: Text(s.resetQ),
        content: Text('${s.resetDataSub}. ${s.cannotUndo}'),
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
    if (ok == true) {
      await app.resetAll();
      await ProfilePicture.instance.remove();
      if (context.mounted) showToast(context, s.allCleared);
    }
  }

  Future<void> _pickTime(BuildContext context, AppState app) async {
    final s = S.of(context);
    final time = await showTimePicker(
      context: context,
      initialTime: timeOfDay(app.remindAt),
      helpText: s.remindTime,
      hourLabelText: s.hour,
      minuteLabelText: s.minute,
      cancelText: s.cancel,
      confirmText: s.ok,
    );
    if (time != null) app.remindAt = time.hour * 60 + time.minute;
  }

  Future<void> _backUp(BuildContext context, S s, AppState app) async {
    if (app.favoriteCount == 0) return showToast(context, s.nothingToBackUp);
    final date =
        MaterialLocalizations.of(context).formatShortDate(AppState.clock());
    final box = context.findRenderObject()! as RenderBox;
    await SharePlus.instance.share(ShareParams(
      text: '${s.backupNote(app.favoriteCount, date)}\n\n'
          '${app.backup().encode()}',
      // An iPad opens the share sheet from here.
      sharePositionOrigin: box.localToGlobal(Offset.zero) & box.size,
    ));
  }

  Future<void> _restore(BuildContext context, S s, AppState app) async {
    final backup = await showDialog<Backup>(
        context: context, builder: (_) => const _RestoreDialog());
    if (backup == null || !context.mounted) return;
    showToast(context, s.restored(app.restore(backup)));
  }

  Future<void> _addWidget(BuildContext context, S s) async {
    final asked = await WordWidget.instance.add();
    if (!asked && context.mounted) showToast(context, s.widgetByHand);
  }

  Future<void> _checkUpdate(BuildContext context, S s) async {
    final updater = Updater.instance;
    final answered = await updater.check();
    if (!context.mounted || updater.found != null) return;
    showToast(context, answered ? s.updateNone : s.updateNoAnswer);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(s.navMe), toolbarHeight: 72),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          const ProgressCard(),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.insights_rounded),
                title: Text(s.memoryTitle),
                subtitle: Text(s.memorySub),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MemoryPage())),
              ),
              ListTile(
                leading: const Icon(Icons.history_rounded),
                title: Text(s.historyTitle),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const HistoryPage())),
              ),
            ]),
          ),
          const SizedBox(height: 12),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.notifications_outlined),
                title: Text(s.remindTitle),
                subtitle: Text(s.remindSub),
                value: app.remind,
                onChanged: (v) =>
                    v ? turnOnReminders(context) : app.remind = false,
              ),
              if (app.remind)
                ListTile(
                  leading: const Icon(Icons.schedule_rounded),
                  title: Text(s.remindTime),
                  trailing: Text(timeOfDay(app.remindAt).format(context),
                      style: const TextStyle(
                          fontSize: 17, fontWeight: FontWeight.w700)),
                  onTap: () => _pickTime(context, app),
                ),
            ]),
          ),
          if (Outside.isHere) ...[
            const SizedBox(height: 12),
            Card(
              clipBehavior: Clip.antiAlias,
              child: Column(children: [
                ListTile(
                  leading: const Icon(Icons.widgets_outlined),
                  title: Text(s.widgetTitle),
                  subtitle: Text(s.widgetSub),
                  trailing: const Icon(Icons.add_rounded),
                  onTap: () => _addWidget(context, s),
                ),
                ListTile(
                  leading: const Icon(Icons.translate_rounded),
                  title: Text(s.lookUpTitle),
                  subtitle: Text(s.lookUpSub),
                ),
              ]),
            ),
          ],
          _Section(s.appearance),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.theme,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: SegmentedButton<ThemeMode>(
                      segments: [
                        ButtonSegment(
                            value: ThemeMode.system,
                            icon: const Icon(Icons.brightness_auto_outlined),
                            label: Text(s.themeSystem)),
                        ButtonSegment(
                            value: ThemeMode.light,
                            icon: const Icon(Icons.light_mode_outlined),
                            label: Text(s.themeLight)),
                        ButtonSegment(
                            value: ThemeMode.dark,
                            icon: const Icon(Icons.dark_mode_outlined),
                            label: Text(s.themeDark)),
                      ],
                      selected: {app.themeMode},
                      onSelectionChanged: (v) => app.themeMode = v.first,
                    ),
                  ),
                  const SizedBox(height: 20),
                  Text(s.accent,
                      style: const TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      for (final (i, c) in accentColors.indexed)
                        InkResponse(
                          onTap: () => app.accentIndex = i,
                          radius: 26,
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 200),
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: c,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: i == app.accentIndex
                                    ? scheme.onSurface
                                    : Colors.transparent,
                                width: 3,
                              ),
                            ),
                            child: i == app.accentIndex
                                ? const Icon(Icons.check, color: Colors.white)
                                : null,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(children: [
                    Text(s.textSize,
                        style: const TextStyle(fontWeight: FontWeight.w500)),
                    const Spacer(),
                    Text('${(app.textScale * 100).round()}%'),
                  ]),
                  Slider(
                    value: app.textScale,
                    min: AppState.minTextScale,
                    max: AppState.maxTextScale,
                    divisions: 11,
                    onChanged: (v) => app.textScale = v,
                  ),
                ],
              ),
            ),
          ),
          _Section(s.language),
          Card(
            child: RadioGroup<String>(
              groupValue: app.languageCode,
              onChanged: (v) => app.languageCode = v!,
              child: const Column(children: [
                RadioListTile(value: 'th', title: Text('ไทย')),
                RadioListTile(value: 'en', title: Text('English')),
              ]),
            ),
          ),
          _Section(s.speech),
          Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(children: [
                    Expanded(
                        child: Text(s.speechRate,
                            style:
                                const TextStyle(fontWeight: FontWeight.w500))),
                    TextButton.icon(
                      onPressed: () => Tts.instance.speak(
                          s.th ? 'สวัสดีครับ' : 'Hello, how are you?',
                          rate: app.speechRate),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(s.testVoice),
                    ),
                  ]),
                  Row(children: [
                    const Icon(Icons.slow_motion_video_rounded, size: 20),
                    Expanded(
                      child: Slider(
                        value: app.speechRate,
                        min: AppState.minSpeechRate,
                        max: AppState.maxSpeechRate,
                        divisions: 8,
                        label: app.speechRate.toStringAsFixed(1),
                        onChanged: (v) => app.speechRate = v,
                      ),
                    ),
                    const Icon(Icons.speed_rounded, size: 20),
                    const SizedBox(width: 8),
                  ]),
                ],
              ),
            ),
          ),
          _Section(s.data),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              Builder(
                builder: (context) => ListTile(
                  leading: const Icon(Icons.ios_share_rounded),
                  title: Text(s.backUp),
                  subtitle: Text(s.backUpSub),
                  onTap: () => _backUp(context, s, app),
                ),
              ),
              ListTile(
                leading: const Icon(Icons.content_paste_go_rounded),
                title: Text(s.restore),
                subtitle: Text(s.restoreSub),
                onTap: () => _restore(context, s, app),
              ),
              SwitchListTile(
                secondary: const Icon(Icons.history_toggle_off_rounded),
                title: Text(s.saveHistory),
                value: app.keepHistory,
                onChanged: (v) => app.keepHistory = v,
              ),
              ListTile(
                leading: Icon(Icons.restart_alt_rounded, color: scheme.error),
                title: Text(s.resetData, style: TextStyle(color: scheme.error)),
                subtitle: Text(s.resetDataSub),
                onTap: () => _confirmReset(context, s, app),
              ),
            ]),
          ),
          _Section(s.about),
          const UpdateCard(margin: EdgeInsets.only(bottom: 12)),
          Card(
            clipBehavior: Clip.antiAlias,
            child: Column(children: [
              ListTile(
                leading: const Icon(Icons.info_outline_rounded),
                title: Text(s.version),
                trailing: Text(appVersion),
              ),
              if (Updater.supported) ...[
                ListTile(
                  leading: const Icon(Icons.system_update_rounded),
                  title: Text(s.updateCheck),
                  onTap: () => _checkUpdate(context, s),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.autorenew_rounded),
                  title: Text(s.updateAuto),
                  subtitle: Text(s.updateAutoSub),
                  value: app.checkUpdates,
                  onChanged: (v) => app.checkUpdates = v,
                ),
              ],
              ListTile(
                leading: const Icon(Icons.menu_book_outlined),
                title: Text(s.dataSource),
              ),
              ListTile(
                leading: const Icon(Icons.gavel_rounded),
                title: Text(s.licences),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => showLicensePage(
                    context: context,
                    applicationName: s.appName,
                    applicationVersion: appVersion),
              ),
            ]),
          ),
        ],
      ),
    );
  }
}

/// Takes a backup from the clipboard.
class _RestoreDialog extends StatefulWidget {
  const _RestoreDialog();

  @override
  State<_RestoreDialog> createState() => _RestoreDialogState();
}

class _RestoreDialogState extends State<_RestoreDialog> {
  bool _failed = false;

  Future<void> _paste() async {
    final text = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
    final backup = Backup.decode(text ?? '');
    if (!mounted) return;
    if (backup == null) return setState(() => _failed = true);
    Navigator.pop(context, backup);
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return AlertDialog(
      scrollable: true,
      icon: const Icon(Icons.content_paste_go_rounded),
      title: Text(s.restore),
      content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(s.restoreHow),
            if (_failed) ...[
              const SizedBox(height: 12),
              Text(s.noBackup,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ],
          ]),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context), child: Text(s.cancel)),
        FilledButton(onPressed: _paste, child: Text(s.pasteRestore)),
      ],
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title);
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 24, 8, 8),
      child: Text(title,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600)),
    );
  }
}

/// Level, XP and what has been collected so far.
class ProgressCard extends StatelessWidget {
  const ProgressCard({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final app = AppScope.of(context);
    final scheme = Theme.of(context).colorScheme;
    final toNext = AppState.xpPerLevel - app.xp % AppState.xpPerLevel;
    Widget stat(int value, String label) => Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('$value',
                style: const TextStyle(
                    fontSize: 24, height: 1.3, fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(fontSize: 13, color: scheme.onSurfaceVariant)),
          ]),
        );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const ProfileAvatar(),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(s.levelLabel(app.level),
                        style: const TextStyle(
                            fontSize: 22, fontWeight: FontWeight.w800)),
                    Text(s.xpToNext(toNext),
                        style: TextStyle(
                            fontSize: 14, color: scheme.onSurfaceVariant)),
                    const SizedBox(height: 8),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(5),
                      child: LinearProgressIndicator(
                        value: app.levelProgress,
                        minHeight: 10,
                        color: const Color(0xFFF2B21B),
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                  ]),
            ),
          ]),
          const SizedBox(height: 18),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            stat(app.streak, s.statStreak),
            stat(app.favoriteCount, s.statKept),
            stat(app.xp, s.xpLabel),
          ]),
        ]),
      ),
    );
  }
}
