#!/bin/sh
# Writes an index of the code to .index/, one file for each package, so that nobody has to read all of it to find
# something: the notes of docs/code about each source file, and below them its signatures.
#   scripts/index.sh           writes the index, and names the notes that are older than their file
#   scripts/index.sh hook      once: lets git run it before each commit
#   scripts/index.sh seen FILE...   after you compared the note of a file with its code
# A note starts with "## path hash", for a file or a folder. The hash is that of the file when the note was last right.
set -eu
cd "$(dirname "$0")/.."

# A note may also be about a folder. Then it is about all files in it that git knows.
hash() {
    if [ -d "$1" ]; then git ls-files -z "$1" | xargs -0 cat | git hash-object --stdin; else git hash-object "$1"; fi | cut -c1-10
}

if [ "${1:-}" = hook ]; then git config core.hooksPath .githooks; echo "git runs scripts/index.sh before each commit"; exit; fi
if [ "${1:-}" = seen ]; then
    shift
    for file in "$@"; do
        note=$(grep -lE "^## $file( |\$)" docs/code/*.md) || { echo "docs/code has no note about $file" >&2; exit 1; }
        now=$(hash "$file")
        awk -v file="$file" -v hash="$now" '$1 == "##" && $2 == file { $0 = "## " file " " hash } { print }' "$note" > "$note.new"
        mv "$note.new" "$note"
    done
    exit
fi

new=$(mktemp -d)
trap 'rm -rf "$new"' EXIT
blood map packages tools examples --sig --docs --limit 100000 --no-color > "$new/map" 2> "$new/errors" || { cat "$new/errors" >&2; exit 1; }
# The hash of each file as it is now, to compare with those in the notes.
cat docs/code/*.md | awk '$1 == "##" { print $2 }' | while read -r file; do
    if [ -e "$file" ]; then echo "$file $(hash "$file")"; else echo "$file gone"; fi
done > "$new/hashes"

mkdir "$new/index"
awk -v out="$new/index" '
    function name(path,  part) { split(path, part, "/"); return out "/" (part[3] == "" ? part[1] : part[1] "-" part[2]) ".md" }
    function begin(path) { if (!(path in begun)) { begun[path] = 1; order[++count] = path } }
    FILENAME ~ /hashes$/ { now[$1] = $2; next }
    FILENAME ~ /map$/ {
        if ($0 ~ /^[^ ].*:$/) { file = substr($0, 1, length($0) - 1); begin(file) }
        else if (file != "") signatures[file] = signatures[file] $0 "\n"
        next
    }
    $1 == "##" {
        file = $2; begin(file)
        if (now[file] == "gone") print "docs/code: " file " does not exist any more"
        else if (now[file] != $3) { print "docs/code: " file " changed since its note"; notes[file] = "(The file changed since this note.)\n" }
        next
    }
    /^# / { file = ""; next }
    file != "" && NF { notes[file] = notes[file] $0 "\n" }
    END {
        for (i = 1; i <= count; i++) {
            file = order[i]
            if (now[file] == "gone") continue
            print "## " file "\n" notes[file] signatures[file] > name(file)
        }
    }
' "$new/hashes" "$new/map" docs/code/*.md
rm -rf .index
mv "$new/index" .index
