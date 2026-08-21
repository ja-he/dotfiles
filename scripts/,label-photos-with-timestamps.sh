#!/usr/bin/env bash
# Copy jpgs from INPUT to OUTPUT with the EXIF capture date/time
# stamped on the image. Input files are never modified.
set -euo pipefail

usage() {
    cat <<EOF
Usage: $(basename "$0") [-h|--help] INPUT_DIR OUTPUT_DIR
       $(basename "$0") [-h|--help] INPUT_FILE OUTPUT

Copy jpgs to OUTPUT with the photo's EXIF DateTimeOriginal stamped in the
bottom-right corner (white monospaced text on a semi-transparent black box,
sized relative to the image).

  INPUT_DIR    directory containing the source .jpg files (read-only)
  OUTPUT_DIR   directory for the annotated copies (created if missing)

  INPUT_FILE   a single source .jpg (read-only)
  OUTPUT       destination file path, or a directory (if it already exists
               or ends in '/'), in which case the source name is kept.
               Parent directories are created as needed.

Files without a DateTimeOriginal tag are skipped with a warning.
Existing files of the same name in the output are overwritten.

Options:
  -h, --help   show this help and exit

Requires: ImageMagick (magick), exiftool, GNU parallel (directory mode only).
EOF
}

for arg in "$@"; do
    case $arg in
        -h|--help) usage; exit 0 ;;
    esac
done

if [[ $# -ne 2 ]]; then
    echo "error: expected exactly 2 arguments, got $#" >&2
    echo >&2
    usage >&2
    exit 1
fi

input=$1
output=$2

stamp() {
    local f=$1 out=$2
    local name dt
    name=$(basename "$f")
    dt=$(exiftool -s3 -d '%Y-%m-%d %H:%M:%S' -DateTimeOriginal "$f")
    if [[ -z "$dt" ]]; then
        echo "SKIPPED (no DateTimeOriginal): $name" >&2
        return 0
    fi
    magick "$f" -auto-orient -gravity southeast \
        -font JetBrains-Mono-SemiBold \
        -fill white -undercolor '#00000080' \
        -pointsize '%[fx:max(w,h)*0.035]' \
        -annotate +30+30 "$dt" "$out"
    echo "$name -> $out ($dt)"
}
export -f stamp

if [[ -d $input ]]; then
    outdir=$output
    mkdir -p "$outdir"

    shopt -s nullglob
    jpgs=("$input"/*.jpg)
    if (( ${#jpgs[@]} == 0 )); then
        echo "error: no .jpg files found in '$input'" >&2
        exit 1
    fi

    parallel --bar stamp {} "$outdir/{/}" ::: "${jpgs[@]}"

elif [[ -f $input ]]; then
    # OUTPUT is a directory if it already exists as one or ends in '/',
    # otherwise it is the destination file path.
    if [[ -d $output || $output == */ ]]; then
        mkdir -p "$output"
        outfile="${output%/}/$(basename "$input")"
    else
        mkdir -p "$(dirname "$output")"
        outfile=$output
    fi

    stamp "$input" "$outfile"

else
    echo "error: input '$input' is not an existing file or directory" >&2
    exit 1
fi
