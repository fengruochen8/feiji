param([switch]$ImportOnly)
$ErrorActionPreference='Stop'
Set-Location -LiteralPath $PSScriptRoot
$base = Join-Path $env:USERPROFILE 'AppData\Local\CodexAndroidBuild'
$env:JAVA_HOME = Join-Path $base 'jdk17\jdk-17.0.21.1+2'
$env:ANDROID_HOME = Join-Path $base 'sdk'
$bt = Join-Path $env:ANDROID_HOME 'build-tools\35.0.0'
$godot = (Resolve-Path .\tools\godot\Godot_v4.5.1-stable_win64_console.exe).Path
$cfg = Join-Path $PSScriptRoot 'tools\godot\editor_data\editor_settings-4.5.tres'
New-Item -ItemType Directory -Force -Path ./private,./artifacts,./release | Out-Null
if (!(Test-Path $cfg)) { & $godot --headless --editor --path game --import --quit | Out-Null }
$settings = Get-Content $cfg -Raw -Encoding UTF8
$settings = $settings -replace '(?m)^export/android/java_sdk_path = .*', ('export/android/java_sdk_path = "' + $env:JAVA_HOME.Replace('\','/') + '"')
$settings = $settings -replace '(?m)^export/android/android_sdk_path = .*', ('export/android/android_sdk_path = "' + $env:ANDROID_HOME.Replace('\','/') + '"')
[IO.File]::WriteAllText($cfg,$settings,[Text.UTF8Encoding]::new($false))
& $godot --headless --path game --editor --import --quit *> ./artifacts/import.log
if ($LASTEXITCODE -or (Select-String 'SCRIPT ERROR|Parse Error|^ERROR:' ./artifacts/import.log)) { Get-Content ./artifacts/import.log -Tail 65;throw 'Import failed' }
if($ImportOnly){return}
$raw = Join-Path $PSScriptRoot 'artifacts\raw.apk'
$aligned = Join-Path $PSScriptRoot 'artifacts\aligned.apk'
$apk = Join-Path $PSScriptRoot 'release\SkyAssault-v1.8.0.apk'
& $godot --headless --path game --export-release 'Android' $raw *> ./artifacts/export.log
if ($LASTEXITCODE -or (Select-String 'SCRIPT ERROR|^ERROR:' ./artifacts/export.log)) {Get-Content ./artifacts/export.log -Tail 32;throw 'Export failed'}
$secret='./private/store.pass'
$key='./private/skyassault.jks'
if (!(Test-Path $key)) {
 if(!(Test-Path $secret)) {
  $b=[byte[]]::new(36)
  [Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($b)
  [IO.File]::WriteAllText((Join-Path $PSScriptRoot $secret),[Convert]::ToBase64String($b))
 }
 & "$env:JAVA_HOME\bin\keytool.exe" -genkeypair -keystore $key -storetype PKCS12 -storepass:file $secret -keyalg RSA -keysize 3072 -validity 12000 -alias skyassault -dname 'CN=Sky Assault'
 if($LASTEXITCODE){throw 'Signing key not created'}
}
& "$bt\zipalign.exe" -f -P 16 4 $raw $aligned
if($LASTEXITCODE){throw 'Alignment failed'}
& "$bt\apksigner.bat" sign --ks $key --ks-pass "file:$secret" --v4-signing-enabled false --out $apk $aligned
if($LASTEXITCODE){throw 'Signing failed'}
& "$bt\apksigner.bat" verify --verbose $apk
if($LASTEXITCODE){throw 'Verification failed'}
& "$bt\aapt.exe" dump badging ./release/SkyAssault-v1.8.0.apk | Select-String 'package:|sdkVersion|targetSdkVersion|native-code|launchable-activity'
Get-FileHash $apk
