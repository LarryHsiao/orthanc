# Status files

What the status bar shows is written by the programs in the panes, as JSON
files in one directory. Every pane names that directory in
`ORTHANC_STATUS_DIR`. A version of Orthanc without a status bar does not set
the variable, so a program that finds it set may leave the same facts out of
its own output.

The directory may not exist yet; create it before writing. Write each file to
a temporary name in the same directory and rename it into place, so it is
never read half-written. Give the temporary name an ending other than `.json`.

Orthanc reads the files every 5 seconds. A file that is missing, malformed,
not UTF-8 or over 64 KB counts as not there. Every time is a whole number of
seconds since the Unix epoch.

## `quota-<id>.json`

One file per account. `<id>` is any text that keeps two accounts apart.

```json
{
  "account": "personal",
  "mark": "🏠",
  "updatedAt": 1798000000,
  "fiveHour": { "usedPercent": 18, "resetsAt": 1798007200 },
  "sevenDay": { "usedPercent": 56, "resetsAt": 1798300000 }
}
```

- `account` and `updatedAt` are required, and so is at least one window.
- `usedPercent` is a number; the bar shows what is left of 100.
- `mark` stands for the account in the bar; without it the name does.
- `resetsAt` is optional and shows in the tooltip.
- `updatedAt` is when the numbers were learnt. After 15 minutes they turn grey
  with their age beside them, and after 7 days they are dropped. Do not write
  the file when the numbers are not known.

## `servers.json`

```json
{ "servers": [{ "label": "📋 Board", "url": "http://localhost:10000/" }] }
```

Shown in this order. Only `http` and `https` on `localhost`, `127.0.0.1` or
`[::1]` are listed, and only while the port accepts a connection. An entry
with a blank `label` is skipped.

## `weather.json`

```json
{ "text": "☁️ 20°C 14km/h  🌇 17:09 🌕", "updatedAt": 1798000000 }
```

Shown as it is. Leave out terminal colour codes: they are not stripped.
Dropped 3 hours after `updatedAt`.

## `quote.json`

```json
{ "text": "So it begins. — Théoden", "updatedAt": 1798000000 }
```

A single line without terminal colour codes, shown dimmed in the room the rest of the bar leaves, with the
whole of it on hover. It is the first thing a narrow window gives up. Dropped 3
hours after `updatedAt`. Every pane writes to the same file, so rewrite it only
once it is some minutes old, or it changes with every pane that writes.
