# Changelog

All notable changes to Orthanc are recorded here.

The format follows [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/).

Releases before 1.1.18 are not recorded here; their notes are generated from
commit messages on each [GitHub Release](https://github.com/LarryHsiao/orthanc/releases).

## [Unreleased]

## [1.24.0] - 2026-12-30

### Added

- `Cmd+=`, `Cmd+-` and `Cmd+0` (`Ctrl` on Windows) enlarge, shrink and reset
  the terminal text in every pane.
- The status bar shows a quote where it has room, from `quote.json` in the
  status folder; hover to read all of it. A Settings checkbox turns it off.
- A Cat theme for the Link pane: a pixel cat lives on a wooden floor under
  the sessions' names. Each finished answer drops it a helping of kibble; one
  that took two minutes of work or more a fish or a ball of yarn, and one that
  took ten a mouse to hunt. It calls under the name of a session that waits
  for you, and takes fright when one fails. Each launch brings a cat of a
  coat drawn at random.

### Fixed

- A `⧉ copy:<name>` chip stays on its own line when new output scrolls the
  pane, and no longer cuts off the end of its label.

## [1.23.1] - 2026-12-28

### Fixed

- Programs that scroll their own full screen, such as Codex, now scroll under
  the mouse wheel and the trackpad in any pane.

## [1.23.0] - 2026-12-28

### Changed

- In the Git pane, a click on a pull request's number on a worktree row opens
  the request. The row also shows `★` when the request is approved and `✎`
  when changes are requested.
- Pull requests are asked for again as soon as a push or a fetch moves a
  remote branch, not only after a minute.

### Fixed

- A pull request from a fork no longer appears on your worktree merely because
  the two branches share a name.

## [1.22.0] - 2026-12-28

### Added

- A **Check for Updates…** item in the app menu (the title-bar menu on
  Windows) looks for an update on demand.
- The Git pane shows each worktree's open GitHub pull request: its number and
  the state of its checks on the row, and a line over the changes with the
  check count and review state that opens the request when clicked. It asks
  the GitHub CLI (`gh`) once a minute per repository, and only while the pane
  is open.

## [1.21.0] - 2026-12-23

### Added

- A status bar along the bottom of the window shows once what every session
  would otherwise repeat: local servers, each account's quota, and the
  weather. The programs in the panes supply it through files in the directory
  named by the new `ORTHANC_STATUS_DIR` variable; see `docs/status-files.md`.

## [1.20.0] - 2026-12-21

### Added

- The quake window remembers whether its Link and Git panes are open, and
  opens them again on the next launch. It keeps its own memory, so panes
  left open there do not open in ordinary windows. A settings file from an
  earlier version reads as closed.

### Fixed

- A pane running a slash command, such as `/minuial`, lost its folder name
  from the title. A title that begins with a slash and a word is no longer
  taken for a folder, so the folder stays in front of it.
- In Night Road, parked vehicles sat so close to the lane that they looked
  stopped in the road. The shoulder now lies deeper, and the gap between
  the lane and the parked vehicles is narrower.
- In Night Road, light from the street lamps swept across the shoulder, and
  parked vehicles brightened as lamps passed, so a stopped row still looked
  as if it were running. The shoulder now stands still.

## [1.19.1] - 2026-12-20

### Changed

- Night Train is drawn with more care. Carriages are taller, with curved
  roofs and vents, doors at each end, bellows between them and moonlight
  along their upper edge; their wheels stand on the rail and shrink on a
  crowded train so they no longer run together. A working carriage's belt
  line glows, and the locomotive's dims while no carriage works. Every
  carriage casts a shadow on the ballast, and lit windows and the headlamp
  pool their light on it. The locomotive gains a lit windscreen and roof
  equipment, and shows its speed larger on a panel with how many carriages
  draw power out of how many, leaving the panel off when the locomotive is
  too short to hold more than an ellipsis. Firs stand on the ridge, mist
  lies in the valleys, the town glows faintly over the far hills and the
  brightest stars twinkle with a cross of light.

### Fixed

- Resizing a pane on Windows could repeat the shell prompt. Orthanc now
  reports the cursor position counting from 1, as ConPTY expects.
- Long session names under a crowded Night Train could overlap the next
  carriage's name. Each name now keeps to its own carriage.

## [1.19.0] - 2026-12-18

### Added

- Night Road, a new Link pane theme: a convoy driving a road at night, one
  vehicle for each session, running 30 km/h faster for each working session
  as the street lamps and lane markings slide past. Each session drives one
  of 26 vehicles — cars, vans, a bus, a fire engine, a container truck, a
  WWII tank and a Cold War tank, a motorbike, a kick scooter and more —
  drawn at random once per launch and kept however often the pane is closed
  and opened. Only a working vehicle keeps to the lane, headlamps lit; each
  answer flashes its headlamps and kicks the convoy on a little. Every other
  vehicle pulls onto the shoulder and stops, those behind closing up: a
  blocked one blinks its hazard lamps, an idle one is dark, a failed one
  smokes from under its bonnet inside a flickering red outline, and a
  finished one's driver stands out on its far side having a smoke — a tank's
  commander sits up out of the hatch instead. A vehicle that starts working
  again rejoins at the tail of the convoy. The road is wet: it mirrors the
  lamps and catches each session's colour beneath its vehicle, and a vehicle
  brightens as it passes under a street lamp.
- A Git pane that shows where each agent is working, opened with
  `Cmd+Shift+G` on macOS and `Ctrl+Shift+G` on Windows. It docks along the
  right edge, can be moved to any other edge or dragged in among the panes,
  and is remembered between runs. It lists each repository, its worktrees and
  the sessions in each, over the chosen worktree's changed files with their
  line counts and the commits of its branch and the main branch, drawn with
  their branch lines. It follows the focused terminal or, as Working, the
  agent at work; clicking a worktree pins it. It only reads, and never
  changes a repository.
- Each pane sets `ORTHANC_FOLDER_FILE`, naming a file where a program can
  write the folder it has moved to, so the Git pane can follow an agent into
  another worktree. Orthanc does not ship a hook that writes it.

### Changed

- A pane can no longer be dragged between a window of this version and one of
  an earlier version; the drag is declined and the pane stays where it was.
- A pane's bar marks a working program with a small sweeping ring in place of
  the turning hourglass.

### Fixed

- The Link pane could be dragged only by the text of its title. Its whole bar
  now takes the drag.
- A pane's bar could leave out its folder when a program set the title before
  the shell had announced where it was. The folder now shows once the shell
  announces it.
- Input hints, such as Claude Code's, could not be seen on Solarized Dark and
  stood out more than typed text on Solarized Light. On both they are now
  visible and fainter than the text.

## [1.18.1] - 2026-12-15

### Fixed

- Session names in the Night Train, Night City, Power Grid and Warp Drive
  scenes were hard to read over their backgrounds, and Warp Drive's wide
  blurred shadows smeared the small text. Each name now sits on a small
  rounded plate in the theme's background colour, so it reads the same over
  any picture and on light and dark themes alike.

## [1.18.0] - 2026-12-15

### Added

- Night Train, a new Link pane theme: an electric train running through the
  night, one carriage behind the locomotive for each session, running 30 km/h
  faster for each working session as the hills, poles and sleepers slide
  past. A working carriage raises its pantograph to the wire and lights its
  windows; each answer throws sparks off the wire and kicks the train on a
  little. A blocked carriage blinks an amber lamp on its roof, a finished one
  keeps warm windows and a green tail lamp, an idle one is dark and a failed
  one goes dark inside a flickering red outline with smoke rising from its
  roof. The locomotive shows the speed and how many carriages draw power;
  under each carriage are its session's name and how many answers it has
  finished.

### Changed

- Warp Drive's ship has more body: two decks on its stern, lit from above
  with a spine, seams between the engines and a shadow beneath, and each
  nozzle in a metal ring. A working engine rolls rings of exhaust off it, a
  finished one keeps a larger green flame, an idle one goes fully dark and
  a failed one always shows a red ember under its sputter. Far stars stay
  in the sky when the ship is at rest, and a faint light at the point ahead
  brightens with speed. Names sit over the streaks with their own shadow
  instead of on a dark strip, and the hovered engine's name lights up. The
  warp factor is larger, over a bar that fills toward warp 10.

## [1.17.0] - 2026-12-15

### Changed

- Hovering a Jira ticket link now shows a card laid out for tickets: the
  type, key and a status pill coloured by its stage across the top, the
  summary over up to two lines, priority and assignee apart beneath it,
  and the site's name at the foot. The card that shows while the ticket
  loads names it.

## [1.16.0] - 2026-12-14

### Added

- Warp Drive, a new Link pane theme: a ship seen from behind, one engine
  for each session across its stern, flying one warp factor faster for each
  working session as the stars stream past. A working engine burns and
  flares on each answer, kicking the ship on a little; a blocked engine
  blinks a yellow ring, a finished one keeps a small green flame, an idle
  one is dark and a failed one sputters red sparks. Under each engine are
  its session's name and how many answers it has finished.
- Power Grid, a new Link pane theme: a city at night, one district for each
  session with its generator in the ground beneath. A working generator
  spins and lights its district fully, a beacon on its roof, and each
  answer surges white up its windows; a finished district is half lit, an
  idle one dim, a blocked one flickers yellow and a failed one goes dark
  with sparks. The more sessions work, the brighter the city and the warmer
  the glow over it.

## [1.15.0] - 2026-12-14

### Changed

- City at Night is now a building site. A working session's building wears
  scaffold and a crane swinging its hook; each answer is a floor the crane
  sets on the roof, its windows lighting one by one. A blocked crane stops
  and turns yellow, with a warning lamp and a flag; a finished building's
  crane comes down and its roof edge lights green; an idle one stays dim; a
  failed one goes dark and smokes. Buildings start three floors high, differ
  in width and roof, show their floor count where there is room, and no
  longer stop at 24 floors: the street is drawn smaller as it grows.
- Night Sky scatters a new sky each time it opens. Stars keep apart so their
  names no longer overlap, and a session joining or leaving moves no other
  star. Each star holds at most three lines, to near stars only, so the
  constellations stay figures instead of a web, and a new line shines
  brighter for a moment. A working star breathes and turns four slow rays, a
  blocked one sends out rings round its cross, a finished one stays bright
  with a glint instead of dimming, and an idle one is small and dim.
- Neural Link shows who is thinking and who answered after whom. Pulses run
  steadily in along a working session's wire; each answer draws a chord to
  the session that answered before it, at most twelve, each fading out after
  three minutes, instead of a growing web of random chords. A blocked
  neuron's wire turns yellow under its rings, a finished one stays bright
  instead of dimming, an idle one is small and dim, and neurons glide round
  the ring when a session joins or leaves.
- Heartbeat makes a blocked session hard to miss: its row blinks yellow like
  an alarm instead of being one more flat line, and a failed session's row
  turns faintly red. A working trace beats like a heart, a finished one
  beats slowly instead of fading, an idle one is a dim flat line, and names
  take their state's colour. Each row shows at its right how many answers
  the session has finished since the pane opened, ticking up with each
  spike, and faint lines keep the rows apart.
- Sequencer notes take their track's state colour instead of a rainbow by
  roster order, and fade out over ten minutes, so the brightest notes are the
  latest answers. A working track shows a record cursor riding the playhead,
  a blocked track's long note is as tall as a note and brighter, finished
  and idle tracks no longer look alike, names take their state's colour,
  and a track's light flashes as the playhead plays one of its notes.

## [1.14.0] - 2026-12-14

### Changed

- A pane’s status mark now sits left of its title. Why a program is blocked or
  failed stays at the right.
- The working hourglass now turns itself over now and then.

## [1.13.1] - 2026-12-14

### Changed

- Orthanc now needs macOS 12 or later.

### Fixed

- On macOS, closing a pane now ends its shell and the programs running in it,
  instead of leaving them running out of sight. A program that ignores the
  hang-up signal still keeps running. Windows behaves as before.
- A pane closed before its shell had started no longer starts one.

## [1.13.0] - 2026-12-14

### Changed

- The Village theme now rolls a new village at every launch and in every new
  window, with three to six buildings scattered round the square instead of
  standing in rows, each road finding its own way to the square. A villager
  whose trade has no building lodges in another's.

## [1.12.0] - 2026-12-11

### Added

- A Link pane that pictures every session reporting its status, docked full
  width along the top or bottom edge with Cmd+Shift+L (Ctrl+Shift+L on
  Windows) or the Link Pane menu item. Each finished answer leaves its mark,
  and clicking a session focuses its pane. Its bar title or a right click
  switches the theme, moves it to the other edge or closes it; `[` and `]`
  step through the themes while it holds focus. The theme, the edge and
  whether it was left open are remembered.
- Themes: Heartbeat, Sequencer, Neural Link, City at Night, Night Sky, and
  Village, where each session is a villager of one of twenty trades in a
  night village. Villagers work at their yards, walk errands to the well
  and stop where they stand when blocked; an answer piles goods at their
  door, a failed trade's house goes dark and smokes, and resting the
  pointer on a villager names it.

## [1.11.0] - 2026-12-10

### Added

- Agent status in the pane bar. A pane running Claude Code 2.1.295 or later
  shows `working`, `blocked: <reason>`, `done` or `error` at the right of its
  bar, with the full text on hover, and an unfocused pane is highlighted when
  it becomes blocked, done or failed. Nothing to configure. It does not report
  from inside tmux, and a pane moved to another window shows no status until
  the program next reports one.

### Changed

- On Windows, panes are now hosted by Microsoft's redistributable ConPTY,
  installed beside the app, in place of the one built into Windows, which
  never lets Claude Code learn that status is supported.

## [1.10.0] - 2026-12-05

### Changed

- On Windows, plain `Ctrl+V` now pastes, as in Windows Terminal, and does
  everything `Ctrl+Shift+V` does: a copied file pastes its path, and a copied
  image (a screenshot, an image from a browser or LINE) is saved as a PNG and
  its path pasted. `Ctrl+Shift+V` still pastes too. The terminal no longer
  receives plain `Ctrl+V`, so readline's quoted-insert and Vim's visual block
  are no longer reachable with it; in Vim, `Ctrl+Q` still starts a visual
  block.

## [1.9.0] - 2026-11-30

### Added

- Jira ticket cards. With link previews on, resting the pointer on a ticket
  link (`https://<your-site>/browse/KEY-123`) shows the ticket's key, type,
  title, status, priority, assignee and the start of its description. A
  ticket key that is not a link is not previewed, and only Jira Cloud is
  supported.
- Settings takes your Jira site URL, email and API token, with "Test
  connection" and "Remove". Create the token on Atlassian's API tokens page
  (the plain kind, not "with scopes"). The token is kept in the macOS
  Keychain or Windows' secure storage, never in the settings file, and is
  sent only over https to your site.
- Ticket links obey the same "Never preview" and "Only preview" lists as
  other links. A ticket is asked for again after 60 seconds, and a refused
  token or missing ticket is reported on the card.

## [1.8.0] - 2026-11-17

### Added

- Link previews. Rest the pointer on a link in a pane for about 0.4 seconds
  and a small card shows the page's site name, title, summary and picture,
  read from its Open Graph tags. It is off by default, because fetching the
  page tells the linked site your IP address; turn it on in Settings with
  "Preview links on hover". Only links a program marks as hyperlinks (OSC 8)
  are previewed, and clicking one still needs Cmd or Ctrl as before.
- Settings has two lists, "Never preview" and "Only preview", one regular
  expression per line. A link matching "Never" is never fetched, even if it
  also matches "Only"; when "Only" has entries, only links matching one are
  fetched. A line that is not a valid regular expression is rejected with
  its line number. "Never" starts out covering loopback, private-network,
  link-local and IPv6-loopback addresses, so a link to a local service is
  never fetched; you can edit or clear it.
- Every redirect the fetch follows, and the card's picture, is checked
  against the same lists, so a page cannot steer the request to an address
  you ruled out. A page is read up to 256 KB within 3 seconds; a picture must
  be PNG, JPEG, GIF or WebP up to 1 MB (SVG is not shown).
- Known limits: a page in a character set other than UTF-8 or Latin-1 may
  show garbled text on its card, and an address written as a bare decimal or
  hex number (`http://2130706433/`) is not covered by the starting "Never"
  list.

## [1.7.0] - 2026-11-10

### Added

- A `⧉ copy:<name>` line now shows as a yellow chip reading `⧉ Copy <name>`,
  drawn over the line so it reads as a button. It brightens under the
  pointer, and after a click that copied the block it reads `✓ Copied` in
  green for about a second and a half. The marker line, its name rules and
  the temp folder are unchanged, so programs and older builds need nothing.

### Fixed

- Dragging a pane out of the quake window into a standalone window failed
  whenever a dead instance's pid had been reused by another process: the
  sender offered the pane to that stale endpoint and it snapped back. It now
  tries each running Orthanc in turn, counts a process as an instance only if
  it runs Orthanc, and clears dead handoff sockets at startup. A handoff that
  fails mid-send no longer leaves the pane frozen.

## [1.6.0] - 2026-11-08

### Added

- Click a `⧉ copy:<name>` line in a pane to copy a code block to the
  clipboard exactly as its program wrote it. A program writes the block to
  `orthanc-copy/<name>` in the system temp folder and prints the marker above
  it; Orthanc shows a hand cursor over the marker and copies the file on a
  click. This avoids the indentation and hard line breaks that selecting a
  drawn block carries along. A name with a path separator, a leading dot or
  a Windows device name, a missing file, or a file that is not valid UTF-8
  copies nothing.

## [1.5.2] - 2026-11-05

### Fixed

- Copying a selection no longer carries spaces after a line's last
  character. A shell command ending in `\` pasted with trailing spaces after
  the backslash, which stops the shell treating it as a line continuation;
  those blanks are now trimmed. A space at a soft-wrap point inside the
  selection is kept. Cmd+C on macOS now copies the same way as the
  right-click menu and Ctrl+Shift+C on Windows.

## [1.5.1] - 2026-11-04

### Fixed

- Copying a selection from a pane running Claude Code keeps its indentation.
  Programs that move the cursor instead of printing spaces left cells the
  copy used to drop, so an indented command pasted with its leading spaces
  gone; those cells now copy as spaces, while blanks after a line's last
  character are still trimmed.

## [1.5.0] - 2026-09-16

### Added

- Copy an image with no file behind it — from LINE, a browser, or a
  screenshot tool — and paste it into a pane. The clipboard's raw image
  bytes are written to a temp PNG and handed to the pane the same way a
  dropped or clipboard-copied file already is, landing as an `@`-reference
  when a program owns the pane. A file on the clipboard still wins over an
  image, and an image still falls back to plain text if the clipboard holds
  neither.
- Copy a file in Finder or Explorer, then paste it into a pane — right-click
  Paste, Windows' `Ctrl+Shift+V`, or macOS's `Cmd+V` — and its real path
  lands the same way a drop would: `@`-referenced when a program owns the
  pane, bare-quoted when the shell sits idle. A copied web link is never
  mistaken for a file. Ordinary text still pastes as text, unchanged.
- Drag a file onto a pane to write its path into that pane's terminal — an
  `@`-reference when a running program (Claude Code, most likely) owns the
  pane, so an image drops in as image content rather than a filename;
  a bare quoted path when the shell sits idle at its prompt. Several files
  join one per line, except under `cmd.exe`, which has no bracketed paste
  of its own and joins with spaces instead so a multi-file drop can't run
  each line as a command. The pane under the cursor receives the drop and
  takes focus, and glows while hovered. Under PowerShell or fish — shells
  Orthanc has no title-on-prompt hook for — every drop is read as "a
  program owns this pane," since there is no announced prompt to tell the
  two cases apart.
- A `Copy Path` item in the right-click menu, copying a pane's current
  working directory — fed by the same shell prompt hook that already names
  it in the pane bar, so it is live under bash, zsh and `cmd.exe`, and
  greyed out under a shell the hook does not cover (PowerShell, say).
- `Ctrl+Shift+C` and `Ctrl+Shift+V` on Windows, bound directly by Orthanc
  ahead of the terminal engine, to copy the selection and paste.

### Fixed

- Keyboard copy and paste on Windows, unreliable through the terminal
  engine's own keyboard handling since the right-click Copy/Paste menu was
  added as a workaround for exactly this (see the `8771b58` commit that
  introduced it).

## [1.4.2] - 2026-08-22

### Fixed

- A stale native handoff plugin (`flutter_pty`'s Windows library missing a
  symbol its Dart bindings called) could throw before the window was ever
  shown, leaving the process running with no visible window. The failing
  call is now guarded — a mismatch there degrades cross-instance handoff
  instead of hiding the whole app.

## [1.4.1] - 2026-08-20

### Changed

- Cross-instance pane handoff — dragging a pane out of the window to another
  running Orthanc instance — is now explicitly disabled on Windows; the
  drag just cancels, the same as dropping on the divider gutter. macOS is
  unaffected.

## [1.4.0] - 2026-08-19

### Added

- Quake mode can now be set to start automatically at login. A checkbox in
  Settings registers the app as a login item — a `Run` registry value on
  Windows, a `launchd` agent on macOS — so a fresh boot has quake mode ready
  without opening it by hand first. Off by default.

## [1.3.0] - 2026-08-19

### Added

- A pane can now be dragged out of its window entirely and handed off to
  another running Orthanc instance — the live session, process and all,
  survives the move with no restart. The pane currently lands on the
  target window's focused pane rather than the exact drop point, and
  scrollback isn't carried across yet; both are planned. macOS only for
  now — Windows support is still in progress.

## [1.2.0] - 2026-08-18

### Added

- Panes can now be rearranged by dragging a pane's title label. Dropping
  onto another pane's centre swaps the two sessions in place, sizes staying
  with their slots. Dropping onto one of its edges instead lifts the
  dragged pane out and re-splices it in on that side — reordering within
  the same row or column, or splitting a new one, as the layout calls for.

## [1.1.18] - 2026-08-17

### Fixed

- A column holding a collapsed pane no longer leaves an empty strip along its
  bottom edge. The collapsed layout draws no dividers, yet was still reserving
  their space — four logical pixels per divider, so the gap grew with every
  split in that column.
- A column can no longer be reduced to nothing but pane bars over dead space.
  The last expanded pane in a column refuses to collapse, and closing a pane
  releases the collapse of any column it would have emptied.

[1.5.1]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.5.1
[1.5.0]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.5.0
[1.4.2]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.4.2
[1.4.1]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.4.1
[1.4.0]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.4.0
[1.3.0]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.3.0
[1.2.0]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.2.0
[1.1.18]: https://github.com/LarryHsiao/orthanc/releases/tag/v1.1.18
