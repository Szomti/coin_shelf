import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

/// Asks to move the focus to the search box of the screen being shown.
class FocusSearchIntent extends Intent {
  /// Creates the intent.
  ///
  /// With [whileTyping] set to `false` the intent is ignored while the user is
  /// typing in a text field, so the `/` key can still be typed as a character.
  const FocusSearchIntent({required this.whileTyping});

  /// Whether the intent also applies while a text field has the focus.
  final bool whileTyping;
}

/// Makes `/` and Ctrl+K (⌘K on macOS) focus the search box of the current
/// screen.
///
/// Place it above the app's pages. Screens with a search box register its
/// [FocusNode] with [SearchShortcuts.maybeOf]; the shortcut focuses the most
/// recently registered box that is actually visible (not in a background tab
/// and not covered by another page).
class SearchShortcuts extends StatefulWidget {
  /// Creates the shortcuts around [child].
  const SearchShortcuts({super.key, required this.child});

  /// The app content.
  final Widget child;

  /// Returns the registry of the nearest [SearchShortcuts], or `null` when
  /// there is none (e.g. a widget shown on its own in a test).
  static SearchFocusRegistry? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_RegistryScope>()?.registry;

  @override
  State<SearchShortcuts> createState() => _SearchShortcutsState();
}

/// The search boxes of the screens that are currently built.
class SearchFocusRegistry {
  final List<FocusNode> _nodes = [];

  /// Adds the search box that uses [node].
  void register(FocusNode node) => _nodes.add(node);

  /// Removes [node] when its search box goes away.
  void unregister(FocusNode node) => _nodes.remove(node);

  /// Focuses the newest registered search box that can be seen; returns
  /// whether there was one.
  bool focusVisible() {
    for (final node in _nodes.reversed) {
      final context = node.context;
      if (context == null || !context.mounted) continue;
      final onTop = ModalRoute.of(context)?.isCurrent ?? true;
      if (onTop && TickerMode.valuesOf(context).enabled) {
        node.requestFocus();
        return true;
      }
    }
    return false;
  }
}

class _RegistryScope extends InheritedWidget {
  const _RegistryScope({required this.registry, required super.child});

  final SearchFocusRegistry registry;

  @override
  bool updateShouldNotify(_RegistryScope oldWidget) =>
      registry != oldWidget.registry;
}

class _SearchShortcutsState extends State<SearchShortcuts> {
  final SearchFocusRegistry _registry = SearchFocusRegistry();

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: const {
        CharacterActivator('/'): FocusSearchIntent(whileTyping: false),
        SingleActivator(LogicalKeyboardKey.keyK, control: true):
            FocusSearchIntent(whileTyping: true),
        SingleActivator(LogicalKeyboardKey.keyK, meta: true): FocusSearchIntent(
          whileTyping: true,
        ),
      },
      child: Actions(
        actions: {FocusSearchIntent: _FocusSearchAction(_registry)},
        child: _RegistryScope(registry: _registry, child: widget.child),
      ),
    );
  }
}

class _FocusSearchAction extends Action<FocusSearchIntent> {
  _FocusSearchAction(this._registry);

  final SearchFocusRegistry _registry;

  @override
  bool isEnabled(FocusSearchIntent intent) {
    if (intent.whileTyping) return true;
    final focused = FocusManager.instance.primaryFocus?.context;
    return focused?.findAncestorWidgetOfExactType<EditableText>() == null;
  }

  @override
  Object? invoke(FocusSearchIntent intent) => _registry.focusVisible();
}

/// Makes Esc clear the search text, or leave the box when it is already empty.
class EscapeClearsSearch extends StatelessWidget {
  /// Wraps [child], the search box that uses [controller] and [focusNode].
  ///
  /// [onCleared] runs after the text was cleared, to apply the empty search.
  const EscapeClearsSearch({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onCleared,
    required this.child,
  });

  /// Text of the search box.
  final TextEditingController controller;

  /// Focus of the search box.
  final FocusNode focusNode;

  /// Called after Esc emptied the search box.
  final VoidCallback onCleared;

  /// The search box.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () {
          if (controller.text.isEmpty) {
            focusNode.unfocus();
          } else {
            controller.clear();
            onCleared();
          }
        },
      },
      child: child,
    );
  }
}
