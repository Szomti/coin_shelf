import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';

import '../../../../core/ui/async_states.dart';
import '../../../../core/ui/layout_tokens.dart';
import '../../../../core/ui/search_shortcuts.dart';
import '../series_url_state.dart';
import '../series_view_model.dart';

/// Searchable list of series with their completion progress.
///
/// Shows the controls (search, "only mine / all", sort) above the list. The
/// selected series is highlighted; choosing another calls [onChanged] with a
/// new state, so the URL stays the single source of truth.
class SeriesListPane extends ConsumerStatefulWidget {
  /// Creates the pane for [state].
  const SeriesListPane({
    super.key,
    required this.state,
    required this.onChanged,
    this.padding = EdgeInsets.zero,
  });

  /// Current URL state.
  final SeriesUrlState state;

  /// Called with the state the user asks for.
  final ValueChanged<SeriesUrlState> onChanged;

  /// Space around the content.
  final EdgeInsets padding;

  @override
  ConsumerState<SeriesListPane> createState() => _SeriesListPaneState();
}

class _SeriesListPaneState extends ConsumerState<SeriesListPane> {
  static const _searchDelay = Duration(milliseconds: 300);

  late final TextEditingController _search;
  final FocusNode _searchFocus = FocusNode(debugLabel: 'series search');
  SearchFocusRegistry? _registry;
  Timer? _debounce;
  String? _lastEmitted;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.state.q ?? '');
    _registry = SearchShortcuts.maybeOf(context)?..register(_searchFocus);
  }

  @override
  void didUpdateWidget(SeriesListPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    final q = widget.state.q;
    if (q != oldWidget.state.q && q != _lastEmitted) _search.text = q ?? '';
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _registry?.unregister(_searchFocus);
    _searchFocus.dispose();
    _search.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () => _emitSearch(text));
  }

  void _emitSearch(String text) {
    _debounce?.cancel();
    final trimmed = text.trim();
    final q = trimmed.isEmpty ? null : trimmed;
    _lastEmitted = q;
    if (q != widget.state.q) widget.onChanged(widget.state.withSearch(q));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final series = ref.watch(
      seriesListProvider((q: state.q, sort: state.sort, scope: state.scope)),
    );

    return RetainedAsyncBuilder<List<SeriesProgress>>(
      value: series,
      builder: (context, items, refreshing) => CustomScrollView(
        // Keeps the scroll position when the user comes back from a series.
        key: const PageStorageKey('series-list'),
        slivers: [
          SliverPadding(
            padding: widget.padding.copyWith(bottom: 0),
            sliver: SliverToBoxAdapter(child: _controls(context, refreshing)),
          ),
          ..._content(context, series, items),
        ],
      ),
    );
  }

  Widget _controls(BuildContext context, bool refreshing) {
    final state = widget.state;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        EscapeClearsSearch(
          controller: _search,
          focusNode: _searchFocus,
          onCleared: () => _emitSearch(''),
          child: ListenableBuilder(
            listenable: _search,
            builder: (context, _) => SearchBar(
              controller: _search,
              focusNode: _searchFocus,
              hintText: 'Search series',
              leading: const Icon(Icons.search),
              trailing: [
                if (_search.text.isNotEmpty)
                  IconButton(
                    tooltip: 'Clear search',
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _search.clear();
                      _emitSearch('');
                    },
                  ),
              ],
              onChanged: _onSearchChanged,
              onSubmitted: _emitSearch,
            ),
          ),
        ),
        const SizedBox(height: Spacing.md),
        // Chips and the sort button wrap onto further lines when the pane is
        // narrow or the text is large, which a segmented button cannot do.
        Wrap(
          spacing: Spacing.sm,
          runSpacing: Spacing.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ChoiceChip(
              label: const Text('Only series I collect'),
              selected: state.scope == SeriesScope.owned,
              onSelected: (_) =>
                  widget.onChanged(state.withScope(SeriesScope.owned)),
            ),
            ChoiceChip(
              label: const Text('All series'),
              selected: state.scope == SeriesScope.all,
              onSelected: (_) =>
                  widget.onChanged(state.withScope(SeriesScope.all)),
            ),
            MenuAnchor(
              menuChildren: [
                for (final sort in SeriesSort.values)
                  MenuItemButton(
                    leadingIcon: sort == state.sort
                        ? const Icon(Icons.check)
                        : const SizedBox(width: 24),
                    onPressed: () => widget.onChanged(state.withSort(sort)),
                    child: Text(_sortLabel(sort)),
                  ),
              ],
              builder: (context, controller, _) => OutlinedButton.icon(
                onPressed: () =>
                    controller.isOpen ? controller.close() : controller.open(),
                icon: const Icon(Icons.sort),
                label: Text(_sortLabel(state.sort)),
              ),
            ),
          ],
        ),
        const SizedBox(height: Spacing.sm),
        RefreshIndicatorBar(refreshing: refreshing),
        const SizedBox(height: Spacing.sm),
      ],
    );
  }

  static String _sortLabel(SeriesSort sort) => switch (sort) {
    SeriesSort.progress => 'Most complete first',
    SeriesSort.name => 'Name A–Z',
  };

  List<Widget> _content(
    BuildContext context,
    AsyncValue<List<SeriesProgress>> series,
    List<SeriesProgress>? items,
  ) {
    final state = widget.state;

    if (series.hasError && items == null) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(
            error: series.error!,
            onRetry: () => ref.invalidate(
              seriesListProvider((
                q: state.q,
                sort: state.sort,
                scope: state.scope,
              )),
            ),
          ),
        ),
      ];
    }
    if (items == null) {
      return [const SliverFillRemaining(child: LoadingView())];
    }
    if (items.isEmpty) {
      final searching = state.q != null;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyView(
            message: searching
                ? 'No series match your search'
                : state.scope == SeriesScope.owned
                ? "You don't collect any series yet"
                : 'No series found',
            icon: searching ? Icons.search_off : Icons.checklist,
            actionLabel: searching
                ? 'Clear search'
                : state.scope == SeriesScope.owned
                ? 'Show all series'
                : null,
            onAction: () => widget.onChanged(
              searching
                  ? state.withSearch(null)
                  : state.withScope(SeriesScope.all),
            ),
          ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: widget.padding.copyWith(top: 0),
        sliver: SliverList.separated(
          itemCount: items.length,
          separatorBuilder: (context, index) =>
              const SizedBox(height: Spacing.sm),
          itemBuilder: (context, index) {
            final item = items[index];
            return SeriesTile(
              series: item,
              selected: item.name == state.name,
              onTap: () => widget.onChanged(state.withName(item.name)),
            );
          },
        ),
      ),
    ];
  }
}

/// One row of the series list: name, progress bar and "7 / 12 · 58%".
class SeriesTile extends StatelessWidget {
  /// Creates a tile for [series].
  const SeriesTile({
    super.key,
    required this.series,
    required this.selected,
    required this.onTap,
  });

  /// Series and the user's progress in it.
  final SeriesProgress series;

  /// Whether this series is the open one.
  final bool selected;

  /// Called when the tile is pressed.
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Semantics(
      label:
          '${series.name}, ${series.ownedCoins} of ${series.totalCoins} '
          'coins owned',
      button: true,
      selected: selected,
      excludeSemantics: true,
      onTap: onTap,
      child: Card(
        margin: EdgeInsets.zero,
        clipBehavior: Clip.antiAlias,
        color: selected ? scheme.secondaryContainer : null,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(Spacing.lg),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        series.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleSmall,
                      ),
                      const SizedBox(height: Spacing.sm),
                      LinearProgressIndicator(
                        value: series.totalCoins == 0
                            ? 0
                            : series.ownedCoins / series.totalCoins,
                      ),
                      const SizedBox(height: Spacing.xs),
                      Text(
                        progressLabel(series),
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (series.isComplete) ...[
                  const SizedBox(width: Spacing.md),
                  Icon(Icons.check_circle, color: scheme.primary),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "7 / 12 · 58%" for [series].
String progressLabel(SeriesProgress series) =>
    '${series.ownedCoins} / ${series.totalCoins} · ${series.percent}%';
