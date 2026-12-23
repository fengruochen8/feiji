"""Join the five Qingzhou captures without transcoding or changing playback speed."""
import json
from pathlib import Path
import subprocess as sp

root = Path(__file__).resolve().parents[1]
qa = root / "artifacts/v1/qa"
release = root / "release"
final = release / "SkyAssault-v1.0.0-Campaign.mp4"
titles = ["落霞初阵", "雪岭封锁", "月下护航", "峡湾突围", "极夜王牌"]


def probe(path):
    return json.loads(sp.check_output([
        "ffprobe", "-v", "error", "-select_streams", "v:0", "-show_entries",
        "stream=duration,nb_frames,width,height,codec_name:chapter=start_time,end_time:chapter_tags=title",
        "-of", "json", str(path)
    ]))


if __name__ == "__main__":
    files = ["ffconcat version 1.0"]
    chapters = [";FFMETADATA1", "title=苍穹突击 V1.0 · 轻舟战役实录"]
    t, frames = 0., 0
    for index, name in enumerate(titles, 1):
        movie = qa / f"mission{index}.mp4"
        log = movie.with_suffix(".log").read_text(encoding="utf-8")
        assert f"Debrief | won | stage {index} |" in log and "ERROR:" not in log
        stream = probe(movie)["streams"][0]
        assert (stream["width"], stream["height"], stream["codec_name"]) == (1280, 720, "h264")
        files.append(f"file '{movie.name}'")
        start = round(t * 1000)
        t += float(stream["duration"])
        frames += int(stream["nb_frames"])
        chapters.extend(["[CHAPTER]", "TIMEBASE=1/1000", f"START={start}",
                         f"END={round(t * 1000)}", f"title={index:02d} {name}"])
    listing = qa / "campaign.ffconcat"
    meta = qa / "chapters.txt"
    listing.write_text("\n".join(files) + "\n", encoding="utf-8")
    meta.write_text("\n".join(chapters) + "\n", encoding="utf-8")
    output = qa / "verified.mp4"
    sp.run(["ffmpeg", "-v", "error", "-f", "concat", "-i", listing, "-f", "ffmetadata", "-i", meta,
            "-map", "0:v:0", "-map_chapters", "1", "-map_metadata", "1", "-c:v", "copy",
            "-movflags", "+faststart", "-y", output], check=True)
    info = probe(output)
    assert len(info["chapters"]) == len(titles)
    assert int(info["streams"][0]["nb_frames"]) == frames
    assert abs(float(info["streams"][0]["duration"]) - t) < .05
    sp.run(["ffmpeg", "-v", "error", "-xerror", "-i", output, "-map", "0:v:0", "-fps_mode",
            "passthrough", "-enc_time_base", "demux", "-f", "null", "-"], check=True)
    output.replace(final)
    print(json.dumps(info, ensure_ascii=False))
