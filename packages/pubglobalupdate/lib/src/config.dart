import 'dart:convert';
import 'dart:io';

import 'package:dev_build/package.dart';
import 'package:meta/meta.dart';
import 'package:path/path.dart';
import 'package:process_run/shell.dart';
import 'package:pubglobalupdate/src/install_descriptor.dart';
import 'package:pubglobalupdate/src/tool.dart';
import 'package:yaml/yaml.dart';

/// Global config.
class PubGlobalPackageConfig {
  /// Global config
  PubGlobalPackageConfig({
    this.source,
    this.path,
    required this.package,
    this.gitPath,
    this.gitRef,
    this.gitUrl,
    this.tool,
    this.version,
    this.executables,
    this.hooks,
  });

  /// Global config from map
  factory PubGlobalPackageConfig.fromMap(Map<Object?, Object?> map) {
    return PubGlobalPackageConfig(
      source: map['source'] as String?,
      path: map['path'] as String?,
      package: map['package'] as String,
      gitPath: map['git-path'] as String?,
      gitRef: map['git-ref'] as String?,
      gitUrl: map['git-url'] as String?,
      tool: map['tool'] as String?,
      version: map['version'] as String?,
      executables: (map['executables'] as List?)?.cast<String>(),
      hooks: map['hooks'] as bool?,
    );
  }

  /// Source (git/hosted/path), null means hosted
  final String? source;

  /// For all source
  final String package; // for hosted
  /// For source = 'path'
  final String? path; // for path source
  /// For source = 'git'
  final String? gitPath;

  /// For source = 'git'
  final String? gitRef;

  /// For source = 'git'
  final String? gitUrl;

  /// The tool: `activate` (dart pub global activate) or `install`
  /// (dart install), null means not configured.
  final String? tool;

  /// Version constraint (hosted source), for example `^1.3.0`.
  final String? version;

  /// Executables to put on PATH (`dart pub global activate --executable`),
  /// ignored by `dart install` which has no equivalent.
  final List<String>? executables;

  /// True when the package needs build hooks, which forces `dart install`.
  final bool? hooks;

  /// The configured tool, null when not configured or unknown.
  PubGlobalTool? get toolOrNull => PubGlobalTool.tryParse(tool);

  /// True for the hosted source (default).
  bool get isHosted => source == 'hosted' || source == null;

  /// json encodable map.
  Map<String, Object?> toMap() {
    return {
      'package': package,
      'source': ?source,
      'path': ?path,

      'git-path': ?gitPath,
      'git-ref': ?gitRef,
      'git-url': ?gitUrl,
      'tool': ?tool,
      'version': ?version,
      'executables': ?executables,
      'hooks': ?hooks,
    };
  }

  /// A copy with [tool] (and optionally [hooks]) changed.
  PubGlobalPackageConfig copyWith({String? tool, bool? hooks}) =>
      PubGlobalPackageConfig(
        package: package,
        source: source,
        path: path,
        gitPath: gitPath,
        gitRef: gitRef,
        gitUrl: gitUrl,
        tool: tool ?? this.tool,
        version: version,
        executables: executables,
        hooks: hooks ?? this.hooks,
      );

  /// To a package ready to install
  PubGlobalPackage toPubGlobalPackage() {
    var sourceType = source;
    var package = this.package;
    if (sourceType == 'git') {
      return PubGlobalGitPackageInstall(
        package,
        gitUrl: gitUrl!,
        gitRef: gitRef,
        gitPath: gitPath,
      );
    } else if (sourceType == 'path') {
      return PubGlobalPathPackageInstall(package, path: path!);
    } else if (sourceType == 'hosted' || sourceType == null) {
      return PubGlobalHostedPackageInstall(package);
    } else {
      throw ArgumentError('Unknown source type: $sourceType');
    }
  }

  /// `dart pub global activate` arguments.
  List<String> get activateArgs => [
    ...toPubGlobalPackage().activateArgs,
    if (isHosted && version != null) version!,
    for (final executable in executables ?? const <String>[]) ...[
      '--executable',
      executable,
    ],
  ];

  /// `dart pub global activate` arguments as a command line string.
  String toActivateArgsString() => shellArguments(activateArgs);

  /// `dart install` arguments (descriptor form).
  List<String> get installArgs => [
    dartInstallDescriptor(
      package,
      source: source,
      gitUrl: gitUrl,
      gitRef: gitRef,
      gitPath: gitPath,
      path: path,
      version: version,
    ),
  ];

  /// `dart install` arguments as a command line string.
  String toInstallArgsString() => shellArguments(installArgs);

  /// The package arguments of [tool]: [activateArgs] or [installArgs].
  List<String> argsFor(PubGlobalTool tool) =>
      tool == PubGlobalTool.activate ? activateArgs : installArgs;

  /// The command line installing this config with [tool], for display
  /// (`dart install 'p@{path: ...}'`).
  String commandLineFor(PubGlobalTool tool) =>
      toolCommandLine(tool, argsFor(tool));
}

/// The command line running [tool] on the package arguments [args], for
/// display: `dart pub global activate <args>` or `dart install <args>`, each
/// argument quoted for a shell when needed.
String toolCommandLine(PubGlobalTool tool, List<String> args) =>
    'dart ${shellArguments(tool.dartArguments(args))}';

/// The folder of the package configs (`<package>.yaml`), next to the
/// settings file.
String get packagesConfigDirPath => packagesConfigDir.path;

@internal
/// Package config directory
Directory get packagesConfigDir {
  var configDir = join(
    userAppDataPath,
    'tekartik',
    'pubglobalupdate',
    'config',
  );

  return Directory(configDir);
}

File _packageConfigFile(String package) {
  return File(join(packagesConfigDir.path, '$package.yaml'));
}

/// Write the config
Future<void> writeConfig(String package, PubGlobalPackageConfig config) async {
  await packagesConfigDir.create(recursive: true);
  var configFile = _packageConfigFile(package);
  await configFile.writeAsString(jsonEncode(config.toMap()));
}

/// Delete the config
Future<void> deleteConfig(String package) async {
  await packagesConfigDir.create(recursive: true);
  var configFile = _packageConfigFile(package);
  if (configFile.existsSync()) {
    await configFile.delete();
  }
}

/// List all configured packages.
///
/// Empty when no config was ever saved (no config directory).
Future<List<String>> listConfiguredPackages() async {
  var dir = packagesConfigDir;
  if (!dir.existsSync()) {
    return <String>[];
  }
  var list = await dir
      .list()
      .where(
        (entity) =>
            FileSystemEntity.isFileSync(entity.path) &&
            extension(entity.path) == '.yaml',
      )
      .map((entity) => basenameWithoutExtension(entity.path))
      .toList();
  return list;
}

/// Read the config
///
/// The file is written as json, a hand written yaml file is read too. An
/// unreadable file is reported on stderr and ignored (null).
Future<PubGlobalPackageConfig?> readConfig(String package) async {
  var configFile = _packageConfigFile(package);
  if (!configFile.existsSync()) {
    return null;
  }
  try {
    // yaml also reads json
    var map = loadYaml(await configFile.readAsString()) as Map;
    return PubGlobalPackageConfig.fromMap(map);
  } catch (e) {
    stderr.writeln(
      'Error reading config for $package (${configFile.path}): $e',
    );
    return null;
  }
}

final _packageNameRegExp = RegExp(r'^[a-zA-Z_][a-zA-Z0-9_]*$');

/// True if [name] can be a Dart package name (letters, digits and `_`, not
/// starting with a digit).
bool isValidPackageName(String name) => _packageNameRegExp.hasMatch(name);

/// [path] as stored in a config: a leading `~` expanded to the home folder,
/// absolute (from the current folder) and normalized.
String normalizeConfigPath(String path) {
  if (path == '~' || path.startsWith('~/') || path.startsWith(r'~\')) {
    path = join(userHomePath, path.length > 2 ? path.substring(2) : '');
  }
  return normalize(absolute(path));
}
