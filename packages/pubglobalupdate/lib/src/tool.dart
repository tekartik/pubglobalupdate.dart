/// The tool that installs a global package.
enum PubGlobalTool {
  /// `dart pub global activate`: JIT binstubs in the pub cache, the legacy
  /// tool (no build hooks).
  activate('activate', 'dart pub global activate'),

  /// `dart install` (Dart 3.10+): AOT app bundles, supports build hooks, the
  /// default.
  install('install', 'dart install');

  const PubGlobalTool(this.name, this.command);

  /// Value on the command line and in the config (`activate`, `install`).
  final String name;

  /// The dart command it runs.
  final String command;

  /// The default when nothing is configured: [install].
  static const PubGlobalTool defaultTool = install;

  /// The names, for command line validation.
  static List<String> get names => values.map((tool) => tool.name).toList();

  /// Parses [name], null if null or unknown.
  static PubGlobalTool? tryParse(String? name) {
    for (final tool in values) {
      if (tool.name == name) {
        return tool;
      }
    }
    return null;
  }

  /// The other tool.
  PubGlobalTool get other => this == activate ? install : activate;

  /// The arguments of `dart` running this tool on the package arguments
  /// [args] (`pub global activate <args>` or `install <args>`).
  List<String> dartArguments(List<String> args) => this == activate
      ? ['pub', 'global', 'activate', ...args]
      : ['install', ...args];

  @override
  String toString() => name;
}
