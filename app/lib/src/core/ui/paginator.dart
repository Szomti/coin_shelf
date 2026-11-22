import 'package:material_ui/material_ui.dart';

import 'layout_tokens.dart';

/// Page switcher: Previous, page numbers and Next.
///
/// On compact windows the numbers collapse into "Page 3 of 12".
class Paginator extends StatelessWidget {
  /// Creates a paginator for [totalPages] pages with [page] selected.
  const Paginator({
    super.key,
    required this.page,
    required this.totalPages,
    required this.onPageSelected,
  });

  /// Selected page, 1-based.
  final int page;

  /// Number of pages; the paginator is hidden when this is 1 or less.
  final int totalPages;

  /// Called with the 1-based number of the page to open.
  final ValueChanged<int> onPageSelected;

  @override
  Widget build(BuildContext context) {
    if (totalPages <= 1) return const SizedBox.shrink();
    final compact = context.widthClass == WindowWidthClass.compact;
    final hasPrevious = page > 1;
    final hasNext = page < totalPages;

    final previous = compact
        ? IconButton(
            tooltip: 'Previous page',
            onPressed: hasPrevious ? () => onPageSelected(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
          )
        : TextButton.icon(
            onPressed: hasPrevious ? () => onPageSelected(page - 1) : null,
            icon: const Icon(Icons.chevron_left),
            label: const Text('Previous'),
          );
    final next = compact
        ? IconButton(
            tooltip: 'Next page',
            onPressed: hasNext ? () => onPageSelected(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
          )
        : TextButton.icon(
            onPressed: hasNext ? () => onPageSelected(page + 1) : null,
            icon: const Icon(Icons.chevron_right),
            iconAlignment: IconAlignment.end,
            label: const Text('Next'),
          );

    return Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: Spacing.xs,
      runSpacing: Spacing.xs,
      children: [
        previous,
        if (compact)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            child: Text('Page $page of $totalPages'),
          )
        else
          for (final entry in pageWindow(page, totalPages))
            if (entry == null)
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: Spacing.xs),
                child: Text('…'),
              )
            else
              _PageButton(
                number: entry,
                selected: entry == page,
                onPressed: () => onPageSelected(entry),
              ),
        next,
      ],
    );
  }
}

class _PageButton extends StatelessWidget {
  const _PageButton({
    required this.number,
    required this.selected,
    required this.onPressed,
  });

  final int number;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final style = ButtonStyle(
      minimumSize: const WidgetStatePropertyAll(
        Size.square(LayoutTokens.minTouchTarget),
      ),
      padding: const WidgetStatePropertyAll(EdgeInsets.zero),
    );
    final label = Semantics(
      label: 'Page $number',
      selected: selected,
      excludeSemantics: true,
      child: Text('$number'),
    );
    return selected
        ? FilledButton.tonal(onPressed: onPressed, style: style, child: label)
        : TextButton(onPressed: onPressed, style: style, child: label);
  }
}

/// Page numbers to show for [page] of [total]: the first, the last and the
/// neighbours of [page]; `null` marks a gap.
///
/// Exposed for testing.
List<int?> pageWindow(int page, int total) {
  final numbers = <int>{
    1,
    total,
    for (var i = page - 1; i <= page + 1; i++)
      if (i >= 1 && i <= total) i,
  }.toList()..sort();
  final result = <int?>[];
  for (var i = 0; i < numbers.length; i++) {
    if (i > 0 && numbers[i] - numbers[i - 1] > 1) {
      // A single missing page is shown as a number instead of a gap.
      if (numbers[i] - numbers[i - 1] == 2) {
        result.add(numbers[i] - 1);
      } else {
        result.add(null);
      }
    }
    result.add(numbers[i]);
  }
  return result;
}
