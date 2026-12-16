import 'package:path/path.dart' as p;

/// A display label and syntax grammar for each supported source extension.
enum SourceCodeLanguage {
  typeScript('TypeScript', 'typescript', ['ts', 'tsx']),
  javaScript('JavaScript', 'javascript', ['js', 'jsx', 'mjs', 'cjs']),
  rust('Rust', 'rust', ['rs']),
  dart('Dart', 'dart', ['dart']),
  python('Python', 'python', ['py', 'pyw']),
  kotlin('Kotlin', 'kotlin', ['kt', 'kts']),
  java('Java', 'java', ['java']),
  go('Go', 'go', ['go']),
  c('C', 'cpp', ['c']),
  cHeader('C/C++', 'cpp', ['h']),
  cpp('C++', 'cpp', ['cpp', 'cc', 'cxx', 'hpp']),
  cSharp('C#', 'cs', ['cs']),
  swift('Swift', 'swift', ['swift']),
  ruby('Ruby', 'ruby', ['rb']),
  php('PHP', 'php', ['php']),
  lua('Lua', 'lua', ['lua']),
  r('R', 'r', ['r']),
  shell('Shell', 'bash', ['sh']),
  bash('Bash', 'bash', ['bash']),
  zsh('Zsh', 'bash', ['zsh']),
  fish('Fish', null, ['fish']),
  powerShell('PowerShell', 'powershell', ['ps1']),
  sql('SQL', 'sql', ['sql']),
  html('HTML', 'xml', ['html', 'htm']),
  css('CSS', 'css', ['css']),
  scss('SCSS', 'scss', ['scss']),
  json('JSON', 'json', ['json']),
  jsonc('JSONC', 'json', ['jsonc']),
  yaml('YAML', 'yaml', ['yaml', 'yml']),
  toml('TOML', 'ini', ['toml']),
  xml('XML', 'xml', ['xml']),
  svg('SVG', 'xml', ['svg']),
  ini('INI', 'ini', ['ini']),
  config(null, null, ['conf']),
  gradle('Gradle', 'groovy', ['gradle']),
  vue('Vue', 'xml', ['vue']),
  svelte('Svelte', 'xml', ['svelte']),
  plainText(null, null, ['txt', 'log']);

  const SourceCodeLanguage(this.label, this.syntaxId, this._extensions);

  final String? label;
  final String? syntaxId;
  final List<String> _extensions;

  static final _byExtension = {
    for (final language in values)
      for (final extension in language._extensions) extension: language,
  };

  static final extensions = List<String>.unmodifiable(_byExtension.keys);

  static SourceCodeLanguage? fromPath(String path) =>
      _byExtension[p.extension(path).toLowerCase().replaceFirst('.', '')];
}
