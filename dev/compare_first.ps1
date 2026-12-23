$ErrorActionPreference='Stop'
Set-Location -LiteralPath (Split-Path $PSScriptRoot)
$video="./release/SkyAssault-v1.1.0-Compare.mp4"
$qa="./artifacts/v11/qa"
$filters="[0:v]setpts=PTS-STARTPTS,fps=60[left];[1:v]setpts=PTS-STARTPTS,fps=60[right];[left][right]hstack=inputs=2:shortest=1,pad=2560:808:0:88:color=0x10182f,drawbox=x=0:y=82:w=1280:h=6:c=0xff9a42:t=fill,drawbox=x=1280:y=82:w=1280:h=6:c=0x79f7cd:t=fill,drawtext=fontfile=game/ui/pilot.ttf:text='V1.0   /   原版':fontsize=39:fontcolor=0xffbf61:x=45:y=22,drawtext=fontfile=game/ui/pilot.ttf:text='V1.1   /   轻松':fontsize=39:fontcolor=0x79f7cd:x=1325:y=22,drawtext=fontfile=game/ui/pilot.ttf:text='按住机炮  10 秒':fontsize=31:fontcolor=0xfff0c6:x=1235-tw:y=26,drawtext=fontfile=game/ui/pilot.ttf:text='按住机炮  10 秒':fontsize=31:fontcolor=0xfff0c6:x=2515-tw:y=26"
ffmpeg -hide_banner -v error -y -i "$qa/v10.mp4" -i "$qa/v11.mp4" -filter_complex $filters -an -c:v libx264 -preset veryfast -crf 16 -pix_fmt yuv420p -movflags +faststart $video
if ($LASTEXITCODE) { throw 'Comparison encode' }
ffprobe -v error -show_entries stream=codec_name,width,height,nb_frames,duration -of csv $video
ffmpeg -hide_banner -y -v error -xerror -i $video -f null -
if ($LASTEXITCODE) { throw 'Comparison playback' }
ffmpeg -hide_banner -y -v error -ss 4.6 -i $video -vf 'scale=1200:-2' -frames:v 1 "$qa/compare.png"
