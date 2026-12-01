import argparse
import hashlib
import os
import re
import sys
import time
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import oxipng

SHADER_EXTENSIONS = {".frag", ".vert", ".glsl"}
SHADER_META = re.compile(r"(@:gl(?:Fragment|Vertex)(?:Source|Header|Body)\(\s*)([\"'])((?:(?!\2).)*)\2(\s*(?:,\s*\w+\s*)?\))", re.S)
BLOCK_COMMENT = re.compile(r"/\*.*?\*/", re.S)
LINE_COMMENT = re.compile(r"//[^\n]*")
SPACES = re.compile(r"[ \t]+")
PUNCTUATION = re.compile(r"\s*([{}()\[\];,=*/<>!&|?:])\s*")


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


def optimize_png(job):
    path, cache_dir, level = job
    data = path.read_bytes()
    key = hashlib.sha1(data).hexdigest()
    cached = cache_dir / (key + ".png") if cache_dir else None
    hit = False
    if cached is not None and cached.exists():
        result = cached.read_bytes()
        hit = True
    else:
        try:
            result = oxipng.optimize_from_memory(data, level=level, strip=oxipng.StripChunks.safe())
        except Exception as error:
            return str(path), len(data), len(data), False, str(error), key
        if len(result) >= len(data):
            result = data
        if cached is not None:
            tmp = cached.with_suffix(".tmp" + str(os.getpid()))
            tmp.write_bytes(result)
            os.replace(tmp, cached)
    if result != data:
        path.write_bytes(result)
    return str(path), len(data), len(result), hit, None, key


def megabytes(value):
    return value / (1024 * 1024)


def main():
    parser = argparse.ArgumentParser(description="Optimize sprites and shaders before building")
    parser.add_argument("--assets", default="assets")
    parser.add_argument("--source", default="source")
    parser.add_argument("--cache", default=None)
    parser.add_argument("--level", type=int, default=2)
    parser.add_argument("--jobs", type=int, default=os.cpu_count() or 2)
    parser.add_argument("--skip-png", action="store_true")
    parser.add_argument("--skip-shaders", action="store_true")
    parser.add_argument("--prune", action="store_true")
    args = parser.parse_args()

    assets = Path(args.assets)
    source = Path(args.source)
    cache_dir = Path(args.cache) if args.cache else None
    if cache_dir is not None:
        cache_dir.mkdir(parents=True, exist_ok=True)

    if not args.skip_shaders:
        before = after = count = 0
        for path in sorted(p for p in assets.rglob("*") if p.suffix.lower() in SHADER_EXTENSIONS):
            a, b = optimize_shader_file(path)
            before, after, count = before + a, after + b, count + 1
        for path in sorted(source.rglob("*.hx")):
            a, b = optimize_haxe_shaders(path)
            if a != b:
                before, after, count = before + a, after + b, count + 1
        print(f"Shaders: {count} files, {before} -> {after} bytes")

    if not args.skip_png:
        start = time.time()
        pngs = sorted(assets.rglob("*.png"))
        jobs = [(path, cache_dir, args.level) for path in pngs]
        before = after = hits = failures = 0
        used = set()
        with ProcessPoolExecutor(max_workers=args.jobs) as pool:
            for name, a, b, hit, error, key in pool.map(optimize_png, jobs, chunksize=4):
                used.add(key + ".png")
                before += a
                after += b
                hits += 1 if hit else 0
                if error:
                    failures += 1
                    print(f"Skipped {name}: {error}", file=sys.stderr)
        if args.prune and cache_dir is not None:
            for entry in cache_dir.iterdir():
                if entry.name not in used:
                    entry.unlink()
        saved = before - after
        print(f"Sprites: {len(pngs)} files ({hits} cached, {failures} skipped), "
              f"{megabytes(before):.1f} MB -> {megabytes(after):.1f} MB, saved {megabytes(saved):.1f} MB in {time.time() - start:.1f}s")


if __name__ == "__main__":
    main()
