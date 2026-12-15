import 'package:flutter/widgets.dart';

/// Gives [child] a stable identifier for UI tests (the Maestro flows in
/// `.maestro/`). On Android it is exposed as the view's resource-id, so a
/// flow can select it with `id:` even when the widget shows only an icon.
///
/// The node is a semantics container: without that, Flutter merges the
/// identifier into an ancestor node and it ends up on the wrong view. It is
/// keyed by [id] so that switching the id (for example Paste to Clear)
/// builds a new node; Android keeps the old resource-id otherwise.
class TestId extends StatelessWidget {
  const TestId(this.id, {super.key, required this.child});

  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      // The key is prefixed so it never equals a widget's own Key(id).
      Semantics(key: ValueKey('test-id:$id'), container: true, identifier: id, child: child);
}
