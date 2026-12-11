import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/workspace.dart';

Workspace _docked(DockEdge edge) => Workspace.single(
  'a',
).dock(paneId: linkPaneId, edge: edge, share: linkPaneShare);

void main() {
  group('dockedEdge', () {
    test('names the top for a pane docked there', () {
      const expected = DockEdge.top;

      expect(_docked(DockEdge.top).dockedEdge(linkPaneId), expected);
    });

    test('names the bottom for a pane docked there', () {
      const expected = DockEdge.bottom;

      expect(_docked(DockEdge.bottom).dockedEdge(linkPaneId), expected);
    });

    test('names no edge once the pane has moved in among the others', () {
      const DockEdge? expected = null;
      final moved = _docked(
        DockEdge.top,
      ).split(axis: SplitAxis.row, newSessionId: 'b');

      expect(moved.dockedEdge(linkPaneId), expected);
    });
  });

  group('restoreLinkPane', () {
    test('docks the Link pane when it was left open', () {
      const expected = DockEdge.bottom;

      final restored = restoreLinkPane(
        Workspace.single('a'),
        open: true,
        edge: DockEdge.bottom,
      );

      expect(restored.dockedEdge(linkPaneId), expected);
    });

    test('keeps the terminal focused, as a fresh window does', () {
      const expected = 'a';

      final restored = restoreLinkPane(
        Workspace.single('a'),
        open: true,
        edge: DockEdge.top,
      );

      expect(restored.focusedId, expected);
    });

    test('leaves the window alone when it was left closed', () {
      final workspace = Workspace.single('a');

      final restored = restoreLinkPane(
        workspace,
        open: false,
        edge: DockEdge.top,
      );

      expect(restored, same(workspace));
    });
  });

  group('moveLinkPane', () {
    test('moves the Link pane to the other edge', () {
      const expected = DockEdge.bottom;

      final moved = moveLinkPane(_docked(DockEdge.top), to: DockEdge.bottom);

      expect(moved.dockedEdge(linkPaneId), expected);
    });

    test('keeps every terminal pane', () {
      const expected = {'a', linkPaneId};

      final moved = moveLinkPane(_docked(DockEdge.top), to: DockEdge.bottom);

      expect(moved.sessionIds.toSet(), expected);
    });

    test('brings a pane moved in among the others back to an edge', () {
      const expected = DockEdge.top;
      final among = _docked(
        DockEdge.bottom,
      ).split(axis: SplitAxis.row, newSessionId: 'b');

      final moved = moveLinkPane(among, to: DockEdge.top);

      expect(moved.dockedEdge(linkPaneId), expected);
    });
  });

  group('linkOpenChange', () {
    test('notes the pane opening', () {
      const expected = true;

      final changed = linkOpenChange(
        const Settings(),
        open: true,
        remember: true,
      );

      expect(changed?.linkOpen, expected);
    });

    test('writes nothing when the state is already noted', () {
      const Settings? expected = null;

      final changed = linkOpenChange(
        const Settings(linkOpen: true),
        open: true,
        remember: true,
      );

      expect(changed, expected);
    });

    test('writes nothing for a window that does not remember', () {
      const Settings? expected = null;

      final changed = linkOpenChange(
        const Settings(),
        open: true,
        remember: false,
      );

      expect(changed, expected);
    });
  });

  test('moveLinkPane leaves a window holding only the Link pane as it is', () {
    final lone = Workspace.single(linkPaneId);

    final moved = moveLinkPane(lone, to: DockEdge.bottom);

    expect(moved, same(lone));
  });
}
