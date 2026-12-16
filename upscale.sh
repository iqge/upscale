#!/usr/bin/env bash
# upscale.sh — portable Real-ESRGAN image upscaler + compressor.
#
# Copy this single file to any macOS/Linux machine. It finds (or installs) the
# realesrgan-ncnn-vulkan binary and needs ImageMagick (or ffmpeg / sips) only for
# jpg output, compression and non-png/jpg/webp inputs.
#
# Run `upscale.sh --help` for usage.

set -u

VERSION="1.0"
RELEASE_BASE="https://github.com/xinntao/Real-ESRGAN/releases/download/v0.2.5.0"
DEFAULT_HOME="${REALESRGAN_DIR:-$HOME/tools/realesrgan}"

usage() {
  cat <<'EOF'
Usage: upscale.sh [options] <input> [output]

Upscale an image with Real-ESRGAN, optionally write jpg/png copies and compress.

Output
  [output]            Output path. Omitted -> "<input name>_upscale.png" AND ".jpg" next to the input.
                      Given with an extension -> only that format (unless -jpg/-png/-webp are passed).
  -jpg, --jpg         Also/only write a .jpg   (output stem is reused)
  -png, --png         Also/only write a .png
  -webp, --webp       Also/only write a .webp
                      Pass several flags (e.g. -jpg -png) to get all formats in one run.

Quality / weight
  -s, --scale N       2, 3 or 4 (default 4)
  --hq                Photo model realesrgan-x4plus (default; tiled + single-threaded to stay light)
  --anime             Anime-art model realesrgan-x4plus-anime (tiled)
  --fast              Light model realesr-animevideov3 (~7x faster, ~10x less RAM, lower quality)
  -t, --tile N        Override tile size (smaller = less RAM, 0 = auto)
  --no-nice           Don't lower process priority (default runs at nice 10)

Compression
  -c, --compress      Compress the result(s): strip metadata, optimise encoding
  -q, --quality N     Lossy quality 1-100 for jpg/webp when compressing (default 80;
                      without --compress jpg/webp use 95)
  --compress-only     Skip upscaling, only convert/compress the input

Other
  --install           Download the Real-ESRGAN binary + models to ~/tools/realesrgan
  -h, --help          Show this help
  --version           Show version

Env: REALESRGAN_DIR (folder containing the binary + models/), REALESRGAN_BIN.

Examples
  upscale.sh photo.jpg                       # -> photo_upscale.png + photo_upscale.jpg
  upscale.sh "my holiday pic.png" -jpg       # -> only my holiday pic_upscale.jpg
  upscale.sh in.png out.png -c -q 70         # compressed 4x
  upscale.sh photo.jpg --fast                # quick/light preview
  upscale.sh big.jpg --compress-only -jpg -q 60
EOF
}

die()  { echo "upscale: $*" >&2; exit 1; }
warn() { echo "upscale: $*" >&2; }

# ---------- defaults ----------
scale=4; model_kind=hq; tile=""; do_nice=1
compress=0; quality=""; compress_only=0
want_jpg=0; want_png=0; want_webp=0
positional=()

while [ $# -gt 0 ]; do
  case "$1" in
    -h|--help) usage; exit 0 ;;
    --version) echo "upscale.sh $VERSION"; exit 0 ;;
    --install) do_install=1 ;;
    -jpg|--jpg|-jpeg|--jpeg) want_jpg=1 ;;
    -png|--png) want_png=1 ;;
    -webp|--webp) want_webp=1 ;;
    -s|--scale) shift; [ $# -gt 0 ] || die "--scale needs a value"; scale="$1" ;;
    --scale=*) scale="${1#*=}" ;;
    --fast) model_kind=fast ;;
    --hq|--photo) model_kind=hq ;;
    --anime) model_kind=anime ;;
    -t|--tile) shift; [ $# -gt 0 ] || die "--tile needs a value"; tile="$1" ;;
    --tile=*) tile="${1#*=}" ;;
    --no-nice) do_nice=0 ;;
    -c|--compress) compress=1 ;;
    -q|--quality) shift; [ $# -gt 0 ] || die "--quality needs a value"; quality="$1"; compress=1 ;;
    --quality=*) quality="${1#*=}"; compress=1 ;;
    --compress-only) compress_only=1; compress=1 ;;
    --) shift; while [ $# -gt 0 ]; do positional+=("$1"); shift; done; break ;;
    -*) die "unknown option: $1 (try --help)" ;;
    *) positional+=("$1") ;;
  esac
  shift
done

# ---------- install ----------
find_bin() {
  local d
  if [ -n "${REALESRGAN_BIN:-}" ] && [ -x "$REALESRGAN_BIN" ]; then echo "$REALESRGAN_BIN"; return 0; fi
  local script_dir; script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd)"
  for d in "$DEFAULT_HOME" "$script_dir/realesrgan" "$script_dir"; do
    [ -x "$d/realesrgan-ncnn-vulkan" ] && { echo "$d/realesrgan-ncnn-vulkan"; return 0; }
  done
  command -v realesrgan-ncnn-vulkan 2>/dev/null && return 0
  return 1
}

install_realesrgan() {
  local os zip tmp
  case "$(uname -s)" in
    Darwin) zip="realesrgan-ncnn-vulkan-20220424-macos.zip" ;;
    Linux)  zip="realesrgan-ncnn-vulkan-20220424-ubuntu.zip" ;;
    *) die "--install supports macOS and Linux only" ;;
  esac
  command -v curl  >/dev/null || die "curl is required for --install"
  command -v unzip >/dev/null || die "unzip is required for --install"
  tmp="$(mktemp -d)" || die "cannot create temp dir"
  echo "Downloading $zip ..."
  curl -fL --progress-bar -o "$tmp/$zip" "$RELEASE_BASE/$zip" || { rm -rf "$tmp"; die "download failed"; }
  mkdir -p "$DEFAULT_HOME" || die "cannot create $DEFAULT_HOME"
  unzip -oq "$tmp/$zip" -d "$tmp/x" || { rm -rf "$tmp"; die "unzip failed"; }
  # Zip may or may not contain a top-level folder.
  local src="$tmp/x"
  [ -f "$src/realesrgan-ncnn-vulkan" ] || src="$(dirname "$(find "$tmp/x" -name realesrgan-ncnn-vulkan -type f | head -n1)")"
  cp -R "$src"/. "$DEFAULT_HOME"/ && chmod +x "$DEFAULT_HOME/realesrgan-ncnn-vulkan"
  [ "$(uname -s)" = Darwin ] && xattr -dr com.apple.quarantine "$DEFAULT_HOME" 2>/dev/null
  rm -rf "$tmp"
  echo "Installed to $DEFAULT_HOME"
}

if [ "${do_install:-0}" = 1 ]; then install_realesrgan; [ ${#positional[@]} -eq 0 ] && exit 0; fi

# ---------- validate args ----------
case "$scale" in 2|3|4) ;; *) die "--scale must be 2, 3 or 4" ;; esac
if [ -n "$quality" ]; then
  case "$quality" in ''|*[!0-9]*) die "--quality must be a number 1-100" ;; esac
  [ "$quality" -ge 1 ] && [ "$quality" -le 100 ] || die "--quality must be 1-100"
fi
[ -n "$tile" ] && { case "$tile" in *[!0-9]*) die "--tile must be a number" ;; esac; }

[ ${#positional[@]} -ge 1 ] || { usage >&2; exit 1; }

# ---------- resolve input/output (tolerates unquoted paths containing spaces) ----------
input=""; output=""
first="${positional[0]}"
if [ -f "$first" ]; then
  input="$first"
  if [ ${#positional[@]} -ge 2 ]; then
    # Remaining args: if they were an unquoted spaced output, join them.
    rest=("${positional[@]:1}"); output="${rest[*]}"
  fi
else
  # Try progressively joining args with spaces until a file exists.
  joined="$first"; i=1; found=0
  while [ $i -lt ${#positional[@]} ]; do
    joined="$joined ${positional[$i]}"; i=$((i+1))
    if [ -f "$joined" ]; then
      input="$joined"; found=1
      if [ $i -lt ${#positional[@]} ]; then rest=("${positional[@]:$i}"); output="${rest[*]}"; fi
      break
    fi
  done
  [ $found = 1 ] || die "input file not found: $first"
fi

in_dir="$(dirname -- "$input")"
in_base="$(basename -- "$input")"
case "$in_base" in
  *.*) in_name="${in_base%.*}"; in_ext="$(printf '%s' "${in_base##*.}" | tr '[:upper:]' '[:lower:]')" ;;
  *)   in_name="$in_base"; in_ext="png" ;;
esac

explicit_output=0; [ -n "$output" ] && explicit_output=1
if [ -z "$output" ]; then
  suffix="_upscale"; [ $compress_only = 1 ] && suffix="_compressed"
  out_stem="$in_dir/${in_name}${suffix}"
  out_ext="$in_ext"
else
  case "$(basename -- "$output")" in
    *.*) out_ext="$(printf '%s' "${output##*.}" | tr '[:upper:]' '[:lower:]')"; out_stem="${output%.*}" ;;
    *)   out_ext="$in_ext"; out_stem="$output" ;;
  esac
fi
[ "$out_ext" = jpeg ] && out_ext=jpg

# Formats to write: explicit flags win; otherwise the output's extension.
formats=()
if [ $((want_jpg + want_png + want_webp)) -gt 0 ]; then
  [ $want_jpg  = 1 ] && formats+=(jpg)
  [ $want_png  = 1 ] && formats+=(png)
  [ $want_webp = 1 ] && formats+=(webp)
elif [ "$explicit_output" = 1 ]; then
  case "$out_ext" in
    jpg|png|webp) formats+=("$out_ext") ;;
    *) formats+=(png) ;;
  esac
else
  formats+=(png jpg)   # default: both
fi

for f in "${formats[@]}"; do
  [ "$(cd "$(dirname -- "$out_stem.$f")" 2>/dev/null && pwd)/$(basename -- "$out_stem.$f")" = "$(cd "$in_dir" && pwd)/$in_base" ] \
    && die "output would overwrite the input: $out_stem.$f"
done
mkdir -p "$(dirname -- "$out_stem")" || die "cannot create output directory"

# ---------- tooling ----------
IM=""
if command -v magick >/dev/null 2>&1; then IM="magick"
elif command -v convert >/dev/null 2>&1 && convert -version 2>/dev/null | grep -qi imagemagick; then IM="convert"; fi
HAS_FFMPEG=0; command -v ffmpeg >/dev/null 2>&1 && HAS_FFMPEG=1
HAS_SIPS=0;   command -v sips   >/dev/null 2>&1 && HAS_SIPS=1

work="$(mktemp -d)" || die "cannot create temp dir"
trap 'rm -rf "$work"' EXIT

fsize() { wc -c < "$1" | tr -d ' '; }
human() {
  awk -v b="$1" 'BEGIN{ s="B KB MB GB"; split(s,u," "); i=1; while(b>=1024 && i<4){b/=1024;i++} printf "%.1f %s", b, u[i] }'
}

# Safe, space-free working copy of the input (also converts unsupported formats).
case "$in_ext" in
  jpg|jpeg|png|webp)
    cp -- "$input" "$work/in.$([ "$in_ext" = jpeg ] && echo jpg || echo "$in_ext")" || die "cannot read input"
    work_in="$(ls "$work"/in.* | head -n1)" ;;
  *)
    work_in="$work/in.png"
    if [ -n "$IM" ]; then "$IM" "$input[0]" "$work_in" 2>/dev/null || die "cannot convert $in_ext input"
    elif [ $HAS_FFMPEG = 1 ]; then ffmpeg -loglevel error -y -i "$input" "$work_in" || die "cannot convert $in_ext input"
    elif [ $HAS_SIPS = 1 ]; then sips -s format png "$input" --out "$work_in" >/dev/null || die "cannot convert $in_ext input"
    else die "input format .$in_ext needs ImageMagick, ffmpeg or sips"; fi ;;
esac

# ---------- upscale ----------
src="$work_in"
if [ $compress_only = 0 ]; then
  bin="$(find_bin)" || die "realesrgan-ncnn-vulkan not found. Run: upscale.sh --install"
  bin_dir="$(dirname "$bin")"
  models="${REALESRGAN_MODELS:-$bin_dir/models}"
  [ -d "$models" ] || die "models folder not found: $models"

  run_scale="$scale"; post_resize=""
  case "$model_kind" in
    fast)  model="realesr-animevideov3"; : "${tile:=0}"; jobs="1:2:2" ;;
    hq)    model="realesrgan-x4plus";       : "${tile:=128}"; jobs="1:1:1" ;;
    anime) model="realesrgan-x4plus-anime"; : "${tile:=128}"; jobs="1:1:1" ;;
  esac
  if [ "$model_kind" != fast ] && [ "$scale" != 4 ]; then
    run_scale=4; post_resize="$(awk -v s="$scale" 'BEGIN{printf "%d%%", s/4*100}')"
    [ -n "$IM" ] || die "--hq/--anime with --scale $scale needs ImageMagick (or use --scale 4)"
  fi

  up="$work/up.png"
  cmd=("$bin" -i "$work_in" -o "$up" -s "$run_scale" -n "$model" -m "$models" -t "$tile" -j "$jobs")
  [ $do_nice = 1 ] && cmd=(nice -n 10 "${cmd[@]}")
  echo "Upscaling ${scale}x ($model) ..."
  t0=$(date +%s)
  "${cmd[@]}" 2>&1 | tr '\r' '\n' | tee "$work/log.txt" | awk '/%$/ { printf "\r  progress: %s ", $0; fflush() } END { printf "\r%30s\r", "" }' >&2
  rc=${PIPESTATUS[0]}
  [ "$rc" = 0 ] || { tail -n 5 "$work/log.txt" >&2; die "realesrgan failed"; }
  echo "  upscaled in $(( $(date +%s) - t0 ))s"
  [ -s "$up" ] || { tail -n 5 "$work/log.txt" >&2; die "realesrgan produced no output"; }
  [ -n "$post_resize" ] && { "$IM" "$up" -resize "$post_resize" "$work/up_resized.png" && up="$work/up_resized.png"; }
  src="$up"
fi

# ---------- encode ----------
# encode <src> <dst> <fmt>
encode() {
  local s="$1" d="$2" f="$3" q
  if [ -n "$quality" ]; then q="$quality"; elif [ $compress = 1 ]; then q=80; else q=95; fi

  if [ -n "$IM" ]; then
    local args=()
    [ $compress = 1 ] && args+=(-strip)
    case "$f" in
      jpg)  "$IM" "$s" -background white -alpha remove -alpha off "${args[@]}" \
              -sampling-factor 4:2:0 -interlace Plane -quality "$q" "$d" ;;
      webp) "$IM" "$s" "${args[@]}" -quality "$q" -define webp:method=6 "$d" ;;
      png)
        if [ $compress = 1 ]; then
          "$IM" "$s" -strip -define png:compression-level=9 -define png:compression-strategy=1 "$d"
        else
          cp -- "$s" "$d"
        fi ;;
    esac
  elif [ $HAS_FFMPEG = 1 ]; then
    case "$f" in
      jpg)  ffmpeg -loglevel error -y -i "$s" -q:v "$(awk -v q="$q" 'BEGIN{v=int((100-q)*29/100)+2; print v}')" "$d" ;;
      webp) ffmpeg -loglevel error -y -i "$s" -quality "$q" "$d" ;;
      png)  if [ $compress = 1 ]; then ffmpeg -loglevel error -y -i "$s" -compression_level 9 "$d"; else cp -- "$s" "$d"; fi ;;
    esac
  elif [ $HAS_SIPS = 1 ] && [ "$f" != webp ]; then
    case "$f" in
      jpg) sips -s format jpeg -s formatOptions "$q" "$s" --out "$d" >/dev/null ;;
      png) sips -s format png "$s" --out "$d" >/dev/null ;;
    esac
  else
    [ "$f" = png ] && [ $compress = 0 ] && { cp -- "$s" "$d"; return; }
    warn "need ImageMagick (or ffmpeg/sips) for .$f output / compression"; return 1
  fi
}

# Extra lossless/near-lossless PNG squeeze if a dedicated tool is present.
squeeze_png() {
  local p="$1"
  if command -v oxipng >/dev/null 2>&1; then oxipng -q -o 3 --strip safe "$p" >/dev/null 2>&1
  elif command -v pngquant >/dev/null 2>&1 && [ -n "$quality" ]; then
    pngquant --force --skip-if-larger --quality "$((quality>20?quality-20:0))-$quality" --output "$p" "$p" >/dev/null 2>&1
  fi
}

in_size="$(fsize "$input")"
status=0
for f in "${formats[@]}"; do
  dest="$out_stem.$f"
  tmp_out="$work/final.$f"
  if encode "$src" "$tmp_out" "$f" && [ -s "$tmp_out" ]; then
    [ "$f" = png ] && [ $compress = 1 ] && squeeze_png "$tmp_out"
    mv -f -- "$tmp_out" "$dest" || { warn "cannot write $dest"; status=1; continue; }
    dims=""
    [ -n "$IM" ] && dims="$("$IM" identify -format '%wx%h' "$dest[0]" 2>/dev/null)"
    echo "✔ $dest  ${dims:+($dims) }$(human "$(fsize "$dest")")  [input $(human "$in_size")]"
  else
    warn "failed to write .$f"; status=1
  fi
done
exit $status
