import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';

class AdminPageHeader extends StatelessWidget {
  final String title;
  final String subtitle;
  final List<Widget> actions;

  const AdminPageHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.actions = const [],
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final compact = constraints.maxWidth < 620;
        return Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [
            SizedBox(
              width: compact ? constraints.maxWidth : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTheme.displayFont(
                      size: compact ? 27 : 32,
                      weight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    subtitle,
                    style: AppTheme.bodyFont(
                      size: 12,
                      color: AppColors.muted,
                    ),
                  ),
                ],
              ),
            ),
            if (actions.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: actions,
              ),
          ],
        );
      },
    );
  }
}

class AdminSummaryItem {
  final String label;
  final String value;
  final IconData icon;
  final Color? color;

  const AdminSummaryItem({
    required this.label,
    required this.value,
    required this.icon,
    this.color,
  });
}

class AdminSummaryCards extends StatelessWidget {
  final List<AdminSummaryItem> items;

  const AdminSummaryCards({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 10.0;
        const minCardWidth = 155.0;
        final columns = ((constraints.maxWidth + spacing) /
                (minCardWidth + spacing))
            .floor()
            .clamp(1, 4)
            .toInt();
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final item in items)
              SizedBox(
                width: width,
                child: PadelCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 13,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Icon(
                        item.icon,
                        color: item.color ?? AppColors.gold,
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.bodyFont(
                                size: 11,
                                color: AppColors.muted,
                              ),
                            ),
                            const SizedBox(height: 2),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                item.value,
                                style: AppTheme.displayFont(
                                  size: 22,
                                  color: item.color ?? AppColors.gold,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

class AdminResponsiveCardGrid extends StatelessWidget {
  final int itemCount;
  final Widget Function(BuildContext context, int index) itemBuilder;
  final double minCardWidth;
  final double spacing;
  final int maxColumns;

  const AdminResponsiveCardGrid({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.minCardWidth = 280,
    this.spacing = 14,
    this.maxColumns = 3,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = ((constraints.maxWidth + spacing) /
                (minCardWidth + spacing))
            .floor()
            .clamp(1, maxColumns)
            .toInt();
        final width =
            (constraints.maxWidth - spacing * (columns - 1)) / columns;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (var index = 0; index < itemCount; index++)
              SizedBox(
                width: width,
                child: itemBuilder(context, index),
              ),
          ],
        );
      },
    );
  }
}

class AdminResponsiveList<T> extends StatelessWidget {
  final List<T> items;
  final Widget Function(T item) cardBuilder;
  final Widget Function(List<T> items) wideBuilder;
  final double wideBreakpoint;
  final double spacing;

  const AdminResponsiveList({
    super.key,
    required this.items,
    required this.cardBuilder,
    required this.wideBuilder,
    this.wideBreakpoint = 820,
    this.spacing = 10,
  });

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= wideBreakpoint) {
          return wideBuilder(items);
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var index = 0; index < items.length; index++) ...[
              if (index > 0) SizedBox(height: spacing),
              cardBuilder(items[index]),
            ],
          ],
        );
      },
    );
  }
}
