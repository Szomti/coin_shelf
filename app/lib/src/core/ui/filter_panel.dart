import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import 'coin_query_url.dart';
import 'formatters.dart';
import 'layout_tokens.dart';

/// Filter controls for the catalogue: type, series, composition, face value
/// and year range.
///
/// Every change is reported at once through [onChanged]; the panel itself keeps
/// no filter state besides the text being typed in the year fields.
class FilterPanel extends StatefulWidget {
  /// Creates the panel for [query] using the choices in [filters].
  const FilterPanel({
    super.key,
    required this.query,
    required this.filters,
    required this.onChanged,
  });

  /// Current query.
  final CoinQuery query;

  /// Values to choose from.
  final CatalogFilters filters;

  /// Called with the updated query when the user changes a filter.
  final ValueChanged<CoinQuery> onChanged;

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel> {
  late final TextEditingController _from;
  late final TextEditingController _to;
  String? _yearError;

  @override
  void initState() {
    super.initState();
    _from = TextEditingController(text: widget.query.minYear?.toString() ?? '');
    _to = TextEditingController(text: widget.query.maxYear?.toString() ?? '');
  }

  @override
  void didUpdateWidget(FilterPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Follow external changes (chips, "Clear filters"), but never overwrite
    // text that is still being typed and not applied yet.
    if (oldWidget.query.minYear != widget.query.minYear) {
      _from.text = widget.query.minYear?.toString() ?? '';
    }
    if (oldWidget.query.maxYear != widget.query.maxYear) {
      _to.text = widget.query.maxYear?.toString() ?? '';
    }
  }

  @override
  void dispose() {
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  void _applyYears() {
    final from = _from.text.trim().isEmpty ? null : int.tryParse(_from.text);
    final to = _to.text.trim().isEmpty ? null : int.tryParse(_to.text);
    String? error;
    if (from != null && to != null && from > to) {
      error = '"From" must not be after "To"';
    }
    setState(() => _yearError = error);
    if (error != null) return;
    if (from == widget.query.minYear && to == widget.query.maxYear) return;
    widget.onChanged(widget.query.change(minYear: from, maxYear: to));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final query = widget.query;
    final filters = widget.filters;

    return ListView(
      padding: const EdgeInsets.all(Spacing.lg),
      children: [
        Row(
          children: [
            Expanded(child: Text('Filters', style: theme.textTheme.titleLarge)),
            TextButton(
              onPressed: query.hasFilters
                  ? () => widget.onChanged(query.cleared().change(q: query.q))
                  : null,
              child: const Text('Clear all'),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        Text('Type', style: theme.textTheme.labelLarge),
        const SizedBox(height: Spacing.sm),
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          children: [
            for (final type in filters.types)
              FilterChip(
                label: Text(coinTypeLabel(type)),
                selected: query.type == type,
                onSelected: (selected) => widget.onChanged(
                  query.change(type: selected ? type : null),
                ),
              ),
          ],
        ),
        const SizedBox(height: Spacing.lg),
        _ChoiceMenu<String>(
          label: 'Series',
          value: query.series,
          options: filters.series,
          display: (s) => s,
          onSelected: (value) => widget.onChanged(query.change(series: value)),
        ),
        const SizedBox(height: Spacing.lg),
        _ChoiceMenu<String>(
          label: 'Composition',
          value: query.composition,
          options: filters.compositions,
          display: (s) => s,
          onSelected: (value) =>
              widget.onChanged(query.change(composition: value)),
        ),
        const SizedBox(height: Spacing.lg),
        _ChoiceMenu<double>(
          label: 'Face value',
          value: query.faceValue,
          options: filters.faceValues,
          display: (v) => formatNumber(v),
          onSelected: (value) =>
              widget.onChanged(query.change(faceValue: value)),
        ),
        const SizedBox(height: Spacing.lg),
        Text('Year', style: theme.textTheme.labelLarge),
        const SizedBox(height: Spacing.sm),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _YearField(
                controller: _from,
                label: 'From',
                hint: filters.minYear?.toString(),
                onApply: _applyYears,
              ),
            ),
            const SizedBox(width: Spacing.md),
            Expanded(
              child: _YearField(
                controller: _to,
                label: 'To',
                hint: filters.maxYear?.toString(),
                onApply: _applyYears,
              ),
            ),
          ],
        ),
        if (_yearError != null)
          Padding(
            padding: const EdgeInsets.only(top: Spacing.sm),
            child: Text(
              _yearError!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
          ),
      ],
    );
  }
}

/// Dropdown with an "Any" entry; selecting it clears the filter.
class _ChoiceMenu<T extends Object> extends StatelessWidget {
  const _ChoiceMenu({
    required this.label,
    required this.value,
    required this.options,
    required this.display,
    required this.onSelected,
  });

  final String label;
  final T? value;
  final List<T> options;
  final String Function(T) display;
  final ValueChanged<T?> onSelected;

  @override
  Widget build(BuildContext context) {
    return DropdownMenu<T?>(
      // Recreated when the value changes from outside (chips, "Clear all").
      key: ValueKey('$label-$value'),
      expandedInsets: EdgeInsets.zero,
      label: Text(label),
      initialSelection: value,
      enableFilter: true,
      requestFocusOnTap: true,
      dropdownMenuEntries: [
        DropdownMenuEntry<T?>(value: null, label: 'Any'),
        for (final option in options)
          DropdownMenuEntry<T?>(value: option, label: display(option)),
      ],
      onSelected: onSelected,
    );
  }
}

class _YearField extends StatelessWidget {
  const _YearField({
    required this.controller,
    required this.label,
    required this.onApply,
    this.hint,
  });

  final TextEditingController controller;
  final String label;
  final String? hint;
  final VoidCallback onApply;

  @override
  Widget build(BuildContext context) {
    return Focus(
      onFocusChange: (focused) {
        if (!focused) onApply();
      },
      child: TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
          LengthLimitingTextInputFormatter(4),
        ],
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        onSubmitted: (_) => onApply(),
      ),
    );
  }
}
