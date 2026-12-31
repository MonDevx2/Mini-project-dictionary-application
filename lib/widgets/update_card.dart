import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/strings.dart';
import '../core/updater.dart';

/// Tells about a newer version of the app and installs it. Shows nothing when
/// there is none.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key, this.canHide = false, this.margin});

  /// Whether the user can put it away until the version after this one.
  final bool canHide;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return ListenableBuilder(
      listenable: Updater.instance,
      builder: (context, _) {
        final updater = Updater.instance;
        final release = updater.found;
        if (release == null || (canHide && !updater.worthTelling)) {
          return const SizedBox.shrink();
        }
        final s = S.of(context);
        final scheme = Theme.of(context).colorScheme;
        final progress = updater.progress;
        final (note, action, onPressed) = switch (updater.problem) {
          _ when updater.installing => (
              s.updateInstalling,
              s.update,
              updater.update
            ),
          _ when progress != null => (
              s.updateLoading((progress * 100).floor()),
              s.stop,
              updater.cancel
            ),
          null => (s.updateSize(release.size), s.update, updater.update),
          UpdateProblem.notAllowed => (
              s.updateNotAllowed,
              s.openSettings,
              updater.openSettings
            ),
          UpdateProblem.otherKey => (
              s.updateOtherKey,
              s.updatePage,
              updater.openPage
            ),
          UpdateProblem.download => (
              s.updateNoDownload,
              s.tryAgain,
              updater.update
            ),
          UpdateProblem.cancelled => (
              s.updateCancelled,
              s.tryAgain,
              updater.update
            ),
          UpdateProblem.install => (
              s.updateNoInstall,
              s.updatePage,
              updater.openPage
            ),
        };
        return Padding(
          padding: margin ?? EdgeInsets.zero,
          child: Card(
            margin: EdgeInsets.zero,
            color: scheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 12, 8, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(children: [
                    Icon(Icons.system_update_rounded, color: scheme.onSurface),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(s.updateFound(release.version),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w700)),
                    ),
                    if (canHide && progress == null && !updater.installing)
                      IconButton(
                        tooltip: s.notNow,
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () => app.skippedVersion = release.version,
                      )
                    else
                      const SizedBox(width: 10, height: 48),
                  ]),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Text(note, style: const TextStyle(fontSize: 15)),
                  ),
                  if (progress != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(0, 12, 10, 0),
                      child: LinearProgressIndicator(
                        value: progress,
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: scheme.onSurface,
                        backgroundColor: scheme.surface,
                      ),
                    ),
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48)),
                      onPressed: onPressed,
                      child: Text(action),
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
}
