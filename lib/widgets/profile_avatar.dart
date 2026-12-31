import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/profile_picture.dart';
import '../core/strings.dart';
import '../core/theme.dart';
import '../screens/crop_page.dart';

/// The person's picture, or room for one. A tap changes it.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key});

  static const _size = 76.0;

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final scheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<Uint8List?>(
      valueListenable: ProfilePicture.instance,
      builder: (context, picture, _) => Semantics(
        // Apart from the numbers next to it, for who hears the page.
        container: true,
        button: true,
        image: picture != null,
        label: picture == null ? s.addProfilePicture : s.changeProfilePicture,
        child: InkResponse(
          onTap: () => changeProfilePicture(context),
          radius: _size / 2 + 6,
          child: SizedBox.square(
            dimension: _size,
            child: Stack(children: [
              Positioned.fill(
                child: Container(
                  clipBehavior: Clip.antiAlias,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Night.sky, Night.raised],
                    ),
                  ),
                  child: picture == null
                      ? const _Nobody()
                      : Image.memory(picture,
                          fit: BoxFit.cover,
                          gaplessPlayback: true,
                          excludeFromSemantics: true,
                          errorBuilder: (_, __, ___) => const _Nobody()),
                ),
              ),
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Night.star,
                    border: Border.all(
                        color: Theme.of(context).cardTheme.color ??
                            scheme.surfaceContainerLow,
                        width: 3),
                  ),
                  child: const Icon(Icons.photo_camera_rounded,
                      size: 13, color: Night.ink),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}

class _Nobody extends StatelessWidget {
  const _Nobody();

  @override
  Widget build(BuildContext context) =>
      const Icon(Icons.person_rounded, size: 44, color: Night.soft);
}
