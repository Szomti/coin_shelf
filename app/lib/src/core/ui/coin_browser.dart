import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
// `Page` is also the name of a Navigator class; the app means the shared DTO.
import 'package:material_ui/material_ui.dart' hide Page;
import 'package:shared/shared.dart';

import 'async_states.dart';
import 'coin_card.dart';
import 'coin_query_url.dart';
import 'filter_panel.dart';
import 'formatters.dart';
import 'layout_tokens.dart';
import 'paginator.dart';
import 'search_shortcuts.dart';
import 'side_sheet.dart';

/// One entry of the sort menu.
class SortOption {
  /// Creates an option that sorts by [field] in [order].
  const SortOption(this.label, this.field, this.order);

  /// Text shown in the menu.
  final String label;

  /// Field to sort by.
  final CoinSortField field;

  /// Sort direction.
  final SortOrder order;
}

/// Sort options available in the public catalogue.
const catalogSortOptions = [
  SortOption('Title A–Z', CoinSortField.title, SortOrder.asc),
  SortOption('Title Z–A', CoinSortField.title, SortOrder.desc),
  SortOption('Year, newest first', CoinSortField.year, SortOrder.desc),
  SortOption('Year, oldest first', CoinSortField.year, SortOrder.asc),
  SortOption('Face value, low to high', CoinSortField.faceValue, SortOrder.asc),
  SortOption(
    'Face value, high to low',
    CoinSortField.faceValue,
    SortOrder.desc,
  ),
  SortOption('Weight, lightest first', CoinSortField.weight, SortOrder.asc),
  SortOption('Diameter, smallest first', CoinSortField.diameter, SortOrder.asc),
];

/// Sort options of the collection: the catalogue ones plus its own fields.
const collectionSortOptions = [
  ...catalogSortOptions,
  SortOption(
    'Date acquired, newest first',
    CoinSortField.acquiredOn,
    SortOrder.desc,
  ),
  SortOption(
    'Date acquired, oldest first',
    CoinSortField.acquiredOn,
    SortOrder.asc,
  ),
  SortOption(
    'Price paid, highest first',
    CoinSortField.pricePaid,
    SortOrder.desc,
  ),
  SortOption(
    'Price paid, lowest first',
    CoinSortField.pricePaid,
    SortOrder.asc,
  ),
  SortOption('Quantity, most first', CoinSortField.quantity, SortOrder.desc),
  SortOption('Quantity, fewest first', CoinSortField.quantity, SortOrder.asc),
];

/// Search, filters, sorting, grid and pagination for a list of coins.
///
/// The widget holds no query of its own: it shows [query] and reports every
/// change through [onQueryChanged], so the caller can keep the query in the
/// page URL. Layout follows the window width class: on compact and medium
/// windows the filters open in a bottom sheet or a side sheet, from expanded
/// up they stay visible in a fixed pane next to the results.
class CoinBrowser extends StatefulWidget {
  /// Creates the browser.
  const CoinBrowser({
    super.key,
    required this.query,
    required this.page,
    required this.filters,
    required this.onQueryChanged,
    required this.onOpenCoin,
    required this.onRetry,
    this.sortOptions = catalogSortOptions,
    this.header,
    this.detailFor,
    this.emptyView,
  });

  /// Current search, filters, sort and page.
  final CoinQuery query;

  /// Result of loading the current page.
  final AsyncValue<Page<CatalogCoin>> page;

  /// Values for the filter controls.
  final AsyncValue<CatalogFilters> filters;

  /// Called when the user changes the query.
  final ValueChanged<CoinQuery> onQueryChanged;

  /// Called when the user opens a coin.
  final ValueChanged<CatalogCoin> onOpenCoin;

  /// Called when the user retries after an error.
  final VoidCallback onRetry;

  /// Entries of the sort menu.
  final List<SortOption> sortOptions;

  /// Content above the search box (e.g. collection totals).
  final Widget? header;

  /// Extra line for the card of a coin, shown instead of its type.
  final String? Function(CatalogCoin coin)? detailFor;

  /// Shown instead of "No coins match your filters" when there is nothing to
  /// filter, i.e. no search text, no filters and no results.
  final Widget? emptyView;

  @override
  State<CoinBrowser> createState() => _CoinBrowserState();
}

class _CoinBrowserState extends State<CoinBrowser> {
  static const _searchDelay = Duration(milliseconds: 300);

  late final TextEditingController _search;
  final FocusNode _searchFocus = FocusNode(debugLabel: 'coin search');
  final ScrollController _scroll = ScrollController();
  // Lets the results keep their scroll position when a resize moves them
  // between the one-pane and the two-pane layout.
  final GlobalKey _resultsKey = GlobalKey();
  late final ValueNotifier<CoinQuery> _query;
  late final ValueNotifier<AsyncValue<CatalogFilters>> _filters;
  SearchFocusRegistry? _registry;
  Timer? _debounce;
  String? _lastEmittedSearch;

  @override
  void initState() {
    super.initState();
    _search = TextEditingController(text: widget.query.q ?? '');
    _query = ValueNotifier(widget.query);
    _filters = ValueNotifier(widget.filters);
    _registry = SearchShortcuts.maybeOf(context)?..register(_searchFocus);
  }

  @override
  void didUpdateWidget(CoinBrowser oldWidget) {
    super.didUpdateWidget(oldWidget);
    // An open filter sheet listens to these notifiers. It lives in another
    // route, so it must not be marked dirty while this widget is building.
    if (oldWidget.filters != widget.filters) {
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (mounted) _filters.value = widget.filters;
      });
    }
    if (oldWidget.query == widget.query) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) _query.value = widget.query;
    });
    // Follow changes made elsewhere (chips, "Clear filters", browser back),
    // but not the echo of what the user just typed.
    final q = widget.query.q;
    if (q != oldWidget.query.q && q != _lastEmittedSearch) {
      _search.text = q ?? '';
    }
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _registry?.unregister(_searchFocus);
    _searchFocus.dispose();
    _search.dispose();
    _scroll.dispose();
    _query.dispose();
    _filters.dispose();
    super.dispose();
  }

  void _onSearchChanged(String text) {
    _debounce?.cancel();
    _debounce = Timer(_searchDelay, () => _emitSearch(text));
  }

  void _emitSearch(String text) {
    _debounce?.cancel();
    var trimmed = text.trim();
    if (trimmed.length > CoinQuery.maxSearchLength) {
      trimmed = trimmed.substring(0, CoinQuery.maxSearchLength);
    }
    final q = trimmed.isEmpty ? null : trimmed;
    _lastEmittedSearch = q;
    if (q == widget.query.q) return;
    widget.onQueryChanged(widget.query.change(q: q));
  }

  void _clearSearch() {
    _search.clear();
    _emitSearch('');
  }

  Future<void> _openFilters() {
    Widget content(BuildContext context) => _FilterSheet(
      queryListenable: _query,
      filtersListenable: _filters,
      onChanged: widget.onQueryChanged,
      onRetry: widget.onRetry,
    );
    if (context.widthClass == WindowWidthClass.compact) {
      return showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        useSafeArea: true,
        // Above the navigation bar, not clipped by the shell's body.
        useRootNavigator: true,
        builder: (context) => SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.75,
          child: content(context),
        ),
      );
    }
    return showModalSideSheet(context, label: 'Filters', builder: content);
  }

  @override
  Widget build(BuildContext context) {
    final widthClass = context.widthClass;
    final margin = LayoutTokens.marginFor(widthClass);
    final wide = widthClass.isAtLeast(WindowWidthClass.expanded);

    // Sits above both layouts, so the retained page also survives a resize
    // between one and two panes.
    return RetainedAsyncBuilder<Page<CatalogCoin>>(
      value: widget.page,
      builder: (context, data, refreshing) {
        final results = _Results(
          key: _resultsKey,
          state: this,
          wide: wide,
          data: data,
          refreshing: refreshing,
          padding: EdgeInsets.fromLTRB(
            wide ? 0 : margin,
            Spacing.lg,
            margin,
            0,
          ),
        );
        if (!wide) return results;
        return _twoPanes(widthClass, margin, results);
      },
    );
  }

  Widget _twoPanes(WindowWidthClass widthClass, double margin, Widget results) {
    return Padding(
      padding: EdgeInsets.only(left: margin),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: LayoutTokens.fixedPaneWidthFor(widthClass),
            child: Padding(
              padding: const EdgeInsets.only(top: Spacing.lg),
              child: Card.filled(
                margin: EdgeInsets.zero,
                clipBehavior: Clip.antiAlias,
                child: widget.filters.when(
                  data: (filters) => FilterPanel(
                    query: widget.query,
                    filters: filters,
                    onChanged: widget.onQueryChanged,
                  ),
                  error: (error, _) =>
                      ErrorView(error: error, onRetry: widget.onRetry),
                  loading: () => const LoadingView(),
                ),
              ),
            ),
          ),
          const SizedBox(width: LayoutTokens.paneSpacer),
          Expanded(child: results),
        ],
      ),
    );
  }
}

/// Search row, toolbar, chips, grid and paginator of [CoinBrowser].
class _Results extends StatelessWidget {
  const _Results({
    super.key,
    required this.state,
    required this.wide,
    required this.data,
    required this.refreshing,
    required this.padding,
  });

  final _CoinBrowserState state;
  final bool wide;

  /// Page to show: the current one, or the previous one while loading.
  final Page<CatalogCoin>? data;

  /// Whether a new page is loading while [data] is still shown.
  final bool refreshing;
  final EdgeInsets padding;

  CoinBrowser get _browser => state.widget;

  @override
  Widget build(BuildContext context) {
    final query = _browser.query;
    final theme = Theme.of(context);

    return CustomScrollView(
      controller: state._scroll,
      slivers: [
        SliverPadding(
          padding: padding,
          sliver: SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (_browser.header != null) ...[
                  _browser.header!,
                  const SizedBox(height: Spacing.lg),
                ],
                _SearchField(state: state),
                const SizedBox(height: Spacing.md),
                _Toolbar(state: state, wide: wide),
                if (!wide && query.hasFilters) ...[
                  const SizedBox(height: Spacing.sm),
                  _FilterChips(
                    query: query,
                    onChanged: _browser.onQueryChanged,
                  ),
                ],
                const SizedBox(height: Spacing.sm),
                if (data case final page?)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Spacing.xs),
                    child: Text(
                      page.totalItems == 1
                          ? '1 coin'
                          : '${formatNumber(page.totalItems)} coins',
                      style: theme.textTheme.labelLarge?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                RefreshIndicatorBar(refreshing: refreshing),
                const SizedBox(height: Spacing.sm),
              ],
            ),
          ),
        ),
        ..._content(context),
      ],
    );
  }

  List<Widget> _content(BuildContext context) {
    final query = _browser.query;
    final page = _browser.page;
    final data = this.data;
    final gridPadding = padding.copyWith(top: 0, bottom: Spacing.lg);

    if (data == null && page.hasError) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: ErrorView(error: page.error!, onRetry: _browser.onRetry),
        ),
      ];
    }
    if (data == null) {
      return [
        SliverPadding(
          padding: gridPadding,
          sliver: SliverCoinGrid(
            itemCount: 12,
            itemBuilder: (context, index) => const _SkeletonCard(),
          ),
        ),
      ];
    }
    if (data.items.isEmpty) {
      final pastEnd = data.totalItems > 0;
      final nothingToFilter = query.q == null && !query.hasFilters && !pastEnd;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: nothingToFilter && _browser.emptyView != null
              ? _browser.emptyView!
              : pastEnd
              ? EmptyView(
                  message: 'This page is empty',
                  actionLabel: 'Go to first page',
                  onAction: () =>
                      _browser.onQueryChanged(query.change(page: 1)),
                )
              : EmptyView(
                  message: 'No coins match your filters',
                  actionLabel: query.q != null || query.hasFilters
                      ? 'Clear filters'
                      : null,
                  onAction: () => _browser.onQueryChanged(query.cleared()),
                ),
        ),
      ];
    }
    return [
      SliverPadding(
        padding: gridPadding,
        sliver: SliverCoinGrid(
          itemCount: data.items.length,
          itemBuilder: (context, index) {
            final coin = data.items[index];
            return CoinCard(
              coin: coin,
              detail: _browser.detailFor?.call(coin),
              onTap: () => _browser.onOpenCoin(coin),
            );
          },
        ),
      ),
      SliverPadding(
        padding: padding.copyWith(top: 0, bottom: Spacing.xl),
        sliver: SliverToBoxAdapter(
          child: Paginator(
            page: data.page,
            totalPages: data.totalPages,
            onPageSelected: (n) =>
                _browser.onQueryChanged(query.change(page: n)),
          ),
        ),
      ),
    ];
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({required this.state});

  final _CoinBrowserState state;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: LayoutTokens.textMaxWidth),
      child: EscapeClearsSearch(
        controller: state._search,
        focusNode: state._searchFocus,
        onCleared: state._clearSearch,
        child: ListenableBuilder(
          listenable: state._search,
          builder: (context, _) => SearchBar(
            controller: state._search,
            focusNode: state._searchFocus,
            hintText: 'Search coins',
            leading: const Icon(Icons.search),
            trailing: [
              if (state._search.text.isNotEmpty)
                IconButton(
                  tooltip: 'Clear search',
                  icon: const Icon(Icons.close),
                  onPressed: state._clearSearch,
                ),
            ],
            onChanged: state._onSearchChanged,
            onSubmitted: state._emitSearch,
            textInputAction: TextInputAction.search,
          ),
        ),
      ),
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({required this.state, required this.wide});

  final _CoinBrowserState state;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final browser = state.widget;
    final query = browser.query;
    final current = browser.sortOptions
        .where((o) => o.field == query.sort && o.order == query.order)
        .firstOrNull;
    final count = query.activeFilterCount;

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!wide)
          // Always enabled: while the choices load, or when they fail, the
          // sheet itself says so and offers Retry.
          FilledButton.tonalIcon(
            onPressed: state._openFilters,
            icon: const Icon(Icons.filter_list),
            label: Text(count > 0 ? 'Filters ($count)' : 'Filters'),
          ),
        MenuAnchor(
          menuChildren: [
            for (final option in browser.sortOptions)
              MenuItemButton(
                leadingIcon: option == current
                    ? const Icon(Icons.check)
                    : const SizedBox(width: 24),
                onPressed: () => browser.onQueryChanged(
                  query.change(sort: option.field, order: option.order),
                ),
                child: Text(option.label),
              ),
          ],
          builder: (context, controller, _) => OutlinedButton.icon(
            onPressed: () =>
                controller.isOpen ? controller.close() : controller.open(),
            icon: const Icon(Icons.sort),
            label: Text(current?.label ?? 'Sort'),
          ),
        ),
      ],
    );
  }
}

class _FilterChips extends StatelessWidget {
  const _FilterChips({required this.query, required this.onChanged});

  final CoinQuery query;
  final ValueChanged<CoinQuery> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, CoinQuery Function() cleared) => InputChip(
      label: Text(label),
      onDeleted: () => onChanged(cleared()),
      deleteButtonTooltipMessage: 'Remove filter: $label',
    );

    final years = switch ((query.minYear, query.maxYear)) {
      (null, null) => null,
      (final from?, final to?) => '$from–$to',
      (final from?, null) => 'From $from',
      (null, final to?) => 'Until $to',
    };

    return Wrap(
      spacing: Spacing.sm,
      runSpacing: Spacing.sm,
      children: [
        if (query.type != null)
          chip(coinTypeLabel(query.type!), () => query.change(type: null)),
        if (query.series != null)
          chip(query.series!, () => query.change(series: null)),
        if (query.composition != null)
          chip(query.composition!, () => query.change(composition: null)),
        if (query.faceValue != null)
          chip(
            'Face value ${formatNumber(query.faceValue!)}',
            () => query.change(faceValue: null),
          ),
        if (years != null)
          chip(years, () => query.change(minYear: null, maxYear: null)),
      ],
    );
  }
}

/// Content of the filter bottom sheet and side sheet.
class _FilterSheet extends StatelessWidget {
  const _FilterSheet({
    required this.queryListenable,
    required this.filtersListenable,
    required this.onChanged,
    required this.onRetry,
  });

  final ValueListenable<CoinQuery> queryListenable;
  final ValueListenable<AsyncValue<CatalogFilters>> filtersListenable;
  final ValueChanged<CoinQuery> onChanged;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: ValueListenableBuilder<AsyncValue<CatalogFilters>>(
            valueListenable: filtersListenable,
            builder: (context, filters, _) => switch (filters) {
              AsyncValue(:final value?) => ValueListenableBuilder<CoinQuery>(
                valueListenable: queryListenable,
                builder: (context, query, _) => FilterPanel(
                  query: query,
                  filters: value,
                  onChanged: onChanged,
                ),
              ),
              AsyncValue(:final error?) => ErrorView(
                error: error,
                onRetry: onRetry,
              ),
              _ => const LoadingView(),
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(Spacing.lg),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('Done'),
            ),
          ),
        ),
      ],
    );
  }
}

class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  @override
  Widget build(BuildContext context) => Card.filled(
    margin: EdgeInsets.zero,
    color: Theme.of(context).colorScheme.surfaceContainerHigh,
    child: const SizedBox.expand(),
  );
}
