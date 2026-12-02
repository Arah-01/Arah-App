import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// "Filters" bottom sheet shared by the Buyer and Seller home screens:
/// a price range and a skill. (Category / sub-category stay on the chip rows
/// that already exist on those screens.)
///
/// [onApply] receives `null` for any value left at "Any".
Future<void> showTaskFilterSheet(
  BuildContext context, {
  required double? minPrice,
  required double? maxPrice,
  required String? skill,
  required List<String> skills,
  required void Function(double? minPrice, double? maxPrice, String? skill)
      onApply,
}) {
  const double limit = 50000; // top of the slider = "no upper limit"
  RangeValues values = RangeValues(
    (minPrice ?? 0).clamp(0, limit).toDouble(),
    (maxPrice ?? limit).clamp(0, limit).toDouble(),
  );
  String? selectedSkill = skill;

  String money(double v) => '₹${v.round()}';

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (ctx) {
      return StatefulBuilder(
        builder: (ctx, setSheetState) {
          final theme = Theme.of(ctx);
          final colors = AppTheme.colorsOf(ctx);
          return Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              20,
              24,
              20 + MediaQuery.of(ctx).viewInsets.bottom,
            ),
            decoration: BoxDecoration(
              color: theme.cardColor,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(20)),
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Filters',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: theme.textTheme.bodyLarge?.color,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Price range',
                          style: TextStyle(color: colors.secondaryText)),
                      Text(
                        '${money(values.start)} – '
                        '${values.end >= limit ? '${money(limit)}+' : money(values.end)}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  RangeSlider(
                    values: values,
                    min: 0,
                    max: limit,
                    divisions: 100,
                    activeColor: theme.colorScheme.primary,
                    onChanged: (v) => setSheetState(() => values = v),
                  ),
                  const SizedBox(height: 12),
                  Text('Skill',
                      style: TextStyle(color: colors.secondaryText)),
                  const SizedBox(height: 8),
                  if (skills.isEmpty)
                    Text(
                      'No skills are listed on the current tasks yet.',
                      style: TextStyle(
                          fontSize: 13, color: colors.secondaryText),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: skills.map((s) {
                        final isSelected = selectedSkill?.toLowerCase() ==
                            s.toLowerCase();
                        return ChoiceChip(
                          label: Text(
                            s,
                            style: TextStyle(
                              color: isSelected
                                  ? theme.colorScheme.onPrimary
                                  : theme.textTheme.bodyLarge?.color,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          selected: isSelected,
                          selectedColor: theme.colorScheme.primary,
                          backgroundColor: theme.cardColor,
                          side: BorderSide(
                            color: isSelected
                                ? theme.colorScheme.primary
                                : colors.border,
                          ),
                          showCheckmark: false,
                          onSelected: (_) => setSheetState(() {
                            selectedSkill = isSelected ? null : s;
                          }),
                        );
                      }).toList(),
                    ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            onApply(null, null, null);
                            Navigator.pop(ctx);
                          },
                          style: OutlinedButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 2,
                        child: ElevatedButton(
                          onPressed: () {
                            onApply(
                              values.start <= 0 ? null : values.start,
                              values.end >= limit ? null : values.end,
                              selectedSkill,
                            );
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: theme.colorScheme.primary,
                            foregroundColor: theme.colorScheme.onPrimary,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          child: const Text('Apply Filters'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}
