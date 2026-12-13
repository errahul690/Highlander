import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import 'profile_identity_header.dart';

/// Scrolls away the excess cover, then keeps the identity and stats visible.
class ProfileHeaderSliver extends SingleChildRenderObjectWidget {
  const ProfileHeaderSliver({super.key, required super.child});

  double _collapseExtent(BuildContext context) =>
      ProfileIdentityHeader.coverHeight(MediaQuery.sizeOf(context).width) - 54;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderProfileHeader(_collapseExtent(context));

  @override
  void updateRenderObject(
    BuildContext context,
    covariant RenderSliverSingleBoxAdapter renderObject,
  ) {
    (renderObject as _RenderProfileHeader).collapseExtent =
        _collapseExtent(context);
  }
}

class _RenderProfileHeader extends RenderSliverSingleBoxAdapter {
  _RenderProfileHeader(this._collapseExtent);

  double _collapseExtent;
  set collapseExtent(double value) {
    if (_collapseExtent == value) return;
    _collapseExtent = value;
    markNeedsLayout();
  }

  double _childOffset = 0;

  @override
  double childMainAxisPosition(RenderBox child) => -_childOffset;

  @override
  void performLayout() {
    child!.layout(constraints.asBoxConstraints(), parentUsesSize: true);
    final extent = child!.size.height;
    final collapse = math.min(_collapseExtent, extent);
    _childOffset = constraints.scrollOffset.clamp(0.0, collapse);
    final visibleExtent = extent - _childOffset;
    final remaining = math.max(
      0.0,
      constraints.remainingPaintExtent - constraints.overlap,
    );
    final paintExtent = math.min(visibleExtent, remaining);
    geometry = SliverGeometry(
      scrollExtent: extent,
      paintOrigin: constraints.overlap,
      paintExtent: paintExtent,
      layoutExtent: (extent - constraints.scrollOffset).clamp(0.0, paintExtent),
      maxPaintExtent: extent,
      maxScrollObstructionExtent: extent - collapse,
      cacheExtent: calculateCacheOffset(constraints, from: 0, to: extent),
      hasVisualOverflow: true,
    );
    final parentData = child!.parentData! as SliverPhysicalParentData;
    parentData.paintOffset = Offset(0, -_childOffset);
  }
}
