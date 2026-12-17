import 'package:flutter/material.dart';

import '../../utils/helpers.dart';

/// Foto de perfil (Storage/Google) ou iniciais do nome.
class UserAvatar extends StatelessWidget {
  final String? photoUrl;
  final String? name;
  final double radius;

  const UserAvatar({super.key, this.photoUrl, this.name, this.radius = 20});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final url = photoUrl;
    return CircleAvatar(
      radius: radius,
      backgroundColor: colors.primaryContainer,
      foregroundImage: url == null || url.isEmpty ? null : NetworkImage(url),
      child: Text(
        initialsOf(name),
        style: TextStyle(
          color: colors.onPrimaryContainer,
          fontSize: radius * 0.8,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}