import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/layout_node.dart';
import 'package:orthanc/link_pane.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/tool_pane.dart';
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

  group('restoreToolPane', () {
    test('docks the Link pane when it was left open', () {
      const expected = DockEdge.bottom;

      final restored = restoreToolPane(
        Workspace.single('a'),
        paneId: linkPaneId,
        share: linkPaneShare,
        open: true,
        edge: DockEdge.bottom,
      );

      expect(restored.dockedEdge(linkPaneId), expected);
    });

    test('keeps the terminal focused, as a fresh window does', () {
      const expected = 'a';

      final restored = restoreToolPane(
        Workspace.single('a'),
        paneId: linkPaneId,
        share: linkPaneShare,
        open: true,
        edge: DockEdge.top,
      );

      expect(restored.focusedId, expected);
    });

    test('leaves the window alone when it was left closed', () {
      final workspace = Workspace.single('a');

      final restored = restoreToolPane(
        workspace,
        paneId: linkPaneId,
        share: linkPaneShare,
        open: false,
        edge: DockEdge.top,
      );

      expect(restored, same(workspace));
    });
  });

  group('moveToolPane', () {
    test('moves the Link pane to the other edge', () {
      const expected = DockEdge.bottom;

      final moved = moveToolPane(
        _docked(DockEdge.top),
        paneId: linkPaneId,
        to: DockEdge.bottom,
        share: linkPaneShare,
      );

      expect(moved.dockedEdge(linkPaneId), expected);
    });

    test('keeps every terminal pane', () {
      const expected = {'a', linkPaneId};

      final moved = moveToolPane(
        _docked(DockEdge.top),
        paneId: linkPaneId,
        to: DockEdge.bottom,
        share: linkPaneShare,
      );

      expect(moved.sessionIds.toSet(), expected);
    });

    test('brings a pane moved in among the others back to an edge', () {
      const expected = DockEdge.top;
      final among = _docked(
        DockEdge.bottom,
      ).split(axis: SplitAxis.row, newSessionId: 'b');

      final moved = moveToolPane(
        among,
        paneId: linkPaneId,
        to: DockEdge.top,
        share: linkPaneShare,
      );

      expect(moved.dockedEdge(linkPaneId), expected);
    });
  });

  group('linkOpenChange', () {
    test('notes the pane opening', () {
      const expected = true;

      final changed = linkOpenChange(
        const Settings(),
        open: true,
        quake: false,
      );

      expect(changed?.linkOpen, expected);
    });

    test('writes nothing when the state is already noted', () {
      const Settings? expected = null;

      final changed = linkOpenChange(
        const Settings(linkOpen: true),
        open: true,
        quake: false,
      );

      expect(changed, expected);
    });

    test('notes the quake window apart from ordinary ones', () {
      const expected = (quake: true, ordinary: false);

      final changed = linkOpenChange(const Settings(), open: true, quake: true);

      expect((
        quake: changed?.quakeLinkOpen,
        ordinary: changed?.linkOpen,
      ), expected);
    });
  });

  test('moveToolPane leaves a window holding only the Link pane as it is', () {
    final lone = Workspace.single(linkPaneId);

    final moved = moveToolPane(
      lone,
      paneId: linkPaneId,
      to: DockEdge.bottom,
      share: linkPaneShare,
    );

    expect(moved, same(lone));
  });

  group('a side edge', () {
    for (final edge in [DockEdge.left, DockEdge.right]) {
      test('names the ${edge.name} for a pane docked there', () {
        final expected = edge;

        expect(_docked(edge).dockedEdge(linkPaneId), expected);
      });
    }

    test('takes its share of the width, and all of the height', () {
      const expected = (left: 0.7, width: 0.3, height: 1.0);

      final rect = Workspace.single('a')
          .split(axis: SplitAxis.row, newSessionId: 'b')
          .dock(paneId: gitPaneId, edge: DockEdge.right, share: 0.3)
          .paneRects()[gitPaneId]!;

      expect((
        left: rect.left,
        width: double.parse(rect.width.toStringAsFixed(6)),
        height: rect.height,
      ), expected);
    });
  });

  test('a window holding only the two tool panes holds no terminal', () {
    const expected = true;
    final workspace = Workspace.single(
      linkPaneId,
    ).dock(paneId: gitPaneId, edge: DockEdge.right, share: 0.3);

    expect(holdsOnlyToolPanes(workspace), expected);
  });
}
