"""File de generations FLUX.2 locales, reprenable : python queue.py <dossier de sortie> [--limit N]

Chaque image prend puis rend le verrou GPU partage (tools/capture/gpu_lock.sh). Une planche par groupe.
"""
import argparse, io, json, os, re, sys, time, urllib.request, uuid
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[3]
BENCH = Path("E:/Softwares/game-workbench")
sys.path.insert(0, str(BENCH / "src"))
from workbench.comfy import fill, generate  # noqa: E402

BASE = "http://127.0.0.1:8188"
LOCK = Path(os.environ["LOCALAPPDATA"]) / "Temp/alchi-gun-gpu.lock"
STYLE = ("16-bit pixel art game asset, large crisp square pixels, dark 1 pixel outline, 3 to 4 flat tones per material, "
         "light from top left, three-quarter top-down view, muted worn palette of leather, slate, brass, brick and iron, "
         "one single subject centered, plain flat light grey background, no text, no frame, no cast shadow. ")

def jobs():
    data = json.loads((Path(__file__).parent / "jobs.json").read_text(encoding="utf-8"))
    for group in data["groups"]:
        for name, prompt in group["items"].items():
            for seed in group["seeds"]:
                yield group["name"], name, seed, STYLE + prompt, group.get("refs")
    for path in sorted((ROOT / "resources/Ingredients").glob("*.tres")):
        text = path.read_text(encoding="utf-8")
        field = lambda key: (re.search(rf'^{key} = "(.*?)"', text, re.M | re.S) or [None, ""])[1]
        prompt = f"Small alchemy ingredient icon, bold readable silhouette, vivid accent colour: {field('nom')}. {field('description')}"
        for seed in data["ingredient_seeds"]:
            yield "ingredients", path.stem, seed, STYLE + prompt, None

def upload(path):
    image = Image.open(ROOT / path).convert("RGBA")
    image = image.crop(image.getbbox())
    zoom = max(1, 900 // max(image.size))
    image = image.resize((image.width * zoom, image.height * zoom), Image.NEAREST)
    canvas = Image.new("RGB", (1008, 1008), (205, 205, 205))
    canvas.paste(image, ((1008 - image.width) // 2, (1008 - image.height) // 2), image)
    buffer = io.BytesIO(); canvas.save(buffer, "PNG")
    name, mark = "alchigun_" + Path(path).name, uuid.uuid4().hex
    body = (f'--{mark}\r\nContent-Disposition: form-data; name="overwrite"\r\n\r\ntrue\r\n--{mark}\r\nContent-Disposition: form-data; '
            f'name="image"; filename="{name}"\r\nContent-Type: image/png\r\n\r\n').encode() + buffer.getvalue() + f"\r\n--{mark}--\r\n".encode()
    urllib.request.urlopen(urllib.request.Request(BASE + "/upload/image", body, {"Content-Type": f"multipart/form-data; boundary={mark}"}), timeout=30).read()
    return name

def sheet(out, group):
    files = sorted((out / group).glob("*.png"))
    board = Image.new("RGB", (8 * 170, (len(files) + 7) // 8 * 186), (40, 40, 48))
    for i, file in enumerate(files):
        x, y = i % 8 * 170, i // 8 * 186
        board.paste(Image.open(file).convert("RGB").resize((168, 168)), (x, y))
        ImageDraw.Draw(board).text((x + 2, y + 170), file.stem[:27], fill=(230, 230, 230))
    board.save(out / f"planche_{group}.png")

def main():
    parser = argparse.ArgumentParser(); parser.add_argument("out", type=Path); parser.add_argument("--limit", type=int, default=0)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True); (args.out / ".gdignore").touch()
    graphs = {k: json.loads((BENCH / f"graphs/flux2-klein-{k}.json").read_text(encoding="utf-8")) for k in ("text", "reference")}
    todo = [j for j in jobs() if not (args.out / j[0] / f"{j[1]}-{j[2]}.png").exists()]
    if args.limit: todo = todo[:args.limit]
    uploaded, failures, started = {}, 0, time.monotonic()
    print(f"{len(todo)} images a produire", flush=True)
    for index, (group, name, seed, prompt, refs) in enumerate(todo):
        values = {"prompt": prompt, "seed": seed}
        for i, ref in enumerate(refs or [], 1):
            uploaded.setdefault(ref, None)
            uploaded[ref] = uploaded[ref] or upload(ref)
            values[f"image{i}"] = uploaded[ref]
        while True:
            try: LOCK.mkdir(); break
            except FileExistsError: time.sleep(2)
        try:
            images, seconds = generate(BASE, fill(graphs["reference" if refs else "text"], values), 600)
            target = args.out / group / f"{name}-{seed}.png"; target.parent.mkdir(exist_ok=True); target.write_bytes(images[0])
            print(f"{index + 1}/{len(todo)} {group}/{name}-{seed} {seconds:.0f} s", flush=True)
        except Exception as error:
            failures += 1; print(f"ECHEC {group}/{name}-{seed} : {str(error)[:200]}", flush=True)
        finally:
            LOCK.rmdir()
        if failures >= 5: print("ARRET : 5 echecs", flush=True); break
        time.sleep(3)
    for folder in args.out.iterdir():
        if folder.is_dir(): sheet(args.out, folder.name)
    print(f"fin : {failures} echecs, {(time.monotonic() - started) / 60:.0f} min", flush=True)
    return failures >= 5

if __name__ == "__main__":
    raise SystemExit(main())
