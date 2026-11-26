#!/usr/bin/env bash
# Rebuilds content/sources/candidate-pool.csv from the two pinned source files (ADR 0005).
#   - downloads (or reuses) the pinned files and verifies their SHA-256; a mismatch fails the script
#   - maps each surface form in the frequency list to its lemma(s) with the ODbL lemma table
#   - sums form counts per lemma and writes the 10,000 most frequent lemmas as rank,lemma,count
# The source files and the pool are development inputs. They are never bundled in the app.
# Set CANDIDATE_SOURCE_DIR to reuse already-downloaded files (offline use and tests).
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SOURCE_DIR="${CANDIDATE_SOURCE_DIR:-$ROOT/build/sources}"
OUTPUT="${CANDIDATE_POOL_OUTPUT:-$ROOT/content/sources/candidate-pool.csv}"
POOL_SIZE=10000

FREQ_COMMIT="bd9e23103f0a7f89b4c604ecf8638e6f62ee0211"
FREQ_SHA256="dcff3ad4316192f4dc4ff7d26e637c6ff314ef1ca0f3f720c5649018a71056c0"
FREQ_URL="https://raw.githubusercontent.com/hermitdave/FrequencyWords/${FREQ_COMMIT}/content/2018/es/es_50k.txt"
LEMMA_COMMIT="9c91fe43399664d7db70309f3655b47ae4ea62be"
LEMMA_SHA256="6d3638c27bd9f6ee326e69c8ea7d04e9be589b1a8aaa376d307e5a9db6e94129"
LEMMA_URL="https://raw.githubusercontent.com/michmech/lemmatization-lists/${LEMMA_COMMIT}/lemmatization-es.txt"

mkdir -p "$SOURCE_DIR" "$(dirname "$OUTPUT")"

fetch_verified() {
    local url="$1" expected="$2" file="$3"
    if [[ ! -f "$file" ]]; then
        echo "downloading $(basename "$file")" >&2
        curl -fsSL "$url" -o "$file"
    fi
    local actual
    actual="$(shasum -a 256 "$file" | awk '{print $1}')"
    if [[ "$actual" != "$expected" ]]; then
        echo "FAIL: SHA-256 mismatch for $file" >&2
        echo "  expected $expected" >&2
        echo "  actual   $actual" >&2
        exit 1
    fi
}

fetch_verified "$FREQ_URL" "$FREQ_SHA256" "$SOURCE_DIR/es_50k.txt"
fetch_verified "$LEMMA_URL" "$LEMMA_SHA256" "$SOURCE_DIR/lemmatization-es.txt"

export LC_ALL=C
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

# Strip the byte order mark from the lemma table, then sum counts per lemma.
# A form with no table entry counts as its own lemma. A form that is both a lemma and an inflection
# (for example "vino") counts towards each candidate lemma; ambiguity is resolved by the drafter.
awk '
    BEGIN { FS = "\t" }
    FNR == NR {
        if ($1 == "" || $2 == "") next
        isLemma[$1] = 1
        key = $2 SUBSEP $1
        if (!(key in seen)) {
            seen[key] = 1
            lemmas[$2] = (lemmas[$2] == "" ? $1 : lemmas[$2] "|" $1)
        }
        next
    }
    {
        n = split($0, parts, " ")
        if (n < 2) next
        form = parts[1]; count = parts[2] + 0
        delete used
        if (form in lemmas) {
            m = split(lemmas[form], list, "|")
            for (i = 1; i <= m; i++) { total[list[i]] += count; used[list[i]] = 1 }
        }
        if (!(form in used) && ((form in isLemma) || !(form in lemmas))) { total[form] += count }
    }
    END { for (lemma in total) printf "%d\t%s\n", total[lemma], lemma }
' <(sed '1s/^\xEF\xBB\xBF//' "$SOURCE_DIR/lemmatization-es.txt") "$SOURCE_DIR/es_50k.txt" \
    | sort -t "$(printf '\t')" -k1,1nr -k2,2 \
    | awk -F'\t' -v limit="$POOL_SIZE" 'BEGIN { print "rank,lemma,count" } NR <= limit { printf "%d,%s,%d\n", NR, $2, $1 }' > "$TMP"

mv "$TMP" "$OUTPUT"
trap - EXIT
echo "wrote $(($(wc -l < "$OUTPUT") - 1)) lemmas to ${OUTPUT#"$ROOT"/}"
echo "sha256 $(shasum -a 256 "$OUTPUT" | awk '{print $1}')"
