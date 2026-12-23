import 'package:flutter/widgets.dart';

/// Remembers whether a streaming reply's view has left the tree, as when a lazy list drops it once
/// it is far out of view, so the next one doesn't type the reply out again.
class StreamingReplyScope extends InheritedWidget {
  /// Creates a [StreamingReplyScope] around the reply with [id].
  const StreamingReplyScope({
    super.key,
    required this.id,
    required this.leftIds,
    required super.child,
  });

  /// The reply's message id.
  final String id;

  /// The streaming replies whose view has left the tree.
  final Set<String> leftIds;

  static StreamingReplyScope? _maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<StreamingReplyScope>();

  /// Whether an earlier view of the reply around [context] has left the tree.
  static bool hasLeft(BuildContext context) {
    final scope = _maybeOf(context);
    return scope != null && scope.leftIds.contains(scope.id);
  }

  /// Marks the view of the reply around [context] as leaving the tree.
  static void leave(BuildContext context) {
    final scope = _maybeOf(context);
    scope?.leftIds.add(scope.id);
  }

  @override
  bool updateShouldNotify(StreamingReplyScope oldWidget) => false;
}
