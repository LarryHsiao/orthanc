import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/workspace.dart';

const _docked = 'docked';
const _share = 0.28;

List<String> _childIds(LayoutNode node) => [
  for (final child in (node as SplitNode).children)
    if (child is PaneNode) child.sessionId else '<split>',
];

void main() {
  test('docking at the top puts the pane above the whole tree', () {
    const expected = [_docked, 'a'];
    final workspace = Workspace.single('a');

    final docked = workspace.dock(
      paneId: _docked,
      edge: DockEdge.top,
      share: _share,
    );

    expect(_childIds(docked.root), expected);
  });

  test('docking at the bottom puts the pane below the whole tree', () {
    const expected = ['a', _docked];
    final workspace = Workspace.single('a');

    final docked = workspace.dock(
      paneId: _docked,
      edge: DockEdge.bottom,
      share: _share,
    );

    expect(_childIds(docked.root), expected);
  });

  test('the docked pane spans the full width, in a column', () {
    const expected = SplitAxis.column;
    final workspace = Workspace.single('a');

    final root =
        workspace.dock(paneId: _docked, edge: DockEdge.top, share: _share).root
            as SplitNode;

    expect(root.axis, expected);
  });

  test('the docked pane takes its share of the height', () {
    const expected = [_share, 1 - _share];
    final workspace = Workspace.single('a');

    final root =
        workspace.dock(paneId: _docked, edge: DockEdge.top, share: _share).root
            as SplitNode;

    expect(root.ratios, expected);
  });

  test('a split tree is kept whole beside the docked pane', () {
    const expected = [_docked, '<split>'];
    final workspace = Workspace.single(
      'a',
    ).split(axis: SplitAxis.row, newSessionId: 'b');

    final docked = workspace.dock(
      paneId: _docked,
      edge: DockEdge.top,
      share: _share,
    );

    expect(_childIds(docked.root), expected);
  });

  test('docking focuses the docked pane', () {
    const expected = _docked;
    final workspace = Workspace.single('a');

    final docked = workspace.dock(
      paneId: _docked,
      edge: DockEdge.top,
      share: _share,
    );

    expect(docked.focusedId, expected);
  });

  test('docking a pane already in the tree focuses it', () {
    const expected = _docked;
    final workspace = Workspace.single(
      'a',
    ).dock(paneId: _docked, edge: DockEdge.top, share: _share).focus('a');

    final again = workspace.dock(
      paneId: _docked,
      edge: DockEdge.bottom,
      share: _share,
    );

    expect(again.focusedId, expected);
  });

  test('docking a pane already in the tree leaves the tree as it was', () {
    final workspace = Workspace.single(
      'a',
    ).dock(paneId: _docked, edge: DockEdge.top, share: _share).focus('a');
    final expected = workspace.root;

    final again = workspace.dock(
      paneId: _docked,
      edge: DockEdge.bottom,
      share: _share,
    );

    expect(again.root, same(expected));
  });
}
