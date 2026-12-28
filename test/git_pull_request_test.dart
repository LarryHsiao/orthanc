import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:orthanc/git_pull_request.dart';
import 'package:orthanc/pr_status.dart';
import 'package:orthanc/settings.dart';
import 'package:orthanc/terminal_color_schemes.dart';

void main() {
  final theme = terminalThemeFor(TerminalColorScheme.dracula);

  test('passing is a green tick', () {
    final expected = ('✓', theme.green);

    expect(prMark(PrChecks.passing, theme), expected);
  });

  test('pending is a yellow ellipsis', () {
    final expected = ('…', theme.yellow);

    expect(prMark(PrChecks.pending, theme), expected);
  });

  test('failing is a red cross', () {
    final expected = ('✕', theme.red);

    expect(prMark(PrChecks.failing, theme), expected);
  });

  test('approved is a green star', () {
    final expected = ('★', theme.green);

    expect(prReviewMark(PrReview.approved, theme), expected);
  });

  test('changes requested is a red pencil', () {
    final expected = ('✎', theme.red);

    expect(prReviewMark(PrReview.changesRequested, theme), expected);
  });

  test('a review still owed, or none asked for, is not marked', () {
    final marks = [
      prReviewMark(PrReview.required, theme),
      prReviewMark(PrReview.none, theme),
    ];

    expect(marks, [null, null]);
  });

  test('no checks has no glyph', () {
    final Color expected = theme.foreground;

    final (glyph, color) = prMark(PrChecks.none, theme);

    expect((glyph, color), (null, expected));
  });
}
