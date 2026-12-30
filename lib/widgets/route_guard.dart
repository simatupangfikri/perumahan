import 'package:flutter/widgets.dart';

/// A route can stay mounted while it is being removed or covered by another
/// route. A late response or a second callback must never pop its replacement.
extension RouteGuard on BuildContext {
  bool get isCurrentRoute => mounted && ModalRoute.isCurrentOf(this) == true;

  bool popIfCurrent<T extends Object?>([T? result]) {
    if (!mounted) return false;
    final route = ModalRoute.of(this);
    if (route == null || !route.isCurrent || route.isFirst) return false;
    route.navigator!.pop<T>(result);
    return true;
  }
}
