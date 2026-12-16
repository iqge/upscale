# upscale

A single-file, portable shell script that upscales images with [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) (ncnn-Vulkan build), writes JPG/PNG/WebP copies, and optionally compresses the result.

- **Quality by default** — uses the `realesrgan-x4plus` photo model, tiled and single-threaded at low priority so it doesn't hog your machine.
- **Handles spaces** in file names, quoted or not.
- **Both PNG and JPG by default** — no output given → `<name>_upscale.png` and `<name>_upscale.jpg` next to the input.
- **Pick formats** — `-jpg`, `-png`, `-webp`, alone or combined.
- **Live progress** and elapsed time while upscaling.
- **Compression** — `-c` / `-q N`, or `--compress-only` without upscaling.
- **Portable** — one bash file; `--install` fetches the binary and models.

## Requirements

| Needed for | Tool |
|---|---|
| Upscaling | `realesrgan-ncnn-vulkan` + models (installed by `--install`) |
| `--install` | `curl`, `unzip` |
| JPG/WebP output, compression, non-PNG/JPG/WebP input | ImageMagick (`magick`), or fall back to `ffmpeg` / `sips` (macOS) |
| Extra PNG shrinking (optional) | `oxipng` or `pngquant` |

Supported OS: macOS and Linux (x86_64, with a Vulkan-capable GPU/driver). Bash 3.2+ (the macOS default works).

## Setup

### 1. Get the script

```bash
git clone https://github.com/iqge/upscale.git
cd upscale
chmod +x upscale.sh
```

### 2. Install the Real-ESRGAN binary and models (once)

```bash
./upscale.sh --install
```

This downloads the official `v0.2.5.0` release into `~/tools/realesrgan`. To use another location, set `REALESRGAN_DIR` before running (the folder must contain `realesrgan-ncnn-vulkan` and a `models/` folder).

### 3. Install ImageMagick (recommended)

```bash
brew install imagemagick            # macOS
sudo apt install imagemagick        # Debian/Ubuntu
```

### 4. Put it on your PATH as `upscale`

```bash
mkdir -p ~/bin
ln -s "$PWD/upscale.sh" ~/bin/upscale
echo 'export PATH="$HOME/bin:$PATH"' >> ~/.zshrc    # or ~/.bashrc, if ~/bin isn't on PATH yet
```

Open a new shell, then `upscale --help`.

## Usage

```text
upscale [options] <input> [output]
```

```bash
upscale photo.jpg                              # -> photo_upscale.png + photo_upscale.jpg (4x)
upscale "my holiday pic.png" -jpg              # -> only my holiday pic_upscale.jpg
upscale photo.jpg -jpg -c -q 75                # upscale, then compress to JPG q75
upscale in.png out.png -s 2                    # 2x, explicit output
upscale big.jpg --compress-only -jpg -q 60     # compress only, no upscaling
upscale photo.jpg --fast                       # quick, light preview
```

### Options

| Option | Description |
|---|---|
| `[output]` | Output path. Omitted → `<input name>_upscale.png` **and** `.jpg` beside the input. With an extension → only that format |
| `-jpg`, `-png`, `-webp` (also `--jpg` etc.) | Write only these formats; combine freely. Overrides the default and the output's extension |
| `-s`, `--scale N` | `2`, `3` or `4` (default `4`) |
| `--hq` | Photo model `realesrgan-x4plus` (**default**) |
| `--anime` | Anime-art model `realesrgan-x4plus-anime` |
| `--fast` | Light model `realesr-animevideov3` — ~7x faster, ~10x less RAM, lower quality |
| `-t`, `--tile N` | Tile size override (smaller = less RAM, `0` = auto) |
| `--no-nice` | Don't lower the process priority |
| `-c`, `--compress` | Strip metadata and optimise encoding |
| `-q`, `--quality N` | Lossy quality 1–100 for JPG/WebP (default 80 when compressing, 95 otherwise); implies `-c` |
| `--compress-only` | Skip upscaling; just convert/compress the input |
| `--install` | Download the Real-ESRGAN binary and models |
| `-h`, `--help` / `--version` | Help / version |

### Environment variables

| Variable | Purpose |
|---|---|
| `REALESRGAN_DIR` | Folder containing `realesrgan-ncnn-vulkan` and `models/` (default `~/tools/realesrgan`) |
| `REALESRGAN_BIN` | Full path to the binary, if it lives elsewhere |
| `REALESRGAN_MODELS` | Models folder override |

The binary is also found next to the script (`./realesrgan/`) or on `PATH`.

## Notes

- **PNG files are large** (a 1254px image upscaled 4x gives a ~50 MB PNG). Use `-jpg -c`, `-webp -c`, or `-c` for smaller files.
- **Upscale first, compress last.** Use `-c` on the final deliverable; compressing and re-upscaling adds artifacts.
- `--hq`/`--anime` only ship a 4x model. For `-s 2`/`-s 3` the script upscales 4x and downsizes with ImageMagick.
- The script never overwrites the input file and exits with an error if the output path equals it.
- Typical cost on a 640px image upscaled 4x (Apple Silicon): `--hq` ≈ 11 s / ~0.9 GB RAM, `--fast` ≈ 1.6 s / ~130 MB.

## Troubleshooting

| Problem | Fix |
|---|---|
| `realesrgan-ncnn-vulkan not found` | Run `upscale --install`, or set `REALESRGAN_DIR` |
| macOS "cannot be opened" for the binary | `xattr -dr com.apple.quarantine ~/tools/realesrgan` (`--install` does this already) |
| Linux: Vulkan / GPU errors | Install your GPU's Vulkan driver (e.g. `mesa-vulkan-drivers`) and check `vulkaninfo` |
| Out of memory on huge images | Use `-t 64`, or `--fast` |
| JPG/WebP output or `-c` fails | Install ImageMagick |

## Credits

Upscaling is done by [Real-ESRGAN](https://github.com/xinntao/Real-ESRGAN) (BSD-3-Clause) via [realesrgan-ncnn-vulkan](https://github.com/xinntao/Real-ESRGAN-ncnn-vulkan). This repo only wraps it.
