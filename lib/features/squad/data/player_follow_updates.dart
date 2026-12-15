import 'package:flutter/foundation.dart';

/// Announces successful player follow changes across profile and squad screens.
class PlayerFollowUpdates {
  PlayerFollowUpdates._();

  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyChanged() => revision.value++;
}
