/// `dart install` package argument (descriptor form) for a source.
///
/// - git: `name@{git: {url: '<url>', ref: '<ref>', path: '<path>'}}`
/// - path: `name@{path: '<path>'}`
/// - hosted: `name` or `name@<version>`
///
/// The values of a descriptor are yaml single quoted strings: a url, a path
/// or a ref holding `, `, `: `, ` #`, braces, a backslash (a Windows path) or
/// read as a number (`1.0`) stays the text given.
///
/// Not exported.
String dartInstallDescriptor(
  String package, {
  String? source,
  String? gitUrl,
  String? gitRef,
  String? gitPath,
  String? path,
  String? version,
}) {
  if (source == 'git') {
    final parts = [
      'url: ${yamlQuoted(gitUrl ?? '')}',
      if (gitRef != null) 'ref: ${yamlQuoted(gitRef)}',
      if (gitPath != null) 'path: ${yamlQuoted(gitPath)}',
    ];
    return '$package@{git: {${parts.join(', ')}}}';
  } else if (source == 'path') {
    return '$package@{path: ${yamlQuoted(path ?? '')}}';
  }
  return version == null ? package : '$package@$version';
}

/// [text] as a yaml single quoted string (a `'` doubled).
String yamlQuoted(String text) => "'${text.replaceAll("'", "''")}'";
