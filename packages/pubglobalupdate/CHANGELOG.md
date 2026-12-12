## 1.2.0+1

* After `--migrate` (and `uninstallPackage`), a hint to run `hash -r` in the shells opened before (bash, zsh:
  they keep the old path of the commands, "No such file or directory"); not on Windows
* `dart install` is the default tool: `--install` of a package without a configured tool installs it with
  `dart install` (it used `dart pub global activate`, now the legacy tool); `--default-tool activate` brings the old
  behavior back. Updates still use the tool that owns each package
* `dart install` descriptor values are quoted (`name@{path: '<path>'}`): a Windows path, a path with `, ` or `: `, or
  a ref read as a number (`1.0`) is passed as given
* `dart install` runs without `--overwrite`, which took over the executables of another package of the same name
* An update with `dart install` prints `updated: <package> <version> (was <version>)` only when the version changed
  (always with `-v`), as for `dart pub global activate`; it printed the bin path each time
* `--config-package --path` saves the path absolute
* New library `package:pubglobalupdate/pubglobalupdate_io.dart` for a tool or an app: the packages of both tools,
  the configs and settings, `updatePackage`, `uninstallPackage`, `installCommandLine`, `updateCommandLine`,
  `isValidPackageName`, `normalizeConfigPath`; the functions for one package take an optional process_run `Shell` and an `out` callback
* README and skills put `dart install` first (`dart install pubglobalupdate`)

## 1.1.3+1

* A saved config without a source no longer switches a package installed from git or a path to pub.dev
  on update or migrate
* `--dry-run` help fixed (`--config-*` and `--default-tool` still save); documentation and skills fixes

## 1.1.3

* A package that fails to update, install or migrate is reported on stderr and the other packages are still
  handled; the run ends with `failed: <packages>` and exit code 1 (it stopped at the first failure, unhandled
  exception)
* Documentation: README getting started, what an update does, commands, saved config, Dart API and common mistakes;
  skills up to date (dart install, git path and ref from the lock file, errors)

## 1.1.2

* Updating or migrating a git package without a saved config keeps its path in the
  repository and its ref, read from the lock file of the tool (pub global
  `pubspec.lock` or `dart install` app bundle); `--list` shows them

## 1.1.1

* `--doctor`, `--config-list` and `--package-list` no longer crash when no package
  config was ever saved
* An unreadable package config is reported on stderr and ignored instead of
  aborting the update; a hand written yaml config is read too

## 1.1.0+1

* `dart install` support (Dart 3.10+): packages installed with `dart install` are
  listed and updated (`dart install … --overwrite`) next to the activated ones
* Per package `tool` (`activate` or `install`) saved with `--config-package … --tool`,
  one-off with `--tool` on `--install`; `--default-tool` for the packages without one
  (resolution: command line, config, `hooks: true`, default, `activate`)
* `--install` honors the tool; `--migrate` moves a package to the other tool and
  saves it in the config; an update never moves a package, it prints the hint
* `--list [--all]` shows the packages of both tools, `--doctor` checks the bin
  directories, PATH order, duplicates, inactive bundles and configs
* Config gains `version` (hosted constraint, `--version-constraint`),
  `executables` (`-x`, activate only) and `hooks` (`--hooks`)
* Requires `process_run` 1.3.7 and `pub_semver`

## 1.0.5

* Moved to `packages/pubglobalupdate` in the repository (now a workspace). Activating
  from git needs `--git-path packages/pubglobalupdate`

## 1.0.4

* Add `pubglobalupdate-dart-api`, `pubglobalupdate-package-config` and `pubglobalupdate-update-packages` agent skills in `skills/`, installable with `dart run skills@ get`

## 1.0.3

* Requires dart 3.12

## 1.0.2+4

* Requires dart 3.11
* Add `--install` flag to force updating a configured package not installed yet

## 1.0.1+1

* Requires dart 3.7

## 1.0.0+1

* Make it 1.0.0
* Requires dart 3.5

## 0.5.4+2

* Allow saving a package config.
* Allow listing all packages configuration.

## 0.5.3

* Dart 3 support

## 0.5.2+1

* strict-cast and dart 2.18 support

## 0.5.1+1

* dart 2.14 lints

## 0.5.0

* nnbd support

## 0.4.3

* Dart 2.10 support without pub in the path

## 0.4.2+3

* Pedantic 1.9 support

## 0.4.0

* Dart2 support

## 0.3.3

* Add `implicit-cast: false` support

## 0.3.2

* Update dependencies to their latest version
* doc update

## 0.3.1

* Use process_run 0.5.0

## 0.3.0

* Initial version
