# Regenerate four V1.5 Shorts. Captions and upload copy live in release/Shorts/README.md.

$ErrorActionPreference='Stop'
Set-Location -LiteralPath (Split-Path (Split-Path $PSScriptRoot -Parent) -Parent)
$out=Join-Path (Get-Location) 'release\Shorts'
$qa=Join-Path (Get-Location) 'artifacts\v16\shorts'
$font=(Resolve-Path '.\game\ui\pilot.ttf').Path.Replace('\','/').Replace(':','\:')
$music=(Resolve-Path '.\game\audio\score_battle.wav').Path.Replace('\','/')
New-Item -ItemType Directory -Force -Path $out,$qa | Out-Null

$headlineFont='C\:/Windows/Fonts/impact.ttf'
function Invoke-CombatShort {
 param([string]$Name,[string]$SourcePath,[double]$ClipStart,[double]$ClipDuration,[int]$CropX,[string]$Headline,[string]$Subline,[string]$Footer,[double]$MusicGain=1.65)
 $source=(Resolve-Path $SourcePath).Path.Replace('\','/')
 $dst=(Join-Path $out ($Name+'.mp4')).Replace('\','/')
 $headlineEsc=$Headline.Replace(':','\:')
 $sublineEsc=$Subline.Replace(':','\:')
 $footerEsc=$Footer.Replace(':','\:')
 # A 540x720 centre-pursuit window turns the real landscape sortie into a tall,
 # phone-first combat view. Aircraft and target remain in the 1080x1440 main frame.
 $draw="drawbox=x=0:y=246:w=1080:h=1452:color=0x66dce8:t=3,drawtext=fontfile='$headlineFont':text='$headlineEsc':fontcolor=0xfff3cf:fontsize=78:x=(w-text_w)/2:y=56:shadowcolor=0x091529:shadowx=3:shadowy=3,drawtext=fontfile='$font':text='$sublineEsc':fontcolor=0x8eeeff:fontsize=40:x=(w-text_w)/2:y=163,drawtext=fontfile='$font':text='$footerEsc':fontcolor=0xffd05e:fontsize=29:x=(w-text_w)/2:y=1750,drawtext=fontfile='$font':text='SKY ASSAULT / ORIGINAL GAME FOOTAGE':fontcolor=0x87b7d7:fontsize=20:x=(w-text_w)/2:y=1832"
 $filter="[0:v]setpts=PTS-STARTPTS,crop=540:720:${CropX}:0,scale=1080:1440:flags=neighbor[p];color=c=0x091529:s=1080x1920:d=$ClipDuration,format=yuv420p[bg];[bg][p]overlay=0:250,$draw[v];[1:a]atrim=duration=$ClipDuration,afade=t=in:st=0:d=0.12,afade=t=out:st=$([math]::Max(0,$ClipDuration-0.45)):d=0.45,volume=$MusicGain[a]"
 & ffmpeg -y -hide_banner -loglevel error -ss $ClipStart -t $ClipDuration -i $source -stream_loop -1 -i $music -filter_complex $filter -map '[v]' -map '[a]' -c:v libx264 -threads 6 -preset veryfast -crf 18 -pix_fmt yuv420p -r 60 -c:a aac -b:a 160k -movflags +faststart $dst
 if($LASTEXITCODE){throw "render failed $Name"}
 & ffprobe -v error -show_entries stream=codec_type,codec_name,width,height:format=duration -of csv=p=0 $dst
 & ffmpeg -hide_banner -v error -xerror -i $dst -f null -
 if($LASTEXITCODE){throw "decode failed $Name"}
 $frame=(Join-Path $qa ($Name+'.png'))
 & ffmpeg -y -hide_banner -loglevel error -ss ([math]::Min($ClipDuration*.52,$ClipDuration-.1)) -i $dst -frames:v 1 $frame
}

function Invoke-CompareShort {
 param([string]$Name,[string]$SourcePath,[double]$ClipStart,[double]$ClipDuration)
 $source=(Resolve-Path $SourcePath).Path.Replace('\','/')
 $dst=(Join-Path $out ($Name+'.mp4')).Replace('\','/')
 # The source is a native side-by-side comparison. Split it into generous vertical tiers.
 $draw="drawbox=x=0:y=358:w=1080:h=688:color=0x66dce8:t=3,drawbox=x=0:y=1098:w=1080:h=688:color=0x66dce8:t=3,drawtext=fontfile='$headlineFont':text='PIXEL FLIGHT / REBUILT':fontcolor=0xfff3cf:fontsize=88:x=(w-text_w)/2:y=58:shadowcolor=0x091529:shadowx=3:shadowy=3,drawtext=fontfile='$font':text='V1.4 / ORIGINAL':fontcolor=0x8eeeff:fontsize=34:x=(w-text_w)/2:y=304,drawtext=fontfile='$font':text='V1.5 / PLY2D':fontcolor=0xffd05e:fontsize=34:x=(w-text_w)/2:y=1056,drawtext=fontfile='$font':text='ORIGINAL ART / PLY2D REBUILD':fontcolor=0x87b7d7:fontsize=23:x=(w-text_w)/2:y=1848"
 $filter="[0:v]setpts=PTS-STARTPTS,split=2[srcA][srcB];[srcA]crop=1280:808:0:0,scale=1080:682:flags=neighbor[top];[srcB]crop=1280:808:1280:0,scale=1080:682:flags=neighbor[bottom];color=c=0x091529:s=1080x1920:d=$ClipDuration,format=yuv420p[bg];[bg][top]overlay=0:362[withTop];[withTop][bottom]overlay=0:1102,$draw[v];[1:a]atrim=duration=$ClipDuration,afade=t=in:st=0:d=0.12,afade=t=out:st=$([math]::Max(0,$ClipDuration-0.45)):d=0.45,volume=1.65[a]"
 & ffmpeg -y -hide_banner -loglevel error -ss $ClipStart -t $ClipDuration -i $source -stream_loop -1 -i $music -filter_complex $filter -map '[v]' -map '[a]' -c:v libx264 -threads 6 -preset veryfast -crf 18 -pix_fmt yuv420p -r 60 -c:a aac -b:a 160k -movflags +faststart $dst
 if($LASTEXITCODE){throw "render failed $Name"}
 & ffprobe -v error -show_entries stream=codec_type,codec_name,width,height:format=duration -of csv=p=0 $dst
 & ffmpeg -hide_banner -v error -xerror -i $dst -f null -
 if($LASTEXITCODE){throw "decode failed $Name"}
 $frame=(Join-Path $qa ($Name+'.png'))
 & ffmpeg -y -hide_banner -loglevel error -ss ([math]::Min($ClipDuration*.52,$ClipDuration-.1)) -i $dst -frames:v 1 $frame
}

Invoke-CombatShort '01_Raven_Boss_42s' '.\release\SkyAssault-v1.5.0-Raven.mp4' 32.1 11.7 370 'RAVEN BOSS / PHASE 2' 'DODGE THE COUNTERATTACK' 'V1.5 BOSS FLIGHT'
Invoke-CombatShort '02_43_Second_Clear' '.\release\SkyAssault-v1.5.0-Flight.mp4' 34.4 10.9 370 '14 ENEMIES / 43.5 SEC' 'THE FINAL WAVE' 'V1.5 SORTIE TEST'
Invoke-CompareShort '03_Pixel_Flight_Upgrade' '.\release\SkyAssault-v1.5.0-Compare.mp4' 4.1 12.2
Invoke-CombatShort '04_Snow_Ridge_Intercept' '.\release\SkyAssault-v1.5.0-Whiteout.mp4' 10.1 11.7 370 'SNOW RIDGE / INTERCEPT' 'LOCKED / LAUNCHED / CLEARED' 'V1.5 INTERCEPT TEST'
