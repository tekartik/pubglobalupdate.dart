# pubglobalupdate

A command (Linux, macOS, Windows) that updates all your global Dart tools at
once, keeping their source: hosted (pub.dev), git (with its path in the
repository and its ref) or a local path. It works with `dart install` (Dart
3.10+, AOT bundles, build hooks supported), the tool it uses by default, and
with the legacy `dart pub global activate`.

[![pub package](https://img.shields.io/pub/v/pubglobalupdate.svg)](https://pub.dev/packages/pubglobalupdate)

## Getting started

```sh
dart install pubglobalupdate

pubglobalupdate             # update every package of both tools
pubglobalupdate dhttpd      # only the packages named
pubglobalupdate --dry-run   # print the commands, run nothing
```

It needs `dart` on the `PATH`, and the `dart install` bin folder on the
`PATH` to find `pubglobalupdate` itself (`dart install` prints the folder to
add when it is not there). `dart pub global activate pubglobalupdate` works
too (the pub cache `bin` folder on the `PATH` then).

## What an update does

It lists the packages with `dart installed` and `dart pub global list`, then
runs again, for each one, the tool that installed it with the same source:

* hosted: the latest version (or the configured constraint);
* git: the same url, path in the repository and ref (read from the lock file
  of the tool, or from the saved config);
* path: the same folder.

| Source | `dart install` (default) | `dart pub global activate` (legacy) |
|---|---|---|
| hosted | `dart install dhttpd@^4.0.0` | `dart pub global activate dhttpd ^4.0.0` |
| git | `dart install "t@{git: {url: '<url>', ref: 'dev', path: 'packages/t'}}"` | `dart pub global activate --source git <url> --git-path packages/t --git-ref dev` |
| path | `dart install "t@{path: '/home/me/t'}"` | `dart pub global activate --source path /home/me/t` |

Each package prints an `updating:` line, then an `updated:` line when its
version changed (always with `-v`). A package that fails (a deleted folder, a
repository gone) is reported on stderr (`error: <package>: ...`) and the
others are still updated; the run then ends with `failed: <packages>` and
exit code 1.

## Commands

| Command | Does |
|---|---|
| `pubglobalupdate [<pkg>...]` | update all (or the named) packages |
| `--dry-run`, `-d` | print the commands only |
| `--verbose`, `-v` | show the commands output and every version |
| `--install <pkg>...` | install packages not installed yet (saved config, else hosted) |
| `--list [--all]` | the packages of both tools (`--all`: inactive `dart install` bundles too) |
| `--migrate <pkg>...` | move packages to the other tool (or `--tool`), the config is updated |
| `--doctor` | check the bin folders, the `PATH` order, duplicates and configs |
| `--config-package <pkg> ...` | save the source and tool of a package (see below) |
| `--config-read`, `--config-clear` | with `--config-package`: show or delete its config |
| `--config-list`, `--package-list` | all saved configs (and the settings), or their names |
| `--default-tool install\|activate` | the tool for packages without a configured one (`install` when not set) |

Run `pubglobalupdate --help` for every option.

## Saved config

A saved config wins over what the tools report. Use it for a package that
must come from a git branch, a sub folder of a repository, a local
checkout, or a given tool:

```sh
# git, sub folder and branch
pubglobalupdate --config-package process_run --source git \
  --git-url https://github.com/tekartik/process_run.dart \
  --git-path packages/process_run --git-ref master
# a local checkout, installed with the legacy dart pub global activate
pubglobalupdate --config-package my_tool --source path --path ~/dev/my_tool --tool activate
# then install it once, later updates use it too
pubglobalupdate --install my_tool
```

Other config options: `--version-constraint` (hosted), `-x`/`--executable`
(executables put on the `PATH`, `dart pub global activate` only: `dart
install` installs them all), `--hooks` (the package needs build hooks:
`dart install`). A path is saved absolute. The configs are json files in
`~/.config/tekartik/pubglobalupdate/config/<package>.yaml`
(`%APPDATA%\tekartik\...` on Windows, or under
`$TEKARTIK_PROCESS_RUN_USER_APP_DATA_PATH`).

The tool of an install is, in this order: `--tool`, the config, `hooks:
true` in the config (forces `install`), `--default-tool`, `install`. An
update always uses the tool that owns the package; when the config asks for
the other one it only prints a `--migrate` hint, nothing is uninstalled
without being asked.

## Dart API

`package:pubglobalupdate/pubglobalupdate_io.dart` (Dart VM) is the API of
a tool or an app: `listGlobalToolPackages` (the packages of both tools),
`readConfig`/`writeConfig`/`deleteConfig`, `readSettings`/`writeSettings`,
`installPackage`, `updatePackage`, `migratePackage`, `uninstallPackage`,
`installCommandLine`/`updateCommandLine`. The functions for one package take an
optional process_run `Shell` (where their commands and output go) and an
`out` callback for their progress lines:

```dart
import 'package:pubglobalupdate/pubglobalupdate_io.dart';

Future<void> main() async {
  for (final package in await listGlobalToolPackages()) {
    // Prints: dart install webdev (and the others)
    print(await updateCommandLine(package));
  }
}
```

`package:pubglobalupdate/pubglobalupdate.dart` exports `main` (the command
line), `activatePackage`, `installPackage`, `migratePackage` and
`PubGlobalTool`. The functions let the `ShellException` of a failing
command through (only the command line `main` goes on with the next
package).

## Common mistakes

* A package that is not installed yet is ignored by an update: use
  `--install`. Unknown names are ignored silently.
* Expecting an update to move a package from `dart pub global activate` to
  `dart install` (or back): use `--migrate`.
* After a `--migrate` (or a removal), a command of the package fails with
  "No such file or directory" in a shell opened before: bash and zsh
  remember where they last found a command. Run `hash -r` in that shell, or
  open a new one; pubglobalupdate prints this hint.
* A package activated from a path holding a space (`dart pub global
  activate --source path "/my dir/tool"`) is not read back correctly from
  `dart pub global list` and its update fails: save a config for it
  (`--config-package <name> --source path --path "/my dir/tool"`), the
  config wins. `dart install` has no such problem.
* Two packages with an executable of the same name: `dart install` refuses
  the second one (pubglobalupdate does not pass `--overwrite`), uninstall
  the other one first.
* Running the same activation from two tools at once (an update while a
  `run_ci` activates webdev): `dart pub global activate` may fail (exit
  66), run it again.

## Development

* Before commit, run the unit tests: `dart test`.
* Install from a local checkout: `dart install "pubglobalupdate@{path:
  '$PWD'}"` (or `dart pub global activate -s path .`).
* Install from git: `dart install "pubglobalupdate@{git: {url:
  'https://github.com/tekartik/pubglobalupdate.dart', path:
  'packages/pubglobalupdate'}}"`.
