# Orthanc

A Flutter desktop app for **Windows and macOS** that holds several embedded
terminals in one window — split by hotkey, each running its own shell, so a
handful of [Claude Code](https://claude.com/claude-code) sessions can be watched
and directed side by side, the way its namesake tower watches over Middle-earth
through a palantír.

To be exact about what it does on launch: **each pane starts a shell**, not
`claude` itself. You type `claude` in the pane, as you would in any terminal.
The shell is chosen per platform by default and can be changed in Settings.
Linux is not supported.

![Orthanc with sample data: panes split by hotkey, a finished pane turning yellow, a block copied with one click, panes rearranged by dragging, then the Link and Git panes](docs/images/orthanc-highlights.gif)

## Status: shipping

Fifty-one tagged releases stand, `v1.0.0` through `v1.23.1`, for
both platforms. Milestones 0 and 1 are complete and walked by hand
on macOS and Windows alike. `flutter test` runs 1,481 tests, 10 of them
macOS-only and skipped on Windows.

Everything since Milestone 1 has been ordinary feature work.

## What it does

- **Many sessions in one window**, as tmux-style split panes arranged by hotkey.
  The layout is an immutable tree; splitting, closing and moving focus each
  return a new one.
- **Pane titles that follow the program.** A session's bar shows what the
  running program last announced (Claude Code sets its title via OSC 0) beside
  its current activity. `bash` and `zsh` get a title-on-prompt hook installed so
  their panes name themselves too; any other shell is left alone.
- **Collapse and rename.** A pane can be folded down to its bar alone and
  restored, and can carry a manual name the running program cannot overwrite.
- **A configurable startup executable.** The shell each session spawns is
  detected per platform by default and can be overridden in Settings
  (`Cmd+,` on macOS, or the title-bar menu on Windows); the path is validated
  before it is saved and persists to a JSON file under application support.
- **Terminal appearance settings.** Color scheme and font family/size are
  picked in the same Settings dialog, with a live preview, and apply to every
  open pane immediately on Save.
- **Clickable hyperlinks.** OSC 8 links emitted by a program render underlined
  and open on `Cmd`/`Ctrl`+click — `http` and `https` only, since OSC 8 lets a
  program claim any scheme and launching those from untrusted terminal output is
  a real risk. Other schemes still underline; they simply do nothing.
- **Link previews, off by default.** Rest the pointer on an OSC 8 link for
  about 0.4 seconds and a small card shows the page's site name, title,
  summary and picture, read from its Open Graph tags; a page with no title
  gets no card. Fetching tells the linked site your IP address, so it is a
  Settings checkbox, **Preview links on hover**, and starts unchecked. Two
  lists beside it, **Never preview** and **Only preview**, one regular
  expression per line matched against the whole URL, decide which links may
  be fetched: Never wins, and a non-empty Only admits nothing else. Never is
  seeded with loopback, private-network, link-local and IPv6-loopback
  addresses. The same lists vet every redirect the fetch follows and the
  card's picture, so a page cannot steer the request to an address you ruled
  out. A page is read up to 256 KB within 3 seconds; a picture must be PNG,
  JPEG, GIF or WebP up to 1 MB. A page in a character set other than UTF-8 or
  Latin-1 may show garbled text.
- **Jira ticket cards.** With link previews on and Jira set up in Settings, a
  link to `https://<your-site>/browse/KEY-123` shows the ticket instead: key,
  type, title, status, priority, assignee and the start of its description,
  asked of Jira Cloud's REST API. A ticket key that is not a link, and Jira
  Server or Data Center, are not covered. Answers are reused for 60 seconds,
  and the Never and Only lists apply to ticket links too. To set it up, make an
  [API token](https://id.atlassian.com/manage-profile/security/api-tokens)
  (the plain kind, not "with scopes"), then enter the site URL, your email and
  the token in Settings; **Test connection** checks them. The token is kept in
  the macOS Keychain or by Windows' secure storage, never in `settings.json`,
  is filed by site host, and is sent only over https to that site — a redirect
  is not followed.
- **A focus you can see.** The focused pane carries a dimmed accent bar and
  border; a pane that finishes a burst of activity while unfocused fills its
  bar and frames its body in a dimmed palette-yellow until it is looked at,
  content-blind by design — it reacts to how often the title changes, never
  to what it says. A program that reports its own status (next) is not guessed
  at this way.
- **Agent status in the pane bar.** A program that speaks the
  [Program Status Protocol](https://www.superlogical.com/rex/docs/build/program-status)
  (OSC 7501), as Claude Code 2.1.295 and later does, shows ⏳ working,
  ❓ blocked, ✅ done or ❌ error at the left of its bar, with the state in
  words on hover, and why it is blocked or failed at the right. The working
  mark is a small ring that sweeps while the program is at work. An unfocused pane is highlighted
  when it becomes blocked, done or failed. Nothing to configure.
  A `working` or `blocked` left behind by a program that was killed is dropped
  at the next `bash`, `zsh` or `cmd` prompt. On Windows this relies on the
  ConPTY bundled by the `flutter_pty` fork; it does not report from inside
  tmux. A pane moved to another window
  shows no status until the program next reports one.
- **A Link pane that pictures every session at once.** `Cmd+Shift+L`
  (`Ctrl+Shift+L` on Windows) docks it full width along the top or bottom
  edge, drawing each session's status as one figure in a scene; clicking a
  figure focuses its pane. Eleven themes — Heartbeat, Sequencer, Neural Link,
  City at Night, Night Sky, Village, Warp Drive, Power Grid, Night Train,
  Night Road and Cat — are switched from its bar menu or with `[` and `]` while it
  holds focus.
- **A Git pane that shows where each agent is working.** `Cmd+Shift+G`
  (`Ctrl+Shift+G` on Windows) docks it along the right edge; its bar menu
  moves it to another. The upper half lists each repository, its worktrees,
  and the sessions in each; worktrees with no session fold into one line. The
  lower half shows the chosen worktree's changed files with their line counts,
  and the last 100 commits of its branch and the main branch, with their
  branch lines.
  - The button in its bar switches between **Following** (the focused
    terminal) and **Working** (the agent at work, until it stops). Clicking a
    worktree pins it; clicking the button lets go. Double-clicking a session
    focuses its pane.
  - It only reads. Git runs with `--no-optional-locks`, every 2 seconds while
    an agent works and every 10 otherwise, and not at all while the pane is
    closed or collapsed, or the app is hidden.
  - A session is placed by the folder its shell last announced. A program that
    changes folder by itself, as Claude Code does on entering a worktree, can
    say so by writing the full path as UTF-8 text to the file named in
    `ORTHANC_FOLDER_FILE`, which every pane sets. Orthanc ships no hook that
    does this.
  - **Pull requests.** A worktree whose branch has an open GitHub pull request
    shows `#482` and a mark for its checks on its row — `✓` passing, `…`
    running, `✕` failing, nothing when it has none; a draft's number is
    dimmed, and `★` or `✎` says it is approved or has changes requested. The
    chosen worktree's lower half opens with `PR #482 · 5/6 checks ·
    approved`; a click on that line, or on the number on a row, opens it in
    the browser. A fork's request shows only on a worktree standing on its
    latest commit. It asks the GitHub CLI (`gh`, which must be installed and
    signed in) once a minute for each repository, and again when a push or
    fetch moves a remote branch — only while the pane is open; with no `gh`,
    no login or no GitHub remote, the line says why and nothing else changes.
    GitLab is not covered.
- **A status bar for what every pane shares.** A strip along the bottom of the
  window lists the servers running on this machine (a click opens one), what
  is left of each account's 5-hour and 7-day quota, and the weather, with a
  quote in whatever room they leave. A narrow window gives up the quote, then
  the weather, then the gauges, then moves servers to a `+N` menu; the quota
  numbers always stay. A Settings checkbox, **Show a quote in the status bar**,
  on by default, turns the quote off. Orthanc fetches none of it: a pane's
  programs write it as files in the directory named by `ORTHANC_STATUS_DIR`,
  in the format of [docs/status-files.md](docs/status-files.md), and until one
  does the bar says it has nothing to show, and the quote's room stays blank.
  A quota not updated for 15 minutes turns grey and shows its age.
- **A second window.** `Cmd+N` (macOS) or `Ctrl+N` (Windows) opens another OS
  window with its own independent workspace and pty sessions, sharing the same
  persisted settings as the first.
- **A quake-style drop-down terminal.** The **Quake Window** menu item starts
  a dedicated instance that answers `` Cmd+` `` (macOS) or `` Ctrl+` ``
  (Windows) from anywhere — snapped to the top edge of whichever screen the
  cursor is on, full width, half height by default or the last size it was
  resized to. Picking the menu item again
  summons the existing instance instead of opening a second one. Typing
  `exit` in its last pane hides the window rather than ending the process, so
  the hotkey survives it. macOS slides the window down, borderless — no
  title bar or traffic lights, so `Cmd+Q` is what ends the instance and
  releases the hotkey there — and hides it fully between summons, Dock icon
  intact. Windows shows/hides instantly, keeps its title bar (its close
  button ends the instance), and minimizes rather than hides, so the taskbar
  button survives too — there is no Windows slide, since the window's content
  is a swap-chain-backed surface `AnimateWindow` cannot capture. A Settings
  checkbox, **Start quake mode at login**, off by default, registers it as a
  login item — a `launchd` agent on macOS, a `Run` registry value on
  Windows.
- **Copy, Copy Path and Paste from a right-click menu**, reachable by gesture
  rather than a shell convention.
  - **Copy** — enabled only with an active selection.
  - **Copy Path** — the pane's current working directory, fed by the same
    shell prompt hook that names it in the pane bar; enabled once the shell
    has announced one, so it stays greyed out under a shell the hook does not
    cover (PowerShell, say) and before the first prompt is drawn.
  - **Paste** — always offered; a no-op with nothing on the clipboard. A
    file copied in Finder or Explorer is read as a file (see below), same
    as a drop. An image with no file behind it — a screenshot, or a picture
    copied from a browser or LINE — is saved to a temporary PNG and that
    path is written the same way. Only when the clipboard holds neither does
    it fall back to plain text.
  - Copy and Paste also answer to a keyboard chord (see *Key bindings*
    below) — on Windows, bound directly by Orthanc rather than left to the
    terminal engine's own keytab, which was unreliable there; on macOS,
    `Cmd+V` is rerouted through Orthanc's own code first so it can check
    the clipboard for a file before falling back to `xterm`'s own text
    paste.
- **Drag a file onto a pane, or copy one and paste it**, to write its path
  into that pane's terminal — as an `@`-reference when a running program
  owns the pane, so Claude Code reads the file and loads an image as image
  content rather than a filename; as a bare quoted path when the shell sits
  idle at its prompt. Several files join one per line, except under
  `cmd.exe`, which joins with spaces instead since it has no bracketed
  paste of its own. A dropped file lands in the pane under the cursor and
  takes focus, glowing while hovered; a pasted file lands wherever Paste
  already would. Under an unhooked shell (PowerShell, fish), every drop or
  paste reads as "a program owns this pane" — there is no announced prompt
  to tell the two cases apart. A copied web link is never mistaken for a
  file, even though macOS's own clipboard APIs can blur the two.
- **Copying keeps indentation.** A program that moves the cursor instead of
  printing spaces — Ink, behind Claude Code, does — leaves unwritten cells
  between its glyphs; those copy as spaces, so an indented command keeps its
  leading blanks. Blanks after a line's last character are trimmed, so a
  trailing `\` still continues the shell line.
- **Click-to-copy blocks.** A program that writes a block to
  `orthanc-copy/<name>` in the system temp folder and prints
  `⧉ copy:<name>` above it gets that line drawn as a yellow `⧉ Copy <name>`
  chip; a click copies the file exactly as written and the chip reads
  `✓ Copied` for about a second and a half. A name with a path separator, a
  leading dot or a Windows device name, a missing file, or a file that is
  not valid UTF-8 copies nothing.
- **Rearrange panes by dragging their bar**, the Link and Git panes'
  included. Dropping on another pane's centre swaps the two; dropping on an
  edge moves the pane to that side. On macOS a terminal pane can also be
  dragged out to another running Orthanc window, taking its live process and
  the tail of its scrollback with it; on Windows that drag simply cancels.
- **Small comforts.** A **Keyboard Shortcuts…** menu item (the app menu on
  macOS, the title-bar menu on Windows) lists every hotkey for the current
  platform. On macOS, Quit and `Cmd+Q` ask before closing. After an update,
  a one-time banner reads *Updated to v…* on the next launch.

### Key bindings

Each platform wears the scheme of the terminal already in use there — iTerm2 on
macOS, Windows Terminal on Windows.

|                     | macOS               | Windows        |
| ------------------- | ------------------- | -------------- |
| Split side by side  | `Cmd+D`             | `Alt+Shift+=`  |
| Split stacked       | `Cmd+Shift+D`       | `Alt+Shift+-`  |
| Move focus          | `Cmd+Alt+Arrow`     | `Alt+Arrow`    |
| Close pane          | `Cmd+W`             | `Ctrl+Shift+W` |
| Collapse / expand   | `Cmd+Shift+Enter`   | `Alt+Shift+Z`  |
| Open hyperlink      | `Cmd`+click         | `Ctrl`+click   |
| New window          | `Cmd+N`             | `Ctrl+N`       |
| Toggle quake window | `` Cmd+` ``         | `` Ctrl+` ``   |
| Copy                | `Cmd+C`             | `Ctrl+Shift+C` |
| Paste               | `Cmd+V`             | `Ctrl+V`       |
| Enlarge text         | `Cmd+=` or `Cmd++`  | `Ctrl+=`       |
| Shrink text        | `Cmd+-`             | `Ctrl+-`       |
| Reset text size     | `Cmd+0`             | `Ctrl+0`       |

The three text size chords change the font size held in Settings, so every pane
and window follows and it survives a restart; holding one repeats it. The number
pad's keys work too.

Every binding demands exactly its own modifiers and no others, save that
enlarging also accepts `Shift`, for the `+` sign; anything not
listed reaches the terminal untouched. `Ctrl+D` is bound on neither platform: it
is EOF, and would kill a session rather than split one. The quake toggle is the
one row here that is not scoped to Orthanc: it is a system-wide hotkey,
claimed only while a quake instance runs, and consumed globally — including
inside the quake window's own terminal. Copy and Paste are the one row where
the two platforms differ in more than the chord: on Windows the binding is
Orthanc's own, ahead of the terminal, for both — and Paste answers to
`Ctrl+Shift+V` as well as `Ctrl+V`, as in Windows Terminal, at the cost of the
terminal's own `Ctrl+V` (readline's quoted-insert, Vim's visual block). On
macOS, Copy is still `xterm`'s own keyboard handling underneath, untouched —
but Paste is not: `xterm`'s `TerminalView` hard-codes its own Cmd+V handler
with no override slot, so Orthanc reroutes the key through a custom shortcut
map and its own `Actions` widget to check the clipboard for a file first,
falling back to `xterm`'s own text-paste behavior only when there isn't one.

## How it works

- [`flutter_pty`](https://pub.dev/packages/flutter_pty) spawns a process behind
  a pseudo-terminal (`forkpty` on macOS, ConPTY on Windows) and streams its raw
  output.
- [`xterm`](https://pub.dev/packages/xterm) (xterm.dart) parses that output as a
  real terminal — ANSI escapes, cursor positioning, resizing — and renders it,
  forwarding keyboard input back to the spawned process.
- [`desktop_drop`](https://pub.dev/packages/desktop_drop) delivers a dropped
  file's path and the pointer's position.
- [`pasteboard`](https://pub.dev/packages/pasteboard) reads a file's real
  path off the system clipboard when one was copied there — Flutter's own
  `Clipboard` API is text-only and cannot see it. Together with
  `desktop_drop`, these are the two third-party runtime dependencies here
  that aren't forks Orthanc itself maintains (see *The pinned dependencies*
  below for those).

Around those two:

- `lib/session.dart` — one `Session` owns a pty, its `Terminal`, its focus node
  and its title notifiers. It outlives the widget that draws it, so a collapsed
  pane keeps running.
- `lib/pane_view.dart` — one pane: its bar, and the terminal beneath.
- `lib/workspace.dart`, `lib/layout_node.dart` — the immutable layout tree and
  the operations over it (split, close, focus, collapse, find a neighbour).
- `lib/split_view.dart`, `lib/workspace_view.dart` — render that tree, and
  intercept key presses ahead of the terminal.
- `lib/session_clipboard.dart` — copies a selection to, and pastes from, the
  system clipboard for a given session; called from the right-click menu,
  Windows' bound key press, and (via its own `Actions` override) macOS's
  `Cmd+V` alike. A file on the clipboard is checked before plain text, in
  whichever form `lib/dropped_paths_text.dart` decides — the same path
  `lib/session_drop.dart` writes a drop's paths through.
- `lib/link_preview_fetch.dart` — fetches a page, or a card's picture, with a
  timeout and a byte cap, remembers every answer, and follows redirects by
  hand so each hop can be vetted.
- `lib/link_preview_source.dart` — ties the user's Never and Only lists to
  that fetcher, so the page, each redirect and the picture all face them.
- `lib/jira_tickets.dart` — asks a Jira site for a ticket, or who a token
  signs in as, and reuses a ticket for 60 seconds.
- `lib/jira_tokens.dart` — keeps each site's API token in the operating
  system's secure storage.
- `lib/jira_link.dart` — decides whether a hovered link is a ticket Jira can
  be asked about.
- `lib/jira_draft.dart`, `lib/jira_section.dart` — the Jira fields in Settings:
  what is being edited, and how it is drawn.
- `lib/link_preview_hover.dart` — decides when a resting pointer earns a
  card, and drops any answer the pointer has since left behind.
- `lib/link_preview_card.dart` — the card and its loading line, and where
  they sit beside the link: below it, above it near the pane's bottom edge.
- `lib/copy_marker.dart`, `lib/copy_marker_chips.dart` — find a
  `⧉ copy:<name>` line in the terminal, read its file from the temp folder,
  and draw the chip over it.
- `lib/tool_pane.dart` — the bar, menu and drag the Link and Git panes share,
  and where each is docked.
- `lib/git_command.dart`, `lib/git_repository.dart`, `lib/git_view.dart` —
  run git, ask it about one folder, and gather the answers for every session
  into what the Git pane draws.
- `lib/git_watch.dart` — when git is asked again, and which worktree the pane
  is on.
- `lib/git_pane.dart`, `lib/git_tree_list.dart`, `lib/git_detail.dart`,
  `lib/git_commits.dart` — the Git pane, its two halves, and the commit graph.
- `lib/reported_folder.dart` — reads the folder a pane's program reports, and
  lets a change count once it has lasted 2 seconds.
- `lib/window_status.dart` — reads the status files a pane's programs write,
  and drops what is malformed or too old.
- `lib/status_watch.dart` — reads them every 5 seconds, keeping only the
  servers that answer.
- `lib/handoff_endpoint.dart` — where each running instance listens for a
  pane dragged out of another window, and which of those endpoints are
  still alive.
- `lib/launch_at_login.dart` — registers and removes quake mode as a login
  item on each platform.

Twenty-five files hold pure decisions with no I/O, which is why they carry the
bulk of the tests:

- `lib/program_status.dart` — reads an OSC 7501 status report, and words it
  for the pane bar.

- `lib/font_zoom.dart` — what a text size chord does to the saved font size.
- `lib/shell_command.dart` — resolves the shell's absolute path per platform,
  since a GUI app launched outside a shell does not inherit an interactive
  shell's `PATH`.
- `lib/pty_environment.dart` — what environment the spawned process gets, which
  differs per platform for the reason given under *History*.
- `lib/home_directory.dart` — where a pane starts and where its rc files live.
  Windows never sets `HOME`, so this prefers it only when it names a path
  Windows can actually use, and falls back to `USERPROFILE`.
- `lib/split_shortcuts.dart` — what a key press means to the app, or null to
  let the terminal have it.
- `lib/session_path.dart` — whether a pane's announced name is a working
  directory worth offering to copy, or a running program's own title.
- `lib/dropped_paths_text.dart` — the exact bracketed-paste text a file drop
  writes: quoted bare paths or `@`-references, joined for the pane's shell.
- `lib/pasted_file_paths.dart` — which of a clipboard paste's reported file
  paths are plausible enough to write into a pty; rejects a macOS web link
  that could otherwise be mistaken for one.
- `lib/terminal_clipboard_shortcuts.dart` — macOS's `Cmd+V`, rebound to check
  the clipboard for a file before `xterm`'s own text-paste handling, and
  `Cmd+C`, rebound to `copySelection` so a copy trims trailing blanks.
- `lib/hyperlink.dart` — which modifier opens a link, and which URI schemes are
  safe to launch.
- `lib/shell_prompt_hook.dart` — which shell an executable names, and the
  title-on-prompt hook to feed it.
- `lib/new_instance.dart` — the command that starts another instance of this
  app, per platform; the caller spawns it detached.
- `lib/quake_geometry.dart` — the quake window's frame for a given screen and
  a possibly-saved size: full width and half height by default, clamped to
  the screen, snapped to its top edge.
- `lib/link_preview.dart` — reads a page's Open Graph facts out of its HTML
  by regex, falling back from `og:*` to `twitter:*` to the plain tags.
- `lib/jira_ticket.dart` — which links are tickets on the configured site, and
  the card an issue's JSON makes.
- `lib/link_preview_policy.dart` — whether a link may be previewed at all,
  from the switch and the Never and Only lists; a line that is not a valid
  regex fails closed.
- `lib/selection_text.dart` — the text a selection copies as: unwritten
  cells between glyphs become spaces, trailing blanks are trimmed.
- `lib/handoff_offer.dart` — the versioned message a pane handoff sends
  ahead of its pty; a receiver on another version declines it.
- `lib/git_report.dart` — what to ask git, and how to read what it prints.
- `lib/git_graph.dart` — which lane each commit and branch line is drawn in.
- `lib/git_follow.dart` — which session the Git pane shows.
- `lib/status_fit.dart` — what of the status bar a window has room for.
- `lib/status_text.dart` — how the status bar words an age and a quota.
- `lib/handoff_scrollback.dart` — a pane's scrollback, capped to its tail
  and made safe to replay into the receiving window's terminal.

## Prerequisites

Built and tested against **Flutter 3.47.9 (stable), Dart 3.13.7**, pinned in
`.fvmrc`: with [fvm](https://fvm.app), run `fvm use` once and prefix commands
with `fvm` (`fvm flutter test`). Without fvm, match that version by hand if you
hit an SDK error. After switching from an older SDK, delete
`build/unit_test_assets`, or tests fail to load the `ink_sparkle` shader.

- **Windows** — Visual Studio 2022 with the *"Desktop development with C++"*
  workload. Flutter's Windows target builds native C++; the workload is not
  optional, and Build Tools alone will not do. Add the **C++ ATL** component
  too: `flutter_secure_storage` does not compile without it.
- **macOS** — Xcode with its command-line tools.
- **Both** — run `flutter doctor` first and clear anything it flags for your
  platform. Android and web toolchains are irrelevant here.

## Running it

```bash
flutter pub get
flutter run -d windows   # or: -d macos
```

The first build pulls two git-pinned forks (see *The pinned dependencies*) and
compiles native code, so expect it to be slow; later builds are quick.

## Developing

```bash
flutter analyze                      # expected: no issues
flutter test                         # the whole suite
flutter test test/workspace_test.dart   # one file
```

Pure decisions live in their own files with their own tests — that is the
convention to follow when adding behaviour, and why the suite is as large as it
is relative to the app. Anything touching a pty or a real terminal cannot be
covered there and has to be walked by hand.

**macOS note:** this app spawns arbitrary child processes (the whole point),
which macOS App Sandbox forbids — sandboxing is disabled in
`macos/Runner/*.entitlements` for exactly this reason. That rules out Mac App
Store distribution while sandboxed; direct/notarized distribution (the standard
path for terminal-emulator-style developer tools) is unaffected.

**On color:** Orthanc forwards the whole environment to a pane on Windows, but
withholds `NO_COLOR` along with `TERM` and `LANG`. Earlier versions passed it
through, so a pane opened from a parent that sets it — Claude Code does, for its
own subprocesses — came up colorless. That was never a deliberate policy: macOS
panes never saw `NO_COLOR` at all, since flutter_pty builds their environment
from a short allowlist that omits it. Windows now matches. A program inside a
pane that wants no color can still set `NO_COLOR` for itself.

## Tests

```bash
flutter test
```

1,481 tests across 101 files, 10 of them macOS-only and skipped elsewhere. The
pure decisions above are unit-tested directly, along with the layout tree,
title composition, and settings validation and (de)serialization; the pane
bar, the settings dialog and the link preview card carry widget tests, and
the fetcher is tested against a real server on the loopback interface. The
pty/terminal wiring itself can only be judged by actually running the app — see
the Milestone 0 plan's *Global Constraints* for why `flutter test`'s harness
cannot exercise it.

## Building a release

There is no CI workflow in this repository; the scripts below are written to run
either by hand or on an unattended runner configured elsewhere.

Each script fails on the first missing tool rather than part-way through, so
check its prerequisites before the first run.

Orthanc also checks for updates on launch, or on demand from **Check for
Updates…** in the app menu (Windows: the title-bar menu), and downloads them
automatically via Sparkle/WinSparkle — Sparkle shows its own one-time "install now?" consent
alert before applying — see [`docs/releasing.md`](docs/releasing.md) for the
one extra step this adds to the flow below: signing each artifact and
publishing it to the `appcast.xml` feed.

- **Windows** — `scripts/build_windows.ps1` builds a signed installer (via
  `installer/orthanc.iss`) and a raw zip. *Needs:* **Inno Setup 6** (`ISCC.exe`
  at its default path or on `PATH`), the **Windows SDK** (`signtool.exe` on
  `PATH`), and a code-signing certificate supplied through environment
  variables. `scripts/release_github.ps1` then uploads the artifacts to a GitHub
  Release — *needs* the `gh` CLI, authenticated — and skips silently unless the
  build sits on a `v*` tag.
- **macOS** — `scripts/publish_macos.sh` builds a signed, notarized DMG
  interactively. *Needs:* a **"Developer ID Application"** identity in the login
  keychain, Apple ID plus app-specific password for notarization, and `gh` for
  `--publish`. `scripts/ci_build_macos_dmg.sh` does the same unattended, taking
  the certificate and credentials from environment variables and building its
  own temporary keychain.
- **Icons** — `scripts/generate_app_icon.py` draws the app icon and writes every
  size both platforms consume, in place. It *is* the artwork's source; no vector
  file stands behind it. Requires Pillow.

**None of this is needed to run or develop the app** — only to cut a release.

## The pinned dependencies

`pubspec.yaml` overrides `xterm` and `flutter_pty` with forks, against five
defects. Each is documented beside its override.

1. **`xterm` misread private-marker SGR.** `CSI > Ps ; Ps m` — a keyboard-mode
   control, not a text style — was parsed as SGR, underlining the whole session.
   Proposed upstream as
   [#230](https://github.com/TerminalStudio/xterm.dart/pull/230).
2. **`xterm` omitted `viewId`** from its `TextInputConfiguration`. Flutter's
   Windows embedder rejects `TextInput.setClient` without it, so typing was dead
   on Windows. Proposed upstream as
   [#231](https://github.com/TerminalStudio/xterm.dart/pull/231).
3. **`xterm` dropped OSC 8 entirely** — only OSC 0/1/2 were special-cased, and
   hyperlinks fell through to `unknownOSC()`. The fork adds
   `Terminal.hyperlinkAt()` and a dedicated cell flag. Not filed upstream.
4. **`flutter_pty` did not quote its Windows command line.** Executable and
   arguments were joined into one string unquoted, so anything under a
   space-bearing path — Git for Windows' `C:\Program Files\Git\bin\bash.exe`
   among them — was misparsed by the child. It also wrote the executable twice.
   Not filed upstream.
5. **Windows' own ConPTY drops a terminal's replies to OSC queries**, so a
   program cannot learn what the terminal supports, and Claude Code never
   reported its status. The `flutter_pty` fork bundles Microsoft's
   redistributable ConPTY (x64, MIT) and falls back to the system's when it is
   absent.

## License

MIT — see [`LICENSE`](LICENSE). The pinned forks of `xterm` and `flutter_pty`
carry their own upstream licenses.

## History

### Milestone 0 — one session, both platforms

Milestone 0's only goal: one Claude Code session, launched from this app,
rendering and accepting input correctly on both macOS and Windows. See
[`docs/superpowers/specs/2026-07-20-orthanc-milestone-0-design.md`](docs/superpowers/specs/2026-07-20-orthanc-milestone-0-design.md)
for the design and
[`docs/superpowers/plans/2026-07-20-orthanc-milestone-0.md`](docs/superpowers/plans/2026-07-20-orthanc-milestone-0.md)
for the plan.

The Windows pass turned up three defects, none of them in ConPTY — the risk the
plan actually feared. The pty layer, rendering, resizing and escape handling all
worked on the first build. What did not:

1. **An `xterm` SGR parser bug** (found earlier, on macOS) — private-marker CSI
   sequences ending in `m` were misread as text styles, underlining the session.
2. **A missing `viewId`** in `xterm`'s text input configuration. Flutter's
   Windows embedder rejects `TextInput.setClient` without it, so the connection
   never attached and every printable character was dropped — while Enter and
   the arrow keys still worked, since those take a different path. macOS
   tolerates the omission via its implicit view.
3. **A POSIX-shaped environment allowlist.** `flutter_pty` builds the child's
   environment from scratch, copying only `LOGNAME`/`USER`/`DISPLAY`/`LC_TYPE`/
   `HOME`/`PATH`. On Windows that omits `SystemRoot`, without which a spawned
   executable loads no system DLLs and dies silently — `claude` was found,
   launched, and gone, with an empty stderr to show for it. See
   `lib/pty_environment.dart`.

The first two are fixed in the pinned `xterm` fork and proposed upstream; the
third is fixed here.

### Milestone 1 — many sessions as split panes

Milestone 1 made one window hold many sessions at once as tmux-style split
panes, arranged by hotkey — twelve tasks, of which the last was the manual
cross-platform walk. See
[`docs/superpowers/specs/2026-07-21-orthanc-milestone-1-design.md`](docs/superpowers/specs/2026-07-21-orthanc-milestone-1-design.md)
for the design and
[`docs/superpowers/plans/2026-07-21-orthanc-milestone-1.md`](docs/superpowers/plans/2026-07-21-orthanc-milestone-1.md)
for the plan, whose *State as of 2026-07-21* section records what the reviews
caught that the plan got wrong — including a `Session.dispose()` race against
its own pty, on the main path rather than a corner.
