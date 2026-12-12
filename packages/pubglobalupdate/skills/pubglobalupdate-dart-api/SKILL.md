---
name: pubglobalupdate-dart-api
description: >-
  Use when writing a Dart script, tool or desktop app that lists, updates,
  installs, configures, migrates or removes global Dart packages
  programmatically with `package:pubglobalupdate` (`pubglobalupdate_io.dart`:
  `listGlobalToolPackages`, `GlobalToolPackage`, `readConfig`,
  `writeConfig`, `PubGlobalPackageConfig`, `installPackage`,
  `updatePackage`, `migratePackage`, `uninstallPackage`;
  `pubglobalupdate.dart`: `main`, `activatePackage`,
  `PubGlobalTool`), or when pubglobalupdate appears in a pubspec
  dependencies section.
---

# pubglobalupdate Dart API

The package is first a command line tool; its library is VM only
(`dart:io`). `dart install` is the default tool, `dart pub global activate`
the legacy one.

## Guidelines

- Add it to `dependencies` (not `dev_dependencies`) when the code that calls
  it is a runnable script (`tool/`) or an app:

  ```yaml
  dependencies:
    pubglobalupdate: ">=1.2.0"
  ```

- Import `package:pubglobalupdate/pubglobalupdate_io.dart` (1.2.0+), the API
  of a tool or an app:
  - `listGlobalToolPackages({includeInactive, verbose, shell, err})`: the
    packages of `dart installed` and `dart pub global list` as
    `GlobalToolPackage` (`name`, `version`, `tool`, `source` `hosted`/`git`/
    `path`, `sourceValue` the git url or the path, `gitPath`, `gitRef` from
    the lock file, `active`, `toConfig({tool})`: the config of the same
    source).
  - `readConfig(name)`, `writeConfig(name, config)`, `deleteConfig(name)`,
    `listConfiguredPackages()`, `packagesConfigDirPath`: the saved
    `PubGlobalPackageConfig` (`package`, `source`, `gitUrl`, `gitPath`,
    `gitRef`, `path`, `version`, `tool`, `executables`, `hooks`;
    `commandLineFor(tool)`, `argsFor(tool)`, `toMap()`). `readSettings()`,
    `writeSettings(PubGlobalSettings(defaultTool: 'install'))`: the default
    tool.
  - `installPackage(name, {tool, ...})`, `updatePackage(globalToolPackage,
    {...})`, `migratePackage(name, {tool, ...})`, `uninstallPackage(name,
    {tool, ...})` (null tool: both): one package each.
    `installCommandLine(name, {tool})` and `updateCommandLine(package)` tell
    what an install or an update runs, without running it.
  - `isValidPackageName(name)`, `normalizeConfigPath(path)` (`~`
    expanded, absolute): to check what a config form gets.
- The functions for one package take `dryRun` (write the command only),
  `verbose`, an optional process_run `Shell` (`shell`: runs the commands,
  its `stdout`/`stderr` sinks get their output; default: a shell showing
  them when `verbose`) and `out` (`void Function(String line)`: the
  `installing:`, `updated:`, `hint:` lines; default: stdout). They let the
  `ShellException` of a failing command through: catch it to go on with the
  next package.
- From a Flutter desktop app, run them in a background isolate
  (`Isolate.run`, a `SendPort` for the lines): starting a process from the
  UI isolate freezes the window (tktoolsapp, Global Dart tools screen).
- `package:pubglobalupdate/pubglobalupdate.dart` exports `main` (the full
  command line: writes to stdout/stderr, may call `exit(1)` on invalid
  options, a failing package sets `exitCode` to 1), `activatePackage`,
  `installPackage`, `migratePackage` and `PubGlobalTool`. Everything under
  `lib/src/` is private API.
- `activatePackage(name, {dryRun, verbose, existingPackage, shell, out})`
  runs `dart pub global activate` (legacy tool) from the saved config, else
  `existingPackage` (a `PubGlobalPackage` of `package:dev_build`), else
  hosted. Prefer `installPackage`, which resolves the tool.
- Do not parse the printed `updated:` lines; compare the versions of
  `listGlobalToolPackages` before and after instead.

## Examples

Forward the command line from your own executable:

```dart
import 'package:pubglobalupdate/pubglobalupdate.dart' as pubglobalupdate;

Future<void> main(List<String> arguments) => pubglobalupdate.main(arguments);
```

Update the packages of a fixed list, the progress in your own log:

```dart
import 'package:process_run/shell.dart';
import 'package:pubglobalupdate/pubglobalupdate_io.dart';

Future<void> main() async {
  const wanted = {'webdev', 'dhttpd'};
  final shell = Shell(verbose: false);
  for (final package in await listGlobalToolPackages(shell: shell)) {
    if (!wanted.contains(package.name)) {
      continue;
    }
    try {
      await updatePackage(package, shell: shell, out: print);
    } on ShellException catch (e) {
      print('failed to update ${package.name}: ${e.message}');
    }
  }
}
```

Save a config, then show what an install runs:

```dart
await writeConfig(
  'my_tool',
  PubGlobalPackageConfig(
    package: 'my_tool',
    source: 'git',
    gitUrl: 'https://github.com/me/tools',
    gitPath: 'packages/my_tool',
    tool: PubGlobalTool.install.name,
  ),
);
print(await installCommandLine('my_tool'));
// dart install "my_tool@{git: {url: 'https://github.com/me/tools', path: 'packages/my_tool'}}"
```
