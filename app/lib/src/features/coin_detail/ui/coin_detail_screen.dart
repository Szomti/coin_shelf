import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared/shared.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/api/api_client.dart';
import '../../../core/auth/session_controller.dart';
import '../../series/ui/series_url_state.dart';
import '../../../core/ui/async_states.dart';
import '../../../core/ui/coin_image.dart';
import '../../../core/ui/coin_query_url.dart';
import '../../../core/ui/formatters.dart';
import '../../../core/ui/layout_tokens.dart';
import 'coin_detail_view_model.dart';
import 'widgets/collection_section.dart';

/// Details of one coin (`/coins/:id`).
///
/// Compact and medium windows show one column; from expanded up the pictures
/// stay in a fixed pane next to the data.
class CoinDetailScreen extends ConsumerWidget {
  /// Creates the screen for the coin with [coinId] (`null` for a bad URL).
  const CoinDetailScreen({super.key, required this.coinId});

  /// Id from the URL, or `null` when it is not a number.
  final int? coinId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = coinId;
    final detail = id == null ? null : ref.watch(coinDetailProvider(id));
    final notFound = EmptyView(
      message: 'Coin not found',
      icon: Icons.help_outline,
      actionLabel: 'Back to catalog',
      onAction: () => context.go('/'),
    );

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          tooltip: 'Back',
          icon: const Icon(Icons.arrow_back),
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(
          detail?.value?.coin.title ?? 'Coin',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
      body: switch (detail) {
        null => notFound,
        // Also while reloading after a change, so the page does not flash.
        // SelectionArea lets the user select and copy the coin's texts.
        final loaded when loaded.value != null => SelectionArea(
          child: _DetailBody(detail: loaded.value!),
        ),
        AsyncError(:final error) when _isNotFound(error) => notFound,
        AsyncError(:final error) => ErrorView(
          error: error,
          onRetry: () => ref.invalidate(coinDetailProvider(id!)),
        ),
        _ => const LoadingView(),
      },
    );
  }

  static bool _isNotFound(Object error) =>
      error is ApiException && error.statusCode == 404;
}

class _DetailBody extends StatelessWidget {
  const _DetailBody({required this.detail});

  final CoinDetail detail;

  @override
  Widget build(BuildContext context) {
    final widthClass = context.widthClass;
    final margin = LayoutTokens.marginFor(widthClass);
    final coin = detail.coin;
    final info = _Info(detail: detail);

    if (widthClass.isAtLeast(WindowWidthClass.expanded)) {
      return Padding(
        padding: EdgeInsets.fromLTRB(margin, Spacing.lg, margin, 0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: LayoutTokens.fixedPaneWidthFor(widthClass),
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: Spacing.xl),
                child: _Pictures(coin: coin, vertical: true),
              ),
            ),
            const SizedBox(width: LayoutTokens.paneSpacer),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.only(bottom: Spacing.xl),
                child: Align(
                  alignment: AlignmentDirectional.topStart,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      maxWidth: LayoutTokens.textMaxWidth,
                    ),
                    child: info,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(margin, Spacing.lg, margin, Spacing.xl),
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: LayoutTokens.textMaxWidth,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Pictures(coin: coin, vertical: false),
              const SizedBox(height: Spacing.lg),
              info,
            ],
          ),
        ),
      ),
    );
  }
}

/// Obverse and reverse pictures with credit and the Numista link.
class _Pictures extends StatelessWidget {
  const _Pictures({required this.coin, required this.vertical});

  final Coin coin;
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget side(String label, String? image, String? thumbnail) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AspectRatio(
          aspectRatio: 1,
          child: Card.filled(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: CoinImage(
                url: image ?? thumbnail,
                semanticLabel: '$label of ${coin.title}',
              ),
            ),
          ),
        ),
        const SizedBox(height: Spacing.xs),
        Text(
          label,
          textAlign: TextAlign.center,
          style: theme.textTheme.labelMedium,
        ),
      ],
    );

    final obverse = side(
      'Obverse',
      coin.obverseImageUrl,
      coin.obverseThumbnailUrl,
    );
    final reverse = side(
      'Reverse',
      coin.reverseImageUrl,
      coin.reverseThumbnailUrl,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (vertical) ...[
          obverse,
          const SizedBox(height: Spacing.lg),
          reverse,
        ] else
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: obverse),
              const SizedBox(width: Spacing.lg),
              Expanded(child: reverse),
            ],
          ),
        if (coin.imageCredit != null) ...[
          const SizedBox(height: Spacing.sm),
          Text(
            'Images: ${coin.imageCredit}',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        if (coin.numistaUrl != null)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton.icon(
              onPressed: () => launchUrl(Uri.parse(coin.numistaUrl!)),
              icon: const Icon(Icons.open_in_new),
              label: const Text('View on Numista'),
            ),
          ),
      ],
    );
  }
}

/// Facts, descriptions and the collection section.
class _Info extends ConsumerWidget {
  const _Info({required this.detail});

  final CoinDetail detail;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final coin = detail.coin;
    final signedIn = ref.watch(sessionProvider) != null;

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.only(top: Spacing.xl, bottom: Spacing.sm),
      child: Text(text, style: theme.textTheme.titleMedium),
    );

    // Running text stays at about 60 characters per line.
    Widget paragraph(String text) => ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: LayoutTokens.readingMaxWidth),
      child: Text(text, style: theme.textTheme.bodyLarge),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(coin.title, style: theme.textTheme.headlineSmall),
        const SizedBox(height: Spacing.sm),
        _Fact('Face value', formatFaceValue(coin.faceValue, coin.currency)),
        _Fact('Years', formatYears(coin.minYear, coin.maxYear)),
        _Fact('Type', coinTypeLabel(coin.coinType)),
        if (coin.series != null)
          _Fact(
            'Series',
            coin.series!,
            // Signed-in users get their progress in the series; guests, who
            // have none, get the catalogue filtered by the series.
            onTap: () => context.go(
              signedIn
                  ? SeriesUrlState(name: coin.series).location
                  : coinQueryLocation('/', CoinQuery(series: coin.series)),
            ),
          ),
        if (coin.composition != null) _Fact('Composition', coin.composition!),
        if (coin.weightGrams != null)
          _Fact('Weight', '${formatNumber(coin.weightGrams!)} g'),
        if (coin.diameterMm != null)
          _Fact('Diameter', '${formatNumber(coin.diameterMm!)} mm'),
        if (coin.thicknessMm != null)
          _Fact('Thickness', '${formatNumber(coin.thicknessMm!)} mm'),
        // The main action comes before the long descriptions.
        heading('In my collection'),
        CollectionSection(detail: detail),
        if (coin.obverseDescription != null) ...[
          heading('Obverse'),
          paragraph(coin.obverseDescription!),
        ],
        if (coin.reverseDescription != null) ...[
          heading('Reverse'),
          paragraph(coin.reverseDescription!),
        ],
      ],
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact(this.label, this.value, {this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      value,
      style: onTap == null
          ? null
          : TextStyle(
              color: theme.colorScheme.primary,
              decoration: TextDecoration.underline,
            ),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Spacing.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 2,
            child: Text(
              label,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            flex: 3,
            child: onTap == null
                ? text
                : InkWell(
                    onTap: onTap,
                    // Keeps the tap target at least 48dp tall.
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(
                        minHeight: LayoutTokens.minTouchTarget,
                      ),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: text,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
