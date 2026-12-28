import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/config/api_config.dart';
import '../core/theme/app_theme.dart';

/// Responsive, accessible home-page footer; all links lead somewhere real.
class ProFooter extends StatelessWidget {
  const ProFooter({super.key});

  static final Uri _instagram = Uri.parse('https://www.instagram.com/4everpadel/');
  static final Uri _whatsApp = Uri.parse('https://wa.me/21626073118');
  static final Uri _foreverSoftware = Uri.parse('https://foreversoftware.fr/');

  Future<void> _open(Uri url) async {
    await launchUrl(url, mode: LaunchMode.externalApplication);
  }

  Widget _link(BuildContext context, String text, String route) {
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        onPressed: () => context.go(route),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.muted,
          padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 0),
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        child: Text(text, style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
      ),
    );
  }

  Widget _social(String text, IconData icon, VoidCallback action) {
    return TextButton.icon(
      onPressed: action,
      style: TextButton.styleFrom(
        backgroundColor: AppColors.gold.withValues(alpha: 0.09),
        foregroundColor: AppColors.gold,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        side: BorderSide(color: AppColors.gold.withValues(alpha: 0.30)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      icon: Icon(icon, size: 17, color: AppColors.gold),
      label: Text(text, style: AppTheme.bodyFont(size: 12, color: AppColors.white, weight: FontWeight.w700)),
    );
  }

  Widget _sectionHeading(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        label.toUpperCase(),
        style: AppTheme.bodyFont(size: 11, color: AppColors.gold, weight: FontWeight.w800, letterSpacing: 1.6),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient:  LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.adaptive(const Color(0xFF0A2855), const Color(0xFFFFFFFF)), AppColors.cardDark, AppColors.adaptive(const Color(0xFF06162E), const Color(0xFFF5F5F7))],
        ),
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppColors.line),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final compact = box.maxWidth < 620;
          final columns = box.maxWidth >= 1050 ? 4 : (box.maxWidth >= 620 ? 2 : 1);
          final gap = 24.0;
          final horizontalPadding = compact ? 20.0 : 32.0;
          final inner = box.maxWidth - horizontalPadding * 2;
          final itemWidth = (inner - (columns - 1) * gap) / columns;

          return Padding(
            padding: EdgeInsets.fromLTRB(horizontalPadding, 34, horizontalPadding, 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: gap,
                  runSpacing: 28,
                  children: [
                    SizedBox(
                      width: itemWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Image.asset('assets/images/logo.png', height: 50, width: 50, fit: BoxFit.contain),
                              const SizedBox(width: 10),
                              Flexible(child: Text('4EVER PADEL', style: AppTheme.displayFont(size: 28, color: AppColors.white))),
                            ],
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'Le padel, l’énergie et la communauté. Votre prochain match commence ici.',
                            style: AppTheme.bodyFont(size: 13, color: AppColors.muted, height: 1.65),
                          ),
                          const SizedBox(height: 18),
                          const PadelTag('PLAY FOREVER'),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeading('Explorer'),
                          _link(context, 'Accueil', '/'),
                          _link(context, 'Réserver un terrain', '/reserver'),
                          _link(context, 'Boutique', '/boutique'),
                          _link(context, 'Mon espace', '/compte'),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => _open(ApiConfig.privacyPolicyUri),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.muted,
                                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 0),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('Politique de confidentialité ↗',
                                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
                            ),
                          ),
                          Align(
                            alignment: Alignment.centerLeft,
                            child: TextButton(
                              onPressed: () => _open(ApiConfig.accountDeletionUri),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.muted,
                                padding: const EdgeInsets.symmetric(vertical: 7, horizontal: 0),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: Text('Suppression de compte ↗',
                                  style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeading('Le club'),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                               Icon(Icons.location_on_outlined, size: 19, color: AppColors.gold),
                              const SizedBox(width: 8),
                              Expanded(child: Text('Sfax, Tunisie', style: AppTheme.bodyFont(size: 13, color: AppColors.muted))),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                               Icon(Icons.sports_tennis_outlined, size: 19, color: AppColors.gold),
                              const SizedBox(width: 8),
                              Expanded(child: Text('4 terrains · Matchs de 1h30', style: AppTheme.bodyFont(size: 13, color: AppColors.muted))),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                               Icon(Icons.phone_outlined, size: 19, color: AppColors.gold),
                              const SizedBox(width: 8),
                              Expanded(child: Text('+216 26 073 118', style: AppTheme.bodyFont(size: 13, color: AppColors.muted))),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: itemWidth,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _sectionHeading('Restons connectés'),
                          Text('Une question ? Écrivez-nous et rejoignez la communauté.', style: AppTheme.bodyFont(size: 13, color: AppColors.muted)),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _social('Instagram', Icons.camera_alt_outlined, () => _open(_instagram)),
                              _social('WhatsApp', Icons.chat_bubble_outline, () => _open(_whatsApp)),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 30),
                Container(height: 1, color: AppColors.line),
                const SizedBox(height: 16),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 16,
                  runSpacing: 10,
                  children: [
                    Text('© ${DateTime.now().year} 4EVER PADEL. Tous droits réservés.',
                        style: AppTheme.bodyFont(size: 11, color: AppColors.muted)),
                    TextButton(
                      onPressed: () => _open(_foreverSoftware),
                      style: TextButton.styleFrom(padding: EdgeInsets.zero, minimumSize: Size.zero),
                      child: Text('Créé avec passion par FOREVER SOFTWARE ↗',
                          style: AppTheme.bodyFont(size: 11, color: AppColors.gold, weight: FontWeight.w800)),
                    ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
