library;

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:dev_build/package.dart';
import 'package:path/path.dart' as p;
import 'package:process_run/shell.dart';
import 'package:process_run/shell_run.dart';
import 'package:pubglobalupdate/src/config.dart';
import 'package:pubglobalupdate/src/dart_installed_package.dart';
import 'package:pubglobalupdate/src/io/global_tool_package.dart';
import 'package:pubglobalupdate/src/settings.dart';
import 'package:pubglobalupdate/src/tool.dart';
import 'package:pubglobalupdate/src/version.dart';

export 'package:pubglobalupdate/src/io/global_tool_package.dart'
    show GlobalToolPackage, listGlobalToolPackages;

/// App version.
final version = packageVersion;

/// Runs the `pubglobalupdate` command line with [arguments]: by default
/// updates every package of `dart pub global activate` and `dart install`.
///
/// A package that fails is reported on stderr and the others are still
/// handled, the exit code is then 1. Writes on stdout/stderr and may call
/// `exit(1)` on invalid options.
Future<void> main(List<String> arguments) async {
  final parser = ArgParser(allowTrailingOptions: true);
  parser.addFlag('help', abbr: 'h', help: 'Usage help', negatable: false);
  parser.addFlag('version', help: 'Display version', negatable: false);
  parser.addFlag('verbose', abbr: 'v', help: 'Verbose', negatable: false);
  parser.addOption(
    'config-package',
    help: 'Configure package source (using git url path and ref) and tool',
  );
  parser.addFlag(
    'config-read',
    help: 'Read package config (config-package options must be set)',
    negatable: false,
  );
  parser.addFlag(
    'config-clear',
    help: 'Clear package config (config-package options must be set)',
    negatable: false,
  );
  parser.addFlag(
    'config-list',
    help: 'List all package configuration and the settings',
    negatable: false,
  );
  parser.addFlag(
    'package-list',
    help: 'List all packages configured',
    negatable: false,
  );
  parser.addFlag(
    'install',
    help: 'Install package(s) not installed yet (saved config, else hosted)',
    negatable: false,
  );
  parser.addOption(
    'source',
    help: 'Config source',
    allowed: ['git', 'path', 'hosted'],
  );
  parser.addOption('git-url', help: 'Git url');
  parser.addOption('git-path', help: 'Git path');
  parser.addOption('git-ref', help: 'Git ref');
  parser.addOption('path', help: 'Path for path source');
  parser.addOption(
    'version-constraint',
    help: 'Config version constraint for a hosted source (^1.0.0)',
  );
  parser.addMultiOption(
    'executable',
    abbr: 'x',
    help: 'Config executable(s) to put on PATH (activate only)',
  );
  parser.addFlag(
    'hooks',
    help: 'Config: the package needs build hooks, so dart install',
    negatable: false,
  );
  parser.addOption(
    'tool',
    help:
        'The tool: install (dart install, the default) or activate (the legacy '
        'dart pub global activate). Saved with --config-package, one-off otherwise',
    allowed: PubGlobalTool.names,
  );
  parser.addOption(
    'default-tool',
    help:
        'Save the tool used for packages without a configured tool (install when not set)',
    allowed: PubGlobalTool.names,
  );
  parser.addFlag(
    'list',
    help: 'List the packages of both tools',
    negatable: false,
  );
  parser.addFlag(
    'all',
    help: 'With --list: include inactive dart install bundles',
    negatable: false,
  );
  parser.addFlag(
    'migrate',
    help:
        'Move package(s) to the other tool (or the one given by --tool or '
        'the config), keeping the config',
    negatable: false,
  );
  parser.addFlag(
    'doctor',
    help: 'Check the bin directories, PATH, duplicates and configs',
    negatable: false,
  );
  parser.addFlag(
    'dry-run',
    abbr: 'd',
    help:
        'Print the commands, run nothing (--config-* and --default-tool still save)',
    negatable: false,
  );
  final argResults = parser.parse(arguments);

  final help = argResults['help'] as bool;
  if (help) {
    stdout.writeln(
      'Update the global Dart tools (dart install and dart pub global activate)',
    );
    stdout.writeln();
    stdout.writeln('Usage: pubglobalupdate [<pkg1> <pkg2>...]');
    stdout.writeln();
    stdout.writeln('By default all packages are updated');
    stdout.writeln();
    stdout.writeln('Global options:');
    stdout.writeln(parser.usage);
    return;
  }

  final showVersion = argResults['version'] as bool;
  if (showVersion) {
    stdout.writeln('pubglobalupdate version $version');
    return;
  }

  final dryRun = argResults['dry-run'] as bool;
  final verbose = argResults['verbose'] as bool;
  final toolOption = PubGlobalTool.tryParse(argResults.option('tool'));

  var defaultTool = argResults.option('default-tool');
  if (defaultTool != null) {
    await writeSettings(PubGlobalSettings(defaultTool: defaultTool));
    stdout.writeln('default tool: $defaultTool');
    return;
  }

  var listConfig = argResults.flag('config-list');
  var listPackages = argResults.flag('package-list');
  if (listConfig || listPackages) {
    if (listConfig) {
      final settings = await readSettings();
      stdout.writeln(
        'settings: ${const JsonEncoder.withIndent('  ').convert(settings.toMap())}',
      );
    }
    for (var package in await listConfiguredPackages()) {
      if (listPackages) {
        stdout.writeln(package);
      } else {
        stdout.writeln('$package:');
        var config = await readConfig(package);
        if (config != null) {
          stdout.writeln(
            const JsonEncoder.withIndent('  ').convert(config.toMap()),
          );
        }
      }
    }
    return;
  }
  var configPackage = argResults['config-package'] as String?;
  if (configPackage != null) {
    var read = argResults.flag('config-read');
    if (read) {
      var config = await readConfig(configPackage);
      if (config != null) {
        stdout.writeln(
          const JsonEncoder.withIndent('  ').convert(config.toMap()),
        );
      }
      return;
    }
    var clear = argResults.flag('config-clear');
    if (clear) {
      await deleteConfig(configPackage);
      return;
    }
    var gitUrl = argResults.option('git-url');
    var gitPath = argResults.option('git-path');
    var gitRef = argResults.option('git-ref');
    var source = argResults.option('source');
    var path = argResults.option('path');
    if (source == 'git') {
      if (gitUrl == null) {
        stderr.writeln('git-url must be set');

        exit(1);
      }
    } else if (source == 'path') {
      if (path == null) {
        stderr.writeln('path must be set');

        exit(1);
      }
    } else if (source == 'hosted' || source == null) {
      // hosted is default
    } else {
      stderr.writeln('Invalid source $source');

      exit(1);
    }
    var executables = argResults.multiOption('executable');
    var config = PubGlobalPackageConfig(
      package: configPackage,
      // Read from any folder later.
      path: path == null ? null : normalizeConfigPath(path),
      source: source,
      gitUrl: gitUrl,
      gitPath: gitPath,
      gitRef: gitRef,
      tool: toolOption?.name,
      version: argResults.option('version-constraint'),
      executables: executables.isEmpty ? null : executables,
      hooks: argResults.flag('hooks') ? true : null,
    );

    await writeConfig(configPackage, config);

    return;
  }
  if (argResults.flag('config-read')) {
    stderr.writeln('config-package must be set');

    exit(1);
  }
  if (argResults.flag('config-clear')) {
    stderr.writeln('config-package must be set');

    exit(1);
  }

  if (argResults.flag('doctor')) {
    await doctor(verbose: verbose);
    return;
  }
  if (argResults.flag('list')) {
    final packages = await listGlobalToolPackages(
      includeInactive: argResults.flag('all'),
      verbose: verbose,
    );
    for (final package in packages) {
      stdout.writeln(package);
    }
    return;
  }

  final packages = argResults.rest;
  final install = argResults.flag('install');
  // A failing package is reported, the others are still handled.
  final failed = <String>[];
  Future<void> forPackage(String name, Future<void> Function() action) async {
    if (!await _runForPackage(name, action)) {
      failed.add(name);
    }
  }

  if (install) {
    for (var package in packages) {
      await forPackage(
        package,
        () => installPackage(
          package,
          tool: toolOption,
          dryRun: dryRun,
          verbose: verbose,
        ),
      );
    }
    _reportFailed(failed);
    return;
  }
  if (argResults.flag('migrate')) {
    if (packages.isEmpty) {
      stderr.writeln('--migrate needs package name(s)');
      exit(1);
    }
    for (var package in packages) {
      await forPackage(
        package,
        () => migratePackage(
          package,
          tool: toolOption,
          dryRun: dryRun,
          verbose: verbose,
        ),
      );
    }
    _reportFailed(failed);
    return;
  }

  final installed = await listGlobalToolPackages(verbose: verbose);
  for (final package in installed) {
    // Packages filtered?
    if (packages.isNotEmpty && !packages.contains(package.name)) {
      continue;
    }
    if (toolOption != null && package.tool != toolOption) {
      continue;
    }
    await forPackage(
      package.name,
      () => updatePackage(package, dryRun: dryRun, verbose: verbose),
    );
  }
  _reportFailed(failed);
}

/// Runs [action] for [packageName]: an error is written on stderr instead of
/// stopping the other packages. Returns false on error.
Future<bool> _runForPackage(
  String packageName,
  Future<void> Function() action,
) async {
  try {
    await action();
    return true;
  } catch (e) {
    var text = '$e';
    if (e is ShellException) {
      final errText = e.shellProcessResult?.errText.trim() ?? '';
      text = [e.message, if (errText.isNotEmpty) errText].join('\n');
    }
    stderr.writeln('error: $packageName: $text');
    return false;
  }
}

/// Lists the [failed] packages on stderr, exit code 1 when there is one.
void _reportFailed(List<String> failed) {
  if (failed.isNotEmpty) {
    stderr.writeln('failed: ${failed.join(' ')}');
    exitCode = 1;
  }
}

/// The package arguments of [tool], from the [config] if any, else
/// [fallbackArgs].
List<String> _toolArgs(
  PubGlobalTool tool,
  PubGlobalPackageConfig? config,
  List<String> fallbackArgs,
) => config?.argsFor(tool) ?? fallbackArgs;

/// The [config] to use to reinstall a package installed from
/// [installedSource] (`hosted`, `git`, `path`).
///
/// A config naming no source (only a tool, for example) would mean hosted:
/// it is ignored for a package installed from git or a path, so its source
/// is kept instead of switching to pub.dev.
PubGlobalPackageConfig? _configKeepingSource(
  PubGlobalPackageConfig? config,
  String installedSource,
) {
  if (config != null && config.source == null && installedSource != 'hosted') {
    return null;
  }
  return config;
}

/// The version of [packageName] installed and active with `dart install`
/// (`dart installed`, run quietly in the environment of [shell]), null when
/// not found.
Future<Version?> _dartInstalledVersion(Shell shell, String packageName) async {
  try {
    final result = await Shell(
      environment: shell.options.environment,
      verbose: false,
    ).runExecutableArguments('dart', ['installed']);
    for (final line in result.outLines) {
      final package = DartInstalledPackage.fromListLine(line);
      if (package != null && package.name == packageName && package.active) {
        return package.version;
      }
    }
  } catch (_) {
    // No version then.
  }
  return null;
}

/// Runs [tool] on the package arguments [args] with [shell], writes the
/// `installing:`/`updating:` line then the `installed:`/`updated:` one on
/// [out] (an update: only when the version changed, always when
/// [verbose]). A dry run writes the command line only.
Future<void> _runToolCommand(
  PubGlobalTool tool,
  List<String> args, {
  required String packageName,
  required bool installing,
  required bool dryRun,
  required bool verbose,
  required Shell shell,
  required void Function(String line) out,
  Version? existingVersion,
}) async {
  if (dryRun) {
    out(toolCommandLine(tool, args));
    return;
  }
  out('${installing ? 'installing' : 'updating'}: $packageName ($tool)');
  final result = await shell.runExecutableArguments(
    'dart',
    tool.dartArguments(args),
  );
  final done = installing ? 'installed' : 'updated';
  bool changed(Version? version) =>
      installing || verbose || version != existingVersion;
  if (tool == PubGlobalTool.activate) {
    for (final line in result.outLines) {
      final updatedPackage = PubGlobalPackage.fromActivatedLine(
        line,
        packageName,
      );
      if (updatedPackage != null && changed(updatedPackage.version)) {
        out('$done: $updatedPackage');
      }
    }
  } else {
    // `dart install` prints the executables (`Installed: <bin path>`), not
    // the version: read it from `dart installed`.
    final version = await _dartInstalledVersion(shell, packageName);
    if (changed(version)) {
      out(
        '$done: $packageName ${version ?? '?'}'
        '${!installing && existingVersion != null && version != existingVersion ? ' (was $existingVersion)' : ''}',
      );
    }
  }
}

/// The shell of the package functions: [shell] if given, else one showing
/// the commands and their output when [verbose].
Shell _shellOrDefault(Shell? shell, bool verbose) =>
    shell ?? Shell(verbose: verbose);

/// Activate package according its saved configuration if any
/// (`dart pub global activate` only, see [installPackage] for the tool
/// choice).
///
/// [shell] runs the command (default: a shell showing it when [verbose]),
/// [out] gets the progress lines (default: stdout).
Future<void> activatePackage(
  String packageName, {

  /// Set when updating
  bool? dryRun,
  bool? verbose,

  /// Resolved from command line
  PubGlobalPackage? existingPackage,
  Shell? shell,
  void Function(String line)? out,
}) async {
  dryRun ??= false;
  verbose ??= false;
  var savedConfig = await readConfig(packageName);
  final args =
      savedConfig?.activateArgs ??
      existingPackage?.activateArgs ??
      [packageName];
  await _runToolCommand(
    PubGlobalTool.activate,
    args,
    packageName: packageName,
    installing: existingPackage?.version == null,
    dryRun: dryRun,
    verbose: verbose,
    shell: _shellOrDefault(shell, verbose),
    out: out ?? _stdoutLine,
    existingVersion: existingPackage?.version,
  );
}

/// The tool for a first install of [packageName]: [tool] (command line),
/// else the config `tool`, else `install` when the config says `hooks`,
/// else the settings default, else `install`.
Future<PubGlobalTool> resolveTool(
  String packageName, {
  PubGlobalTool? tool,
  PubGlobalPackageConfig? config,
}) async {
  if (tool != null) {
    return tool;
  }
  final configTool = config?.toolOrNull;
  if (configTool != null) {
    return configTool;
  }
  if (config?.hooks == true) {
    return PubGlobalTool.install;
  }
  return (await readSettings()).defaultToolOrDefault;
}

/// The command line [installPackage] runs for [packageName] with [tool]
/// (see [resolveTool]): its saved config if any, else hosted.
Future<String> installCommandLine(
  String packageName, {
  PubGlobalTool? tool,
}) async {
  final config = await readConfig(packageName);
  final resolved = await resolveTool(packageName, tool: tool, config: config);
  return toolCommandLine(resolved, _toolArgs(resolved, config, [packageName]));
}

/// Install [packageName] with [tool] (see [resolveTool]) using its saved
/// config if any.
///
/// [shell] runs the command (default: a shell showing it when [verbose]),
/// [out] gets the progress lines (default: stdout).
Future<void> installPackage(
  String packageName, {
  PubGlobalTool? tool,
  bool? dryRun,
  bool? verbose,
  Shell? shell,
  void Function(String line)? out,
}) async {
  dryRun ??= false;
  verbose ??= false;
  final config = await readConfig(packageName);
  final resolved = await resolveTool(packageName, tool: tool, config: config);
  await _runToolCommand(
    resolved,
    _toolArgs(resolved, config, [packageName]),
    packageName: packageName,
    installing: true,
    dryRun: dryRun,
    verbose: verbose,
    shell: _shellOrDefault(shell, verbose),
    out: out ?? _stdoutLine,
  );
}

/// The command line [updatePackage] runs for [package]: the tool that owns
/// it, its saved config if any (a config without a source keeps a git or
/// path package), else the source it was installed from.
Future<String> updateCommandLine(GlobalToolPackage package) async {
  final config = await readConfig(package.name);
  return toolCommandLine(
    package.tool,
    _toolArgs(
      package.tool,
      _configKeepingSource(config, package.source),
      package.updateArgs,
    ),
  );
}

/// Update [package] with the tool that owns it. A config asking for the
/// other tool only prints a `--migrate` hint: nothing is uninstalled here.
///
/// [shell] runs the command (default: a shell showing it when [verbose]),
/// [out] gets the progress lines and the hint (default: stdout).
Future<void> updatePackage(
  GlobalToolPackage package, {
  bool? dryRun,
  bool? verbose,
  Shell? shell,
  void Function(String line)? out,
}) async {
  dryRun ??= false;
  verbose ??= false;
  out ??= _stdoutLine;
  final config = await readConfig(package.name);
  final wanted = config?.toolOrNull;
  if (wanted != null && wanted != package.tool) {
    out(
      'hint: ${package.name} is installed with ${package.tool.command} but '
      'configured for ${wanted.command}, run: '
      'pubglobalupdate --migrate ${package.name}',
    );
  }
  await _runToolCommand(
    package.tool,
    _toolArgs(
      package.tool,
      _configKeepingSource(config, package.source),
      package.updateArgs,
    ),
    packageName: package.name,
    installing: false,
    dryRun: dryRun,
    verbose: verbose,
    shell: _shellOrDefault(shell, verbose),
    out: out,
    existingVersion: package.version,
  );
}

/// Removes [packageName] from [tool] (`dart pub global deactivate` or
/// `dart uninstall`), from both tools when null. Its saved config is kept.
///
/// [shell] runs the commands (default: a shell showing them when
/// [verbose]), [out] gets a `removing:` line per tool (a dry run: the
/// command lines), then a hint to run `hash -r` in the shells opened before
/// (not on Windows). Lets the `ShellException` of a failing command through
/// (a package that is not installed with that tool).
Future<void> uninstallPackage(
  String packageName, {
  PubGlobalTool? tool,
  bool? dryRun,
  bool? verbose,
  Shell? shell,
  void Function(String line)? out,
}) async {
  await _uninstallPackage(
    packageName,
    tool: tool,
    dryRun: dryRun,
    verbose: verbose,
    shell: shell,
    out: out,
  );
  if (dryRun != true) {
    _shellHashHint(packageName, out ?? _stdoutLine);
  }
}

/// [uninstallPackage] without its hint (a move prints it once done).
Future<void> _uninstallPackage(
  String packageName, {
  PubGlobalTool? tool,
  bool? dryRun,
  bool? verbose,
  Shell? shell,
  void Function(String line)? out,
}) async {
  dryRun ??= false;
  verbose ??= false;
  out ??= _stdoutLine;
  shell = _shellOrDefault(shell, verbose);
  final tools = tool == null ? PubGlobalTool.values : [tool];
  for (final tool in tools) {
    final args = tool == PubGlobalTool.activate
        ? ['pub', 'global', 'deactivate', packageName]
        : ['uninstall', packageName];
    if (dryRun) {
      out('dart ${shellArguments(args)}');
    } else {
      out('removing: $packageName ($tool)');
      await shell.runExecutableArguments('dart', args);
    }
  }
}

/// Move [packageName] to [tool] (else the config tool, else the other
/// tool): remove it from its current tool, install it with the target using
/// the config if any (else the source reported by the list), then save the
/// tool in the config.
///
/// [shell] runs the commands (default: a shell showing them when
/// [verbose]), [out] gets the progress lines (default: stdout), then a hint
/// to run `hash -r` in the shells opened before (not on Windows), [err] why
/// nothing was done (default: stderr).
Future<void> migratePackage(
  String packageName, {
  PubGlobalTool? tool,
  bool? dryRun,
  bool? verbose,
  Shell? shell,
  void Function(String line)? out,
  void Function(String line)? err,
}) async {
  dryRun ??= false;
  verbose ??= false;
  out ??= _stdoutLine;
  err ??= _stderrLine;
  shell = _shellOrDefault(shell, verbose);
  final installed = (await listGlobalToolPackages(
    verbose: verbose,
    shell: Shell(environment: shell.options.environment, verbose: false),
    err: err,
  )).where((package) => package.name == packageName).toList();
  if (installed.isEmpty) {
    err('$packageName is not installed, use --install [--tool <tool>]');
    return;
  }
  final owners = installed.map((package) => package.tool).toSet();
  var config = await readConfig(packageName);
  final target =
      tool ??
      config?.toolOrNull ??
      (owners.length == 1 ? owners.first.other : null);
  if (target == null) {
    err(
      '$packageName is installed with both tools, pass --tool '
      '${PubGlobalTool.names.join('|')}',
    );
    return;
  }
  if (owners.length == 1 && owners.first == target) {
    out('$packageName is already installed with ${target.command}');
    return;
  }
  // Prefer a source from a package installed with the other tool.
  final from = installed.firstWhere(
    (package) => package.tool != target,
    orElse: () => installed.first,
  );
  for (final owner in owners) {
    if (owner != target) {
      await _uninstallPackage(
        packageName,
        tool: owner,
        dryRun: dryRun,
        verbose: verbose,
        shell: shell,
        out: out,
      );
    }
  }
  await _runToolCommand(
    target,
    _toolArgs(
      target,
      _configKeepingSource(config, from.source),
      from.argsFor(target),
    ),
    packageName: packageName,
    installing: true,
    dryRun: dryRun,
    verbose: verbose,
    shell: shell,
    out: out,
  );
  if (!dryRun) {
    config ??= from.toConfig(tool: target);
    await writeConfig(packageName, config.copyWith(tool: target.name));
    out('config: $packageName tool ${target.name}');
    _shellHashHint(packageName, out);
  }
}

/// After the executables of [packageName] moved or were removed: a shell
/// opened before (bash, zsh) remembers where it last found a command and
/// does not search the PATH again, it fails with "No such file or
/// directory" until `hash -r`. Nothing on Windows, whose shells do not.
void _shellHashHint(String packageName, void Function(String line) out) {
  if (!Platform.isWindows) {
    out(
      'hint: a shell opened before keeps the old path of the commands of '
      '$packageName ("No such file or directory"): run hash -r in it, or '
      'open a new one',
    );
  }
}

/// Checks the bin directories, PATH, packages present in both tools,
/// inactive bundles and configs.
Future<void> doctor({bool verbose = false}) async {
  final paths = dartToolPaths;
  final settings = await readSettings();
  stdout.writeln('default tool: ${settings.defaultToolOrDefault}');
  void bin(String title, String dir) {
    final index = paths.pathIndexOf(dir);
    stdout.writeln(
      '$title: $dir'
      '${index < 0 ? '  NOT on PATH' : '  on PATH (#$index)'}',
    );
  }

  bin('pub global bin', paths.pubCacheBinPath);
  bin('dart install bin', paths.dartInstallBinPath);
  final pubIndex = paths.pathIndexOf(paths.pubCacheBinPath);
  final installIndex = paths.pathIndexOf(paths.dartInstallBinPath);
  if (pubIndex >= 0 && installIndex >= 0) {
    stdout.writeln(
      pubIndex < installIndex
          ? 'a pub global binstub shadows a dart install executable of the '
                'same name'
          : 'a dart install executable shadows a pub global binstub of the '
                'same name',
    );
  }
  Set<String> executables(String dir) {
    final directory = Directory(dir);
    if (!directory.existsSync()) {
      return {};
    }
    return directory
        .listSync()
        .map((entity) => p.basenameWithoutExtension(entity.path))
        .toSet();
  }

  final both = executables(
    paths.pubCacheBinPath,
  ).intersection(executables(paths.dartInstallBinPath));
  if (both.isNotEmpty) {
    final sorted = both.toList()..sort();
    stdout.writeln(
      'executables in both bin directories (${both.length}): '
      '${sorted.join(' ')}',
    );
  }
  final packages = await listGlobalToolPackages(
    includeInactive: true,
    verbose: verbose,
  );
  final byName = <String, List<GlobalToolPackage>>{};
  for (final package in packages) {
    byName.putIfAbsent(package.name, () => []).add(package);
  }
  final configured = (await listConfiguredPackages()).toSet();
  for (final entry in byName.entries) {
    final tools = entry.value.map((package) => package.tool).toSet();
    if (tools.length > 1) {
      stdout.writeln(
        'package ${entry.key} installed with both tools: '
        '${entry.value.join(', ')}',
      );
    }
  }
  final inactive = packages.where((package) => !package.active).toList();
  if (inactive.isNotEmpty) {
    stdout.writeln(
      'inactive dart install bundles (${inactive.length}, '
      '`dart uninstall <package>` then install again to reclaim): '
      '${inactive.join(', ')}',
    );
  }
  for (final name in byName.keys) {
    if (!configured.contains(name)) {
      final package = byName[name]!.first;
      if (package.source == 'git') {
        stdout.writeln(
          'package $name installed from git without a config: an update '
          'takes the git path and ref of its pub global lock file',
        );
      }
    }
  }
  for (final name in configured) {
    if (!byName.containsKey(name)) {
      stdout.writeln(
        'config $name has no installed package (pubglobalupdate --install '
        '$name)',
      );
    }
  }
  stdout.writeln(
    '${packages.length} package(s): '
    '${packages.where((p) => p.tool == PubGlobalTool.activate).length} '
    'activated, '
    '${packages.where((p) => p.tool == PubGlobalTool.install && p.active).length} '
    'installed',
  );
}

/// A line on stdout, the default progress output.
void _stdoutLine(String line) => stdout.writeln(line);

/// A line on stderr, the default error output.
void _stderrLine(String line) => stderr.writeln(line);
