$ErrorActionPreference = 'Stop'
$projectRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
Set-Location -LiteralPath $projectRoot

flutter pub get
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

# Flutter registra integration_test en src/main aunque Gradle lo excluye del release.
$registrant = Join-Path $projectRoot 'android\app\src\main\java\io\flutter\plugins\GeneratedPluginRegistrant.java'
if (Test-Path -LiteralPath $registrant) {
  $source = [System.IO.File]::ReadAllText($registrant)
  $pattern = '(?m)^    try \{\r?\n      flutterEngine\.getPlugins\(\)\.add\(new dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin\(\)\);\r?\n    \} catch \(Exception e\) \{\r?\n      Log\.e\(TAG, "Error registering plugin integration_test, dev\.flutter\.plugins\.integration_test\.IntegrationTestPlugin", e\);\r?\n    \}\r?\n'
  $updated = [System.Text.RegularExpressions.Regex]::Replace($source, $pattern, '')
  if ($updated -ne $source) {
    [System.IO.File]::WriteAllText($registrant, $updated, [System.Text.UTF8Encoding]::new($false))
  }
  if ($updated.Contains('IntegrationTestPlugin')) {
    throw 'No se pudo excluir integration_test del registrant generado para release.'
  }
}

flutter build apk --release --no-pub
exit $LASTEXITCODE
