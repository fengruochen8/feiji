param([string]$Do='screen',[string]$Name='test',[string]$Sequence='')
$ErrorActionPreference='Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot)
$adb = Join-Path $env:USERPROFILE 'AppData\Local\CodexAndroidBuild\sdk\platform-tools\adb.exe'
$serial = 'emulator-5576'
$pkg = 'com.chen.skyassault'
New-Item -ItemType Directory -Path ./artifacts/v172/qa -Force | Out-Null
function Invoke-SkyAndroid { & $adb -s $serial @args; if ($LASTEXITCODE) { throw "ADB failed $LASTEXITCODE" } }
for ($i=0; $i -lt 12; $i++) {
 if ((& $adb devices | Out-String) -match 'emulator-5576\s+device') {break}
 Start-Sleep -Seconds 1
}
if ((Invoke-SkyAndroid emu avd name | Select-Object -First 1).Trim() -ne 'Qingzhou_17') {throw 'Unexpected emulator'}
function Save-FlightScreen([string]$label) {
 if ($label -notmatch '^[a-zA-Z0-9_-]+$') {throw 'Unexpected capture name'}
 $pi=[Diagnostics.ProcessStartInfo]::new($adb, "-s $serial exec-out screencap -p")
 $pi.UseShellExecute=$false
 $pi.CreateNoWindow=$true
 $pi.RedirectStandardOutput=$true
 $proc=[Diagnostics.Process]::Start($pi)
 $out=[IO.File]::Create((Join-Path (Get-Location) "artifacts\v172\qa\$label.png"))
 try{$proc.StandardOutput.BaseStream.CopyTo($out);$proc.WaitForExit()}finally{$out.Dispose()}
 "capture $label"
}
if ($Do -eq 'install') {
 Invoke-SkyAndroid install -r './release/SkyAssault-v1.7.2.apk'
 Invoke-SkyAndroid shell am start -S -W -n "$pkg/com.godot.game.GodotApp"
 Start-Sleep -Seconds 7
}
if ($Do -eq 'screen' -or $Do -eq 'install'){ Save-FlightScreen $Name }
if ($Do -eq 'test') {
 foreach ($step in ($Sequence -split ';')) {
  $parts=$step.Split(',')
  switch ($parts[0]) {
   'tap' {Invoke-SkyAndroid shell input tap ([int]$parts[1]) ([int]$parts[2])}
   'swipe' {Invoke-SkyAndroid shell input swipe ([int]$parts[1]) ([int]$parts[2]) ([int]$parts[3]) ([int]$parts[4]) ([int]$parts[5])}
   'wait' {Start-Sleep -Milliseconds ([int]$parts[1])}
   'snap' {Save-FlightScreen $parts[1]}
   'back' {Invoke-SkyAndroid shell input keyevent 4}
  }
 }
}
$gamePid=Invoke-SkyAndroid shell pidof $pkg
"game pid: $gamePid"
Invoke-SkyAndroid logcat -d --pid=$($gamePid.Trim()) -t 500 | Select-String -Pattern 'Godot|ERROR|Exception|SkyAssault|Renderer|shader' | ForEach-Object {$_.Line} | Select-Object -Last 24
