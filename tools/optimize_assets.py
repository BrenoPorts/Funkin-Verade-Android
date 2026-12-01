import argparse
import fnmatch
import hashlib
import io
import json
import os
import re
import shutil
import subprocess
import sys
import tempfile
import time
from concurrent.futures import ProcessPoolExecutor
from dataclasses import asdict, dataclass
from pathlib import Path

TOOL_VERSION = "3"

LOSSLESS_PATTERNS = (
    "*noteSkins/*",
    "*noteSplashes/*",
    "*NOTE_*",
    "*noteSplash*",
    "*holdCover*",
    "*pixelUI/*",
    "*-pixel*",
    "*pixel/*",
)

SHADER_EXTENSIONS = {".frag", ".vert", ".glsl"}
SHADER_META = re.compile(r"(@:gl(?:Fragment|Vertex)(?:Source|Header|Body)\(\s*)([\"'])((?:(?!\2).)*)\2(\s*(?:,\s*\w+\s*)?\))", re.S)
BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.S)
LINE_COMMENT = re.compile(r"//[^\n]*")
SPACES = re.compile(r"[ \t]+")
PUNCTUATION = re.compile(r"\s*([{}()\[\];,=*/<>!&|?:])\s*")
XML_COMMENT = re.compile(r"<!--.*?-->", re.S)
XML_GAP = re.compile(r">\s+<")


@dataclass(frozen=True)
class Settings:
    png_level: int = 4
    png_lossy: bool = True
    png_min_quality: int = 85
    png_max_quality: int = 100
    png_dithering: float = 1.0
    ogg_quality: int = 4
    ogg_threshold: int = 140000
    mp3_bitrate: int = 128
    mp3_threshold: int = 160000
    video_crf: int = 23
    video_preset: str = "veryfast"
    video_max_width: int = 1280
    video_max_height: int = 720
    video_audio_bitrate: int = 128
    min_saving: float = 0.05

    def signature(self, kind):
        data = asdict(self)
        keys = {
            "png": ("png_level", "png_lossy", "png_min_quality", "png_max_quality", "png_dithering", "min_saving"),
            "ogg": ("ogg_quality", "ogg_threshold", "min_saving"),
            "mp3": ("mp3_bitrate", "mp3_threshold", "min_saving"),
            "video": ("video_crf", "video_preset", "video_max_width", "video_max_height", "video_audio_bitrate", "min_saving"),
            "json": (),
            "xml": (),
        }[kind]
        return TOOL_VERSION + kind + json.dumps({key: data[key] for key in keys}, sort_keys=True)


def minify_glsl(source):
    source = BLOCK_COMMENT.sub(" ", source)
    source = LINE_COMMENT.sub("", source)
    lines = []
    pending = []
    for raw in source.splitlines():
        line = SPACES.sub(" ", raw.strip())
        if not line:
            continue
        if line.startswith("#"):
            if pending:
                lines.append(" ".join(pending))
                pending = []
            lines.append(line)
        else:
            pending.append(PUNCTUATION.sub(r"\1", line))
    if pending:
        lines.append(" ".join(pending))
    return "\n".join(lines) + "\n"


def optimize_shader_file(path):
    original = path.read_text(encoding="utf-8")
    minified = minify_glsl(original)
    if len(minified) < len(original):
        path.write_text(minified, encoding="utf-8")
        return len(original.encode("utf-8")), len(minified.encode("utf-8"))
    return len(original.encode("utf-8")), len(original.encode("utf-8"))


def optimize_haxe_shaders(path):
    original = path.read_text(encoding="utf-8")
    if "@:gl" not in original:
        return 0, 0

    def replace(match):
        quote = match.group(2)
        body = match.group(3)
        stripped = LINE_COMMENT.sub("", BLOCK_COMMENT.sub(" ", body))
        if any(char in stripped for char in ('"', "'", "\\", "$")):
            return match.group(0)
        return match.group(1) + quote + "\n" + minify_glsl(body) + quote + match.group(4)

    updated = SHADER_META.sub(replace, original)
    if updated != original:
        path.write_text(updated, encoding="utf-8")
    return len(original.encode("utf-8")), len(updated.encode("utf-8"))


def run_ffmpeg(arguments):
    result = subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y"] + arguments, capture_output=True)
    if result.returncode != 0:
        raise RuntimeError(result.stderr.decode("utf-8", "replace").strip()[-400:])


def probe(path):
    result = subprocess.run(
        ["ffprobe", "-v", "error", "-print_format", "json", "-show_format", "-show_streams", str(path)],
        capture_output=True,
    )
    if result.returncode != 0:
        raise RuntimeError("ffprobe failed")
    return json.loads(result.stdout)


def duration_of(info):
    try:
        return float(info["format"]["duration"])
    except (KeyError, ValueError):
        return 0.0


def bitrate_of(info):
    try:
        return int(info["format"]["bit_rate"])
    except (KeyError, ValueError):
        return 0


def same_duration(before, after):
    a = duration_of(before)
    b = duration_of(after)
    return a == 0 or abs(a - b) <= max(0.1, a * 0.002)


def encode_png(data, settings, lossy):
    import oxipng
    candidates = [oxipng.optimize_from_memory(data, level=settings.png_level, strip=oxipng.StripChunks.safe())]
    if settings.png_lossy and lossy:
        try:
            import imagequant
            from PIL import Image
            image = Image.open(io.BytesIO(data))
            if image.mode not in ("P", "1", "L"):
                quantized = imagequant.quantize_pil_image(
                    image.convert("RGBA"),
                    dithering_level=settings.png_dithering,
                    max_colors=256,
                    min_quality=settings.png_min_quality,
                    max_quality=settings.png_max_quality,
                )
                buffer = io.BytesIO()
                quantized.save(buffer, format="PNG")
                candidates.append(oxipng.optimize_from_memory(buffer.getvalue(), level=settings.png_level, strip=oxipng.StripChunks.safe()))
        except RuntimeError:
            pass
    best = min(candidates, key=len)
    if len(best) == len(candidates[0]) or len(best) <= len(candidates[0]) * (1 - settings.min_saving):
        return best
    return candidates[0]


def encode_with_ffmpeg(path, data, kind, settings):
    with tempfile.TemporaryDirectory() as work:
        source = Path(work) / ("input" + path.suffix.lower())
        target = Path(work) / ("output" + path.suffix.lower())
        source.write_bytes(data)
        info = probe(source)
        if kind == "ogg":
            if bitrate_of(info) <= settings.ogg_threshold:
                return data
            run_ffmpeg(["-i", str(source), "-map", "0:a:0", "-map_metadata", "-1", "-c:a", "libvorbis",
                        "-q:a", str(settings.ogg_quality), "-threads", "1", str(target)])
        elif kind == "mp3":
            if bitrate_of(info) <= settings.mp3_threshold:
                return data
            run_ffmpeg(["-i", str(source), "-map", "0:a:0", "-map_metadata", "-1", "-c:a", "libmp3lame",
                        "-b:a", f"{settings.mp3_bitrate}k", "-threads", "1", str(target)])
        else:
            video = next((s for s in info.get("streams", []) if s.get("codec_type") == "video"), None)
            if video is None:
                return data
            width = int(video.get("width", 0))
            height = int(video.get("height", 0))
            scale = min(1.0, settings.video_max_width / max(width, 1), settings.video_max_height / max(height, 1))
            new_width = max(2, int(width * scale) // 2 * 2)
            new_height = max(2, int(height * scale) // 2 * 2)
            arguments = ["-i", str(source), "-map", "0:v:0", "-map", "0:a?", "-map_metadata", "-1",
                         "-vf", f"scale={new_width}:{new_height}:flags=lanczos",
                         "-c:v", "libx264", "-preset", settings.video_preset, "-crf", str(settings.video_crf),
                         "-pix_fmt", "yuv420p", "-profile:v", "high", "-movflags", "+faststart",
                         "-c:a", "aac", "-b:a", f"{settings.video_audio_bitrate}k", str(target)]
            run_ffmpeg(arguments)
        if not target.exists():
            return data
        if not same_duration(info, probe(target)):
            raise RuntimeError("duration changed")
        result = target.read_bytes()
        if len(result) > len(data) * (1 - settings.min_saving):
            return data
        return result


def encode_json(data):
    try:
        text = data.decode("utf-8-sig")
        parsed = json.loads(text)
    except (UnicodeDecodeError, ValueError):
        return data
    result = json.dumps(parsed, ensure_ascii=False, separators=(",", ":")).encode("utf-8")
    if json.loads(result.decode("utf-8")) != parsed:
        return data
    return result if len(result) < len(data) else data


def encode_xml(data):
    try:
        text = data.decode("utf-8-sig")
    except UnicodeDecodeError:
        return data
    if "<![CDATA[" in text:
        return data
    minified = XML_GAP.sub("><", XML_COMMENT.sub("", text)).strip()
    try:
        import xml.dom.minidom
        xml.dom.minidom.parseString(minified.encode("utf-8"))
    except Exception:
        return data
    result = minified.encode("utf-8")
    return result if len(result) < len(data) else data


KINDS = {
    ".png": "png",
    ".ogg": "ogg",
    ".mp3": "mp3",
    ".mp4": "video",
    ".json": "json",
    ".xml": "xml",
}


def process(job):
    path, kind, cache_dir, settings, lossy = job
    data = path.read_bytes()
    key = hashlib.sha1((settings.signature(kind) + str(lossy)).encode("utf-8") + data).hexdigest()
    cached = cache_dir / (key + path.suffix.lower()) if cache_dir else None
    hit = False
    error = None
    if cached is not None and cached.exists():
        result = cached.read_bytes()
        hit = True
    else:
        try:
            if kind == "png":
                result = encode_png(data, settings, lossy)
            elif kind in ("ogg", "mp3", "video"):
                result = encode_with_ffmpeg(path, data, kind, settings)
            elif kind == "json":
                result = encode_json(data)
            else:
                result = encode_xml(data)
        except Exception as exception:
            result = data
            error = str(exception)
        if len(result) >= len(data):
            result = data
        if cached is not None and error is None:
            temporary = cached.with_name(cached.name + ".tmp" + str(os.getpid()))
            temporary.write_bytes(result)
            os.replace(temporary, cached)
    if result != data:
        path.write_bytes(result)
    return str(path), kind, len(data), len(result), hit, error, (cached.name if cached else None)


def megabytes(value):
    return value / (1024 * 1024)


def main():
    defaults = Settings()
    parser = argparse.ArgumentParser(description="Optimize every game asset before building")
    parser.add_argument("--assets", default="assets")
    parser.add_argument("--source", default="source")
    parser.add_argument("--cache", default=None)
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    parser.add_argument("--prune", action="store_true")
    parser.add_argument("--lossless", action="store_true")
    parser.add_argument("--keep-lossless", action="append", default=[], metavar="PATTERN")
    parser.add_argument("--png-level", type=int, default=defaults.png_level)
    parser.add_argument("--png-min-quality", type=int, default=defaults.png_min_quality)
    parser.add_argument("--ogg-quality", type=int, default=defaults.ogg_quality)
    parser.add_argument("--video-crf", type=int, default=defaults.video_crf)
    parser.add_argument("--skip", action="append", default=[], choices=["png", "ogg", "mp3", "video", "json", "xml", "shaders"])
    args = parser.parse_args()

    lossless = args.lossless
    settings = Settings(
        png_level=args.png_level,
        png_lossy=not lossless,
        png_min_quality=args.png_min_quality,
        ogg_quality=args.ogg_quality,
        ogg_threshold=sys.maxsize if lossless else defaults.ogg_threshold,
        mp3_threshold=sys.maxsize if lossless else defaults.mp3_threshold,
        video_crf=args.video_crf,
    )
    skipped = set(args.skip)
    if lossless:
        skipped.update({"ogg", "mp3", "video"})
    if skipped & {"ogg", "mp3", "video"} != {"ogg", "mp3", "video"} and shutil.which("ffmpeg") is None:
        print("ffmpeg not found, skipping audio and video", file=sys.stderr)
        skipped.update({"ogg", "mp3", "video"})

    assets = Path(args.assets)
    source = Path(args.source)
    cache_dir = Path(args.cache) if args.cache else None
    if cache_dir is not None:
        cache_dir.mkdir(parents=True, exist_ok=True)

    start = time.time()
    totals = {}

    if "shaders" not in skipped:
        before = after = count = 0
        files = sorted(p for p in assets.rglob("*") if p.suffix.lower() in SHADER_EXTENSIONS)
        results = [optimize_shader_file(path) for path in files]
        if source.exists():
            results += [optimize_haxe_shaders(path) for path in sorted(source.rglob("*.hx"))]
        for a, b in results:
            if a == 0:
                continue
            before, after, count = before + a, after + b, count + 1
        totals["shaders"] = [count, before, after, 0, 0]

    patterns = LOSSLESS_PATTERNS + tuple(args.keep_lossless)
    jobs = []
    for path in sorted(p for p in assets.rglob("*") if p.is_file()):
        kind = KINDS.get(path.suffix.lower())
        if kind is None or kind in skipped:
            continue
        relative = path.relative_to(assets).as_posix()
        lossy = not any(fnmatch.fnmatch(relative, pattern) for pattern in patterns)
        jobs.append((path, kind, cache_dir, settings, lossy))

    heavy = [job for job in jobs if job[1] == "video"]
    light = [job for job in jobs if job[1] != "video"]
    used = set()
    results = []
    with ProcessPoolExecutor(max_workers=max(1, args.jobs)) as pool:
        results.extend(pool.map(process, light, chunksize=2))
    for job in heavy:
        results.append(process(job))

    for name, kind, before, after, hit, error, cache_name in results:
        entry = totals.setdefault(kind, [0, 0, 0, 0, 0])
        entry[0] += 1
        entry[1] += before
        entry[2] += after
        entry[3] += 1 if hit else 0
        if error:
            entry[4] += 1
            print(f"Skipped {name}: {error}", file=sys.stderr)
        if cache_name:
            used.add(cache_name)

    if args.prune and cache_dir is not None:
        for entry in cache_dir.iterdir():
            if entry.name not in used:
                entry.unlink()

    total_before = total_after = 0
    print(f"{'Type':<8}{'Files':>7}{'Cached':>8}{'Failed':>8}{'Before':>12}{'After':>12}{'Saved':>8}")
    for kind, (count, before, after, hits, failures) in sorted(totals.items()):
        total_before += before
        total_after += after
        saved = (1 - after / before) * 100 if before else 0
        print(f"{kind:<8}{count:>7}{hits:>8}{failures:>8}{megabytes(before):>10.2f}MB{megabytes(after):>10.2f}MB{saved:>7.1f}%")
    saved = (1 - total_after / total_before) * 100 if total_before else 0
    print(f"Total: {megabytes(total_before):.2f} MB -> {megabytes(total_after):.2f} MB ({saved:.1f}% smaller) in {time.time() - start:.1f}s")


if __name__ == "__main__":
    main()
