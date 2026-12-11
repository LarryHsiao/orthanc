import 'layout_node.dart';

/// The arrangement of panes and which one has focus.
///
/// Immutable: every operation returns a new [Workspace], so a test is three
/// lines with no setup and no teardown. It holds session ids, never sessions,
/// which is why it needs neither a Flutter engine nor a live process.
class Workspace {
  const Workspace({
    required this.root,
    required this.focusedId,
    this.collapsedIds = const {},
  });

  /// The window holding a single session — how the app starts.
  factory Workspace.single(String sessionId) =>
      Workspace(root: PaneNode(sessionId), focusedId: sessionId);

  final LayoutNode root;
  final String focusedId;

  /// Session ids currently collapsed to bar height. Any number of ids may
  /// coexist, whether they belong to the same column or different ones.
  /// [toggleCollapse] flips one id with no effect on any other; only
  /// [toggleExpand] deliberately couples an id's reveal to its column
  /// siblings' collapse.
  final Set<String> collapsedIds;

  /// Every session in the tree, left to right, top to bottom.
  List<String> get sessionIds => _idsOf(root);

  /// Whether the window holds more than the one pane. A lone pane is always
  /// the focused one, so marking it says nothing — see [SplitView]'s use.
  bool get isSplit => root is SplitNode;

  static List<String> _idsOf(LayoutNode node) => switch (node) {
    PaneNode(:final sessionId) => [sessionId],
    SplitNode(:final children) => [
      for (final child in children) ..._idsOf(child),
    ],
  };

  Workspace focus(String sessionId) =>
      Workspace(root: root, focusedId: sessionId, collapsedIds: collapsedIds);

  /// Collapses [sessionId] to bar height, independent of every other pane
  /// in its column — or un-collapses it, if it was already collapsed.
  /// No-ops when [sessionId]'s direct parent isn't a column split with 2+
  /// children — the one gate every caller (a bar click, a hotkey) gets for
  /// free by going through here — or when the collapse would leave that
  /// column with nothing expanded to fill it, per [_wouldEmpty].
  Workspace toggleCollapse(String sessionId) {
    final parent = _directParent(root, sessionId);
    if (parent == null ||
        parent.axis != SplitAxis.column ||
        parent.children.length < 2) {
      return this;
    }

    final updated = {...collapsedIds};
    if (!updated.remove(sessionId)) {
      if (_wouldEmpty(parent, sessionId)) return this;
      updated.add(sessionId);
    }

    return Workspace(root: root, focusedId: sessionId, collapsedIds: updated);
  }

  /// Whether collapsing [sessionId] would leave [parent] holding nothing but
  /// bars — every direct child either already collapsed or the one about to
  /// be. A bar is pinned at a fixed height, so such a column could only
  /// render as a stack of strips over dead space; refusing the last collapse
  /// is what keeps a column always showing one session in full.
  ///
  /// A nested split child never collapses, so its presence alone is enough
  /// to fill the column and the answer is false.
  bool _wouldEmpty(SplitNode parent, String sessionId) {
    return parent.children.every(
      (child) =>
          child is PaneNode &&
          (child.sessionId == sessionId ||
              collapsedIds.contains(child.sessionId)),
    );
  }

  /// Expands [sessionId] to fill its column, collapsing every other direct
  /// pane child of that same column — or, if [sessionId] is already the
  /// sole expanded one, restores even shares by un-collapsing them again.
  /// A nested split child (never itself collapsible) is left untouched
  /// either way. Complements [toggleCollapse]'s independent per-pane
  /// toggle with the double-click affordance that exclusively expands one
  /// row within a column, mirroring iTerm2's "Maximize Pane". No-ops under
  /// the same gate as [toggleCollapse].
  Workspace toggleExpand(String sessionId) {
    final parent = _directParent(root, sessionId);
    if (parent == null ||
        parent.axis != SplitAxis.column ||
        parent.children.length < 2) {
      return this;
    }

    final siblings = _paneChildIds(parent)..remove(sessionId);
    final alreadyExpanded =
        !collapsedIds.contains(sessionId) &&
        siblings.every(collapsedIds.contains);

    final updated = {...collapsedIds};
    if (alreadyExpanded) {
      updated.removeAll(siblings);
    } else {
      updated
        ..addAll(siblings)
        ..remove(sessionId);
    }

    return Workspace(root: root, focusedId: sessionId, collapsedIds: updated);
  }

  /// Every session whose direct parent is a column split with 2+ children —
  /// the panes a bar's collapse affordance should appear on.
  Set<String> get collapsibleIds {
    final ids = <String>{};
    _collectCollapsible(root, ids);
    return ids;
  }

  static void _collectCollapsible(LayoutNode node, Set<String> into) {
    if (node is PaneNode) return;
    final split = node as SplitNode;
    if (split.axis == SplitAxis.column && split.children.length >= 2) {
      into.addAll(_paneChildIds(split));
    }
    for (final child in split.children) {
      _collectCollapsible(child, into);
    }
  }

  /// The session ids of [split]'s own direct pane children — excludes any
  /// child that is itself a nested split.
  static Set<String> _paneChildIds(SplitNode split) => {
    for (final child in split.children)
      if (child is PaneNode) child.sessionId,
  };

  /// The nearest ancestor split holding [sessionId] as a direct child, or
  /// null if [sessionId] is the whole tree (no parent at all).
  static SplitNode? _directParent(LayoutNode node, String sessionId) {
    if (node is PaneNode) return null;
    final split = node as SplitNode;
    for (final child in split.children) {
      if (child is PaneNode && child.sessionId == sessionId) return split;
    }
    for (final child in split.children) {
      final found = _directParent(child, sessionId);
      if (found != null) return found;
    }
    return null;
  }

  /// Divides the focused pane, putting [newSessionId] beside or below it.
  ///
  /// Two rules, chosen by one comparison — does the focused pane's parent split
  /// already run along [axis]? If it does, the new pane joins that split as the
  /// next sibling and the tree stays flat. If it does not (or the focused pane
  /// is the root), the focused pane is replaced by a new split holding both and
  /// the tree deepens by one level. Either way the new pane ends up adjacent to
  /// the focused one; only the shape differs.
  ///
  /// Built on the same [_insertAdjacent] [move] uses, anchored to
  /// [focusedId] and always landing after it.
  Workspace split({required SplitAxis axis, required String newSessionId}) {
    return Workspace(
      root: _insertAdjacent(root, focusedId, axis, newSessionId, before: false),
      focusedId: newSessionId,
      collapsedIds: collapsedIds,
    );
  }

  /// Lays [paneId] across the whole width of the window, along [edge],
  /// taking [share] of its height: the whole tree becomes one column split
  /// holding the docked pane and everything that was there before. When
  /// [paneId] is already in the tree, it is focused and nothing moves —
  /// a window holds at most one of a docked pane.
  ///
  /// Once placed, the docked pane is an ordinary leaf: it moves, resizes,
  /// collapses and closes through the same operations as any other.
  Workspace dock({
    required String paneId,
    required DockEdge edge,
    required double share,
  }) {
    if (sessionIds.contains(paneId)) return focus(paneId);

    final docked = PaneNode(paneId);
    final atTop = edge == DockEdge.top;
    final wrapped = SplitNode(
      axis: SplitAxis.column,
      children: atTop ? [docked, root] : [root, docked],
      ratios: atTop ? [share, 1 - share] : [1 - share, share],
    );

    return Workspace(
      root: wrapped,
      focusedId: paneId,
      collapsedIds: _reconciledCollapse(wrapped, collapsedIds),
    );
  }

  /// The window edge [paneId] lies docked along — the first or last row of
  /// the whole tree's column — or null where it sits in among the others.
  DockEdge? dockedEdge(String paneId) {
    final top = root;
    if (top is! SplitNode || top.axis != SplitAxis.column) return null;
    if (top.children.firstOrNull case PaneNode(
      sessionId: final id,
    ) when id == paneId) {
      return DockEdge.top;
    }
    if (top.children.lastOrNull case PaneNode(
      sessionId: final id,
    ) when id == paneId) {
      return DockEdge.bottom;
    }
    return null;
  }

  /// Removes a pane, returning null when it was the last one.
  ///
  /// Removal runs the splitting rules backwards: take the pane out, and if its
  /// parent split is left holding a single child, dissolve that split and hoist
  /// the child into its place. Without that collapse the tree accumulates
  /// one-child splits that draw nothing yet still hold ratios — invisible on
  /// screen, and how a layout rots over a long session.
  Workspace? close(String sessionId) {
    final remaining = _without(root, sessionId);
    if (remaining == null) return null;

    final ids = _idsOf(remaining);

    return Workspace(
      root: remaining,
      focusedId: ids.contains(focusedId) ? focusedId : ids.first,
      collapsedIds: _reconciledCollapse(remaining, collapsedIds),
    );
  }

  /// The collapse entries that survive a structural change to [newRoot]:
  /// any entry no longer collapsible in the new tree is dropped, and any
  /// column [newRoot] would otherwise leave holding nothing but bars is
  /// released back to even shares. Shared by [close], [swap], and [move]
  /// — the one place this invariant is enforced.
  Set<String> _reconciledCollapse(LayoutNode newRoot, Set<String> prior) {
    final collapsibleAfter = <String>{};
    _collectCollapsible(newRoot, collapsibleAfter);
    final kept = prior.intersection(collapsibleAfter);
    _releaseEmptiedColumns(newRoot, kept);
    return kept;
  }

  /// Drops from [collapsed] every pane of any column in [node] whose direct
  /// children are all collapsed panes — the columns that would otherwise
  /// render as a stack of bars over dead space.
  static void _releaseEmptiedColumns(LayoutNode node, Set<String> collapsed) {
    if (node is PaneNode) return;
    final split = node as SplitNode;
    final allBars = split.children.every(
      (child) => child is PaneNode && collapsed.contains(child.sessionId),
    );
    if (split.axis == SplitAxis.column && allBars) {
      collapsed.removeAll(_paneChildIds(split));
    }
    for (final child in split.children) {
      _releaseEmptiedColumns(child, collapsed);
    }
  }

  /// Exchanges the sessions at [sourceId] and [targetId]'s positions in
  /// the tree. The two [PaneNode] leaves trade which session id they
  /// hold; nothing about the tree's shape, axes, or ratios changes — a
  /// slot's size belongs to the slot, not to whichever session currently
  /// fills it. A no-op when [sourceId] and [targetId] are the same id.
  /// Focuses [sourceId] wherever it lands, mirroring [toggleCollapse] and
  /// [split]'s own convention of focusing the pane the operation acted
  /// on.
  ///
  /// Runs the same collapse cleanup [close] already performs: any
  /// [collapsedIds] entry the swap leaves illegal (its pane's new parent
  /// no longer a qualifying column) is dropped, and a column the swap
  /// would leave holding nothing but bars is released back to even
  /// shares. Neither id is ever added to [collapsedIds] by a swap —
  /// only entries already present can be dropped.
  Workspace swap(String sourceId, String targetId) {
    if (sourceId == targetId) return this;

    final swapped = _swapped(root, sourceId, targetId);

    return Workspace(
      root: swapped,
      focusedId: sourceId,
      collapsedIds: _reconciledCollapse(swapped, collapsedIds),
    );
  }

  static LayoutNode _swapped(LayoutNode node, String a, String b) {
    if (node is PaneNode) {
      if (node.sessionId == a) return PaneNode(b);
      if (node.sessionId == b) return PaneNode(a);
      return node;
    }
    final split = node as SplitNode;
    return SplitNode(
      axis: split.axis,
      children: [for (final child in split.children) _swapped(child, a, b)],
      ratios: split.ratios,
    );
  }

  /// Lifts [sourceId] out of the tree and re-splices it in beside
  /// [targetId], on the side [side] names — `left`/`up` land before the
  /// target, `right`/`down` land after. A no-op when [sourceId] and
  /// [targetId] are the same id, or when either is absent from the
  /// tree. Focuses [sourceId] wherever it lands, same convention as
  /// [swap]/[split]/[toggleCollapse].
  ///
  /// Removal runs first, via the existing [_without] — including
  /// whatever split dissolution that triggers — and only then does the
  /// insert step search the tree that remains for [targetId]. A split
  /// that disappeared during removal was never a valid landing spot, so
  /// searching fresh is what keeps that case from needing any special
  /// handling at all.
  ///
  /// Collapse cleanup runs through the same [_reconciledCollapse] both
  /// [close] and [swap] already use.
  Workspace move({
    required String sourceId,
    required String targetId,
    required Direction side,
  }) {
    if (sourceId == targetId) return this;
    final ids = sessionIds;
    if (!ids.contains(sourceId) || !ids.contains(targetId)) return this;

    final axis = switch (side) {
      Direction.left || Direction.right => SplitAxis.row,
      Direction.up || Direction.down => SplitAxis.column,
    };
    final before = side == Direction.left || side == Direction.up;

    final removed = _without(root, sourceId)!;
    final inserted = _insertAdjacent(
      removed,
      targetId,
      axis,
      sourceId,
      before: before,
    );

    return Workspace(
      root: inserted,
      focusedId: sourceId,
      collapsedIds: _reconciledCollapse(inserted, collapsedIds),
    );
  }

  /// Splices a pane arriving from outside this tree in beside [targetId]
  /// — the counterpart to [move] for a session with no existing node to
  /// lift out first, e.g. a pane just handed over from another window.
  ///
  /// [side] reads the same as [move]'s: `left`/`up` land [newSessionId]
  /// before [targetId], `right`/`down` land it after. `null` — the centre
  /// dead-zone [PaneRect.zoneAt] returns for a drop away from every edge —
  /// has nothing to swap with here, unlike an in-tree centre drop, so it
  /// means "beside", along whichever axis [targetId]'s own parent split
  /// already runs (or a fresh row, if [targetId] is the whole tree).
  ///
  /// A no-op when [targetId] is absent from the tree, or equals
  /// [newSessionId]. [newSessionId] is assumed not already present
  /// anywhere in the tree — true by construction for an arriving pane,
  /// which always carries a fresh, per-process id. Focuses
  /// [newSessionId], the same convention [split]/[move]/[swap] share.
  ///
  /// Collapse cleanup runs through the same [_reconciledCollapse] every
  /// other shape-changing operation already uses.
  Workspace insert({
    required String newSessionId,
    required String targetId,
    Direction? side,
  }) {
    if (newSessionId == targetId) return this;
    if (!sessionIds.contains(targetId)) return this;

    final axis = switch (side) {
      Direction.left || Direction.right => SplitAxis.row,
      Direction.up || Direction.down => SplitAxis.column,
      null => _directParent(root, targetId)?.axis ?? SplitAxis.row,
    };
    final before = side == Direction.left || side == Direction.up;

    final inserted = _insertAdjacent(
      root,
      targetId,
      axis,
      newSessionId,
      before: before,
    );

    return Workspace(
      root: inserted,
      focusedId: newSessionId,
      collapsedIds: _reconciledCollapse(inserted, collapsedIds),
    );
  }

  /// The same two rules [split] describes — same-axis sibling insert, or
  /// a cross-axis wrap — generalized to an explicit [anchorId] and an
  /// explicit [before]/after, rather than always [focusedId] and always
  /// after. [split] and [move] both build on this one implementation.
  static LayoutNode _insertAdjacent(
    LayoutNode node,
    String anchorId,
    SplitAxis axis,
    String newSessionId, {
    required bool before,
  }) {
    if (node is PaneNode) {
      if (node.sessionId != anchorId) return node;
      return _wrapAdjacent(node, axis, newSessionId, before: before);
    }

    final split = node as SplitNode;
    final at = split.children.indexWhere(
      (child) => child is PaneNode && child.sessionId == anchorId,
    );

    if (at != -1 && split.axis == axis) {
      final children = [...split.children]
        ..insert(before ? at : at + 1, PaneNode(newSessionId));
      return SplitNode(
        axis: axis,
        children: children,
        ratios: evenRatios(children.length),
      );
    }

    if (at != -1) {
      final children = [...split.children];
      children[at] = _wrapAdjacent(
        children[at],
        axis,
        newSessionId,
        before: before,
      );
      return SplitNode(
        axis: split.axis,
        children: children,
        ratios: split.ratios,
      );
    }

    return SplitNode(
      axis: split.axis,
      children: [
        for (final child in split.children)
          _insertAdjacent(child, anchorId, axis, newSessionId, before: before),
      ],
      ratios: split.ratios,
    );
  }

  static LayoutNode _wrapAdjacent(
    LayoutNode node,
    SplitAxis axis,
    String newSessionId, {
    required bool before,
  }) {
    return SplitNode(
      axis: axis,
      children: before
          ? [PaneNode(newSessionId), node]
          : [node, PaneNode(newSessionId)],
      ratios: evenRatios(2),
    );
  }

  /// Every pane's share of the window, in fractions of the whole.
  ///
  /// The same numbers the widgets lay out by, which is what lets a directional
  /// focus move be decided here rather than guessed at from the screen.
  Map<String, PaneRect> paneRects() {
    final rects = <String, PaneRect>{};
    _fill(root, const PaneRect(left: 0, top: 0, width: 1, height: 1), rects);
    return rects;
  }

  static bool _liesBeyond(PaneRect to, PaneRect from, Direction direction) {
    return switch (direction) {
      Direction.left => to.right <= from.left,
      Direction.right => to.left >= from.right,
      Direction.up => to.bottom <= from.top,
      Direction.down => to.top >= from.bottom,
    };
  }

  static double _offsetAcross(PaneRect to, PaneRect from, Direction direction) {
    return switch (direction) {
      Direction.left || Direction.right => (to.centerY - from.centerY).abs(),
      Direction.up || Direction.down => (to.centerX - from.centerX).abs(),
    };
  }

  /// The nearest pane in [direction], or null at the edge of the window.
  ///
  /// Decided from the same rectangles the widgets lay out by: keep only panes
  /// genuinely on that side, then take the one whose centre lies closest to the
  /// focused pane's own centre along the perpendicular axis — so moving right
  /// from a tall pane meets whichever neighbour sits level with it.
  String? neighbour(Direction direction) {
    final rects = paneRects();
    final from = rects[focusedId];
    if (from == null) return null;

    String? best;
    var bestOffset = double.infinity;

    for (final entry in rects.entries) {
      if (entry.key == focusedId) continue;
      final to = entry.value;

      if (!_liesBeyond(to, from, direction)) continue;

      final offset = _offsetAcross(to, from, direction);
      if (offset < bestOffset) {
        bestOffset = offset;
        best = entry.key;
      }
    }

    return best;
  }

  /// Moves one divider of one split, taking share from one side and giving it
  /// to the other. [delta] is a fraction of that split's own extent.
  ///
  /// Identity is by reference: [split] is the node the dragged divider belongs
  /// to, which the widget already holds. Only that node's ratios change.
  Workspace resizeSplit({
    required LayoutNode split,
    required int dividerIndex,
    required double delta,
  }) {
    return Workspace(
      root: _resized(root, split, dividerIndex, delta),
      focusedId: focusedId,
      collapsedIds: collapsedIds,
    );
  }

  static LayoutNode _resized(
    LayoutNode node,
    LayoutNode target,
    int dividerIndex,
    double delta,
  ) {
    if (node is PaneNode) return node;
    final split = node as SplitNode;
    if (identical(split, target)) {
      return SplitNode(
        axis: split.axis,
        children: split.children,
        ratios: _tradeRatios(split.ratios, dividerIndex, delta),
      );
    }
    return SplitNode(
      axis: split.axis,
      children: [
        for (final child in split.children)
          _resized(child, target, dividerIndex, delta),
      ],
      ratios: split.ratios,
    );
  }

  /// Moves [delta] of share from the ratio at [dividerIndex] to the one just
  /// after it, clamping both sides so neither drops below [minPaneRatio].
  static List<double> _tradeRatios(
    List<double> ratios,
    int dividerIndex,
    double delta,
  ) {
    final traded = [...ratios];
    final before = traded[dividerIndex];
    final after = traded[dividerIndex + 1];
    final room = before + after;
    final moved = (before + delta).clamp(minPaneRatio, room - minPaneRatio);
    traded[dividerIndex] = moved;
    traded[dividerIndex + 1] = room - moved;
    return traded;
  }

  static void _fill(
    LayoutNode node,
    PaneRect within,
    Map<String, PaneRect> into,
  ) {
    if (node is PaneNode) {
      into[node.sessionId] = within;
      return;
    }

    final split = node as SplitNode;
    var offset = 0.0;
    for (var i = 0; i < split.children.length; i++) {
      final share = split.ratios[i];
      final child = switch (split.axis) {
        SplitAxis.row => PaneRect(
          left: within.left + offset * within.width,
          top: within.top,
          width: within.width * share,
          height: within.height,
        ),
        SplitAxis.column => PaneRect(
          left: within.left,
          top: within.top + offset * within.height,
          width: within.width,
          height: within.height * share,
        ),
      };
      _fill(split.children[i], child, into);
      offset += share;
    }
  }

  static LayoutNode? _without(LayoutNode node, String sessionId) {
    if (node is PaneNode) {
      return node.sessionId == sessionId ? null : node;
    }

    final split = node as SplitNode;
    final kept = <LayoutNode>[];
    final keptRatios = <double>[];
    for (var i = 0; i < split.children.length; i++) {
      final survivor = _without(split.children[i], sessionId);
      if (survivor != null) {
        kept.add(survivor);
        keptRatios.add(split.ratios[i]);
      }
    }

    if (kept.isEmpty) return null;
    if (kept.length == 1) return kept.single;
    return SplitNode(
      axis: split.axis,
      children: kept,
      ratios: _renormalized(keptRatios),
    );
  }

  /// The kept ratios, scaled so they sum to 1 again.
  ///
  /// Each survivor keeps its original share relative to the others — when
  /// nothing was removed the ratios already sum to 1, so this is a no-op;
  /// when a sibling was removed, the survivors share out its space in
  /// proportion to the sizes they already held.
  static List<double> _renormalized(List<double> ratios) {
    final sum = ratios.fold(0.0, (total, ratio) => total + ratio);
    return [for (final ratio in ratios) ratio / sum];
  }
}

/// [count] equal shares, summing to 1.
List<double> evenRatios(int count) =>
    List<double>.filled(count, 1 / count, growable: false);

/// The least share a pane may be dragged down to, so it can never vanish
/// behind its own divider.
const minPaneRatio = 0.05;
