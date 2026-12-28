import 'package:flutter/material.dart';
import '../core/config/api_config.dart';
import '../core/services/api_client.dart';
import '../core/theme/app_theme.dart';
import '../widgets/portal_shell.dart';

class ShopScreen extends StatefulWidget {
  final AuthState auth;
  const ShopScreen({super.key, required this.auth});

  @override
  State<ShopScreen> createState() => _ShopScreenState();
}

class _ShopScreenState extends State<ShopScreen> {
  List<dynamic> _categories = [];
  List<dynamic> _products = [];
  String _selectedSlug = '';
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load([String slug = '']) async {
    setState(() {
      _loading = true;
      _error = null;
      _selectedSlug = slug;
    });
    try {
      final q = slug.isEmpty ? 'shop.php' : 'shop.php?categorie=$slug';
      final res = await ApiClient.get(q);
      if (!mounted) return;
      setState(() {
        _categories = res['categories'] ?? [];
        _products = res['products'] ?? [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final w = MediaQuery.of(context).size.width;

    return PortalShell(
      auth: widget.auth,
      activeRoute: '/boutique',
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1200),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.end,
                  spacing: 20,
                  runSpacing: 16,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const PadelEyebrow('4EVER PADEL · Boutique'),
                        const SizedBox(height: 14),
                        RichText(
                          text: TextSpan(
                            style: AppTheme.displayFont(size: w >= 700 ? 72 : 48, height: 0.9),
                            children: [
                              const TextSpan(text: 'GEAR '),
                              TextSpan(text: 'UP.', style: AppTheme.displayFont(size: w >= 700 ? 72 : 48, color: AppColors.gold, height: 0.9)),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Découvrez les produits disponibles au club. Contactez-nous ou rendez-vous sur place pour acheter.',
                          style: AppTheme.bodyFont(size: 14.5, color: AppColors.muted),
                        ),
                      ],
                    ),
                    const PadelTag('VENTE SUR PLACE'),
                  ],
                ),
                const SizedBox(height: 26),
                if (_categories.isNotEmpty)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      PadelButton(
                        label: 'Tous les produits',
                        small: true,
                        secondary: _selectedSlug.isNotEmpty,
                        onPressed: () => _load(''),
                      ),
                      ..._categories.map((c) {
                        final slug = (c['slug'] ?? '').toString();
                        return PadelButton(
                          label: '${c['name']} (${c['total_prods']})',
                          small: true,
                          secondary: _selectedSlug != slug,
                          onPressed: () => _load(slug),
                        );
                      }),
                    ],
                  ),
                const SizedBox(height: 28),
                if (_loading)
                   Center(child: Padding(padding: EdgeInsets.all(50), child: CircularProgressIndicator(color: AppColors.gold)))
                else if (_error != null)
                  PadelCard(child: Text(_error!, style: AppTheme.bodyFont(color: AppColors.red)))
                else if (_products.isEmpty)
                  PadelCard(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(28),
                        child: Text('Aucun produit disponible pour le moment.', style: AppTheme.bodyFont(color: AppColors.muted)),
                      ),
                    ),
                  )
                else
                  LayoutBuilder(
                    builder: (context, box) {
                      final count = box.maxWidth >= 980
                          ? 3
                          : (box.maxWidth >= 600 ? 2 : 1);
                      const spacing = 16.0;
                      final cardWidth = (box.maxWidth - (count - 1) * spacing) / count;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final p in _products)
                            SizedBox(
                              width: cardWidth,
                              child: Builder(
                                builder: (_) {
                                  final img = (p['image_path'] ?? '').toString();
                                  final price = double.tryParse('${p['price_tnd'] ?? 0}') ?? 0;
                                  return PadelCard(
                                    padding: const EdgeInsets.all(18),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        if (img.isNotEmpty)
                                          ClipRRect(
                                            borderRadius: BorderRadius.circular(10),
                                            child: Image.network(
                                              ApiConfig.assetUrl(img),
                                              height: 190,
                                              width: double.infinity,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, _, _) => _placeholderImg(),
                                            ),
                                          )
                                        else
                                          _placeholderImg(),
                                        const SizedBox(height: 12),
                                        if ((p['category_name'] ?? '').toString().isNotEmpty) ...[
                                          PadelTag(p['category_name'].toString()),
                                          const SizedBox(height: 8),
                                        ],
                                        Text(
                                          (p['name'] ?? '').toString().toUpperCase(),
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.displayFont(size: 25),
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          (p['description'] ?? '').toString(),
                                          maxLines: 3,
                                          overflow: TextOverflow.ellipsis,
                                          style: AppTheme.bodyFont(size: 13, color: AppColors.muted),
                                        ),
                                        const Divider(height: 16),
                                        Wrap(
                                          alignment: WrapAlignment.spaceBetween,
                                          crossAxisAlignment: WrapCrossAlignment.center,
                                          spacing: 8,
                                          runSpacing: 4,
                                          children: [
                                            Text(
                                              '${price.toStringAsFixed(3)} TND',
                                              style: AppTheme.displayFont(size: 24, color: AppColors.gold),
                                            ),
                                            Text(
                                              'Stock : ${p['stock_quantity']} dispo',
                                              style: AppTheme.bodyFont(size: 12, color: AppColors.muted),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  );
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _placeholderImg() {
    return Container(
      height: 190,
      width: double.infinity,
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.line),
      ),
      child:  Icon(Icons.sports_tennis, size: 48, color: AppColors.gold),
    );
  }
}
