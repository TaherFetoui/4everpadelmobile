import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

Future<bool> confirmReservationDeletion(BuildContext context) async =>
    await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.dark,
        constraints: const BoxConstraints(maxWidth: 380),
        title: Text(
          'SUPPRIMER LA RÉSERVATION ?',
          style: AppTheme.displayFont(size: 22),
        ),
        content: Text(
          'Le match et ses lignes de paiement seront supprimés définitivement. '
          'Les jetons utilisés seront restitués; les consommations déjà réglées restent conservées.',
          style: AppTheme.bodyFont(color: AppColors.muted, size: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Retour'),
          ),
          PadelButton(
            label: 'Supprimer',
            icon: Icons.delete_outline_rounded,
            danger: true,
            small: true,
            onPressed: () => Navigator.pop(dialogContext, true),
          ),
        ],
      ),
    ) ==
    true;
