# Battery Draw

Battery Draw extends the original [Omarchy 4.6 Power panel](https://github.com/omacom/omarchy/tree/v4.6.0/shell/plugins/panels/power). It keeps the stock icon-only mode, gauge, 24-hour chart, saver switches and power profiles. The chart reads the system's saved hourly tallies without writing to them.

Select **Battery Draw details** (or press `D` in the panel) for the live 10-minute graph, local journal, screen runtime and app activity. On a supported single battery, the stock switches and the 80/85/90/100% presets use the same existing TLP/sysfs helper.

Right-click the bar button to toggle a small charge percentage next to the battery icon.
When the system estimates remaining time on battery, it appears above the percentage as `H:MM`.
Live battery draw in watts appears next to the percentage during discharge, when UPower reports a rate.

**Version 1.12** uses a native Blood journal. [Build it before enabling the plugin](#build-and-install).

- Battery capacity, health, cycle count, remaining time, and power-profile controls.
- An observed capacity next to battery health: the median from recent discharge
  periods in the journal, in Wh and as a percentage of design capacity. This is
  an independent estimate because the controller may report a reset or inaccurate
  `energy_full`. Only discharges with at least a 20% charge drop and 5 minutes of
  data are used; charges are excluded because of losses.
- A 3-hour or 24-hour timeline of charge level, watts, charging and discharging
  periods, and active power profiles. The chart leaves gaps where no readings exist.
- Approximate screen-on, screen-off, and sleep time for recent periods on battery.
- **Apps → Now** compares active apps over a one-second CPU sample, refreshed every
  ten seconds only while viewing it, on AC or battery. 100% CPU means one busy core;
  the share bar uses all tracked app CPU as its denominator. Expand to see smaller consumers.
- **Last 15 minutes / Today** ranks accumulated CPU time during discharge and
  shows recorded battery energy for the whole laptop. **Now** shows the current
  laptop draw while discharging. Both rankings identify programs inside shared
  launcher and terminal scopes by their executables and known tool entry points.
  Nested cgroups contribute their member PIDs under the parent scope.
  Each group contributes its CPU time once. The journal tracks CPU deltas for
  surviving processes and counts newly observed processes only when they
  started after the last scan. For children that exit between scans, the panel
  shows the estimated portion of a waiting parent's time separately. This
  estimate uses Linux child CPU counters, deducts CPU already counted for
  disappearing descendants and is capped by the remaining group time.
  The original executable of a vanished child may be unknown. Missed tasks,
  rounding and older group totals can still leave unassigned CPU below the list.
  Per-app GPU activity and battery energy are unavailable.
- **Now** can show the script or module name and the current parent process for
  active Python tasks in shared launch scopes. For inline code it shows only the
  execution mode. Paths, script arguments, code and parent details stay out of
  the journal.
- **By category** shows where tracked CPU time went in any app time range.
  Open a category to see its apps. Categories group apps by their usual purpose,
  and the total includes activity outside the app ranking. Unidentified CPU time
  appears separately from named apps that have no category mapping.

## Build and install

The journal is a native Blood executable. The panel uses Quickshell/QML
and the existing charge helper uses Bash. Runtime dependencies include
SQLite, UPower, systemd (`busctl` and cgroup v2) and Hyprland. Python is
not required. The journal targets Linux x86-64.

Install [Blood 0.0.24](https://github.com/anomalyco/blood/releases/tag/v0.0.24)
and Clang 16+ with the SQLite development files (Arch packages `clang`
and `sqlite`). The installer uses `jq`, GNU coreutils and the Omarchy CLI.
Git contains only source files. Omarchy's plugin manager does not compile
the journal, so build it in a separate checkout.

```sh
git clone https://github.com/MultX/omarchy-battery-draw.git
cd omarchy-battery-draw
(cd blood && blood test --release && blood build -o ../battery-journal) &&
  omarchy plugin validate . && ./install-local.sh
```

After a successful first installation, run

```sh
omarchy-shell shell rescanPlugins
omarchy plugin enable mtx.battery-usage
```

### Updates and rollback

For a local installation, pull updates in the source checkout, repeat the
build and install steps, then run `omarchy-shell shell reloadPlugins`.
When migrating from the Python journal, run `omarchy restart shell` to
clear cached QML. The journal uses the existing SQLite database.

Version 1.11 starts a new Git history. Use a fresh clone for upgrades
from 1.10 or earlier. If the installed plugin directory is a Git checkout,
disable the plugin, save the directory outside the plugins folder and
follow the first installation steps. The installer refuses symlinks and
Git-managed plugin directories.

The installer stages the complete runtime and swaps it with an existing
local installation on the same filesystem. It keeps the old plugin in
the printed backup directory. To roll back, run the following with the
printed path and the default Omarchy config location:

```sh
mv -T --exchange --no-copy /path/to/backup/mtx.battery-usage ~/.config/omarchy/plugins/mtx.battery-usage
omarchy-shell shell reloadPlugins
```

## Local data

There is no telemetry or web server. The widget samples about once a minute
and on power-state or profile changes. Data is kept in
`${XDG_STATE_HOME:-$HOME/.local/state}/mtx.battery-usage/history.sqlite3` for up
to 30 days of recording. This includes battery readings, display state, and
app identifiers and CPU times. To compute CPU deltas, the journal also
keeps the boot ID, cgroup inode numbers, process IDs and start times locally.
Only the current baseline needs parent IDs, boot ticks and cumulative
wait counters. The historical rows retain the estimated child CPU time
per app.
The scanner reads Linux procfs for process attribution. Window titles,
executable paths and raw command lines are never written to the journal.
Disabling the widget leaves the local database in place.

Battery watts are for the whole laptop. Power-profile averages use recorded
discharge readings and are affected by workload and screen brightness.
Historical readings made before profile tracking was added remain unlabeled.

## Test

The compiled journal reads the existing database for `report` and
`timeline 3|24`. The `live-apps` command samples CPU for one second using an
in-memory database. Only `record` writes history. The optional `capacity`
command accepts one JSON array of internal sessions per line on stdin.

```sh
(cd blood && blood check && blood lint && blood test --release)
node tests/history.cjs
node tests/journal.cjs --live
```

The integration tests require Node 24+ with `node:sqlite` and use a temporary
state directory. Omit `--live` on machines without an active desktop session.
`blood bench` inside `blood/` measures only the capacity calculation.

Licensed under the [MIT License](LICENSE). `Panel.qml` and `Model.js` are derived from Omarchy's MIT-licensed Power plugin; see [LICENSE-OMARCHY](LICENSE-OMARCHY).
