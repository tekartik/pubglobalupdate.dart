/// The `pubglobalupdate` API for a tool or an app on the Dart VM (dart:io):
/// list the global packages of both tools, read and write their configs and
/// the settings, install, update, migrate or remove a package.
///
/// * [listGlobalToolPackages]: the packages of `dart install` and
///   `dart pub global activate`, as [GlobalToolPackage]s.
/// * [readConfig], [writeConfig], [deleteConfig], [listConfiguredPackages]:
///   the saved [PubGlobalPackageConfig]s; [readSettings], [writeSettings]:
///   the [PubGlobalSettings] (the default tool).
/// * [installPackage], [updatePackage], [migratePackage],
///   [uninstallPackage]: one package; [installCommandLine] and
///   [updateCommandLine] tell what an install or an update runs.
///
/// The functions for one package take an optional `Shell` (process_run)
/// running their commands and `out` callback getting their progress lines,
/// and let the `ShellException` of a failing command through.
library;

export 'src/config.dart'
    show
        PubGlobalPackageConfig,
        readConfig,
        writeConfig,
        deleteConfig,
        listConfiguredPackages,
        packagesConfigDirPath,
        toolCommandLine,
        isValidPackageName,
        normalizeConfigPath;
export 'src/dart_installed_package.dart' show DartInstalledPackage;
export 'src/io/global_tool_package.dart'
    show GlobalToolPackage, listGlobalToolPackages;
export 'src/platform/pubglobalupdate_io.dart'
    show
        main,
        activatePackage,
        installPackage,
        installCommandLine,
        updatePackage,
        updateCommandLine,
        migratePackage,
        uninstallPackage,
        resolveTool,
        doctor;
export 'src/settings.dart'
    show PubGlobalSettings, readSettings, writeSettings, settingsFile;
export 'src/tool.dart' show PubGlobalTool;
