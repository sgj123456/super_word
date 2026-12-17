#!/usr/bin/env python3
"""Build the bundled compact English-Chinese dictionary for Super Word.

Usage:
    python3 scripts/build_dict.py <ecdict.csv> <public/assets/dict.json> [max_words]

The input is the open-source ECDICT CSV (https://github.com/skywind3000/ECDICT,
columns: word,phonetic,definition,translation,pos,collins,oxford,tag,bnc,frq,
exchange,detail,audio). We keep common single-word lowercase entries (exam tags,
Oxford/Collins flags, or high corpus frequency), trim the translation to short
one-line senses, and write a compact JSON object:

    {"word": {"p": "phonetic", "t": "Chinese translation"}}

Run with `python3 -I` when reading downloaded data.
"""

import csv
import json
import re
import sys

WORD_RE = re.compile(r"^[a-z][a-z'-]*$")
TAG_WEIGHT = {
    "zk": 5,
    "gk": 4,
    "cet4": 3,
    "cet6": 3,
    "ky": 2,
    "toefl": 2,
    "ielts": 2,
    "gre": 1,
}


def clean_translation(text: str, max_len: int = 300) -> str:
    lines = [ln.strip() for ln in text.replace("\\n", "\n").splitlines()]
    lines = [ln for ln in lines if ln]
    if not lines:
        return ""
    non_net = [ln for ln in lines if not ln.startswith("[网络]")]
    picked = non_net if non_net else lines
    # Keep at most the first three senses to stay compact.
    joined = "; ".join(picked[:3])
    joined = re.sub(r"\s+", " ", joined).strip(" ;")
    if len(joined) > max_len:
        joined = joined[:max_len].rstrip(" ;,") + "…"
    return joined


def main() -> int:
    if len(sys.argv) < 3:
        print(__doc__)
        return 2
    src, dst = sys.argv[1], sys.argv[2]
    limit = int(sys.argv[3]) if len(sys.argv) > 3 else 15000

    candidates = []
    with open(src, newline="", encoding="utf-8") as f:
        reader = csv.DictReader(f)
        for row in reader:
            word = (row.get("word") or "").strip()
            if not word or len(word) > 28 or not WORD_RE.match(word):
                continue
            if word.startswith("-") or word.startswith("'"):
                continue
            translation = clean_translation(row.get("translation") or "")
            if not translation:
                continue

            tags = (row.get("tag") or "").split()
            tag_score = sum(TAG_WEIGHT.get(t, 0) for t in tags)
            oxford = row.get("oxford") == "1"
            collins = int(row.get("collins") or 0)
            frq = int(row.get("frq") or 0)
            bnc = int(row.get("bnc") or 0)
            rank = min([x for x in (frq, bnc) if x > 0], default=999999)

            # Require at least one signal that the word is worth learning.
            if not (oxford or collins > 0 or tag_score > 0 or rank <= 25000):
                continue

            if oxford:
                priority = 3
            elif collins > 0:
                priority = 2
            elif tag_score > 0:
                priority = 1
            else:
                priority = 0

            phonetic = (row.get("phonetic") or "").strip().replace("ә", "ə")
            candidates.append(
                (
                    -priority,
                    0 if oxford else 1,
                    -collins,
                    -tag_score,
                    rank,
                    len(word),
                    word,
                    {"p": phonetic, "t": translation},
                )
            )

    # Deduplicate by word, keeping the best ranked row.
    candidates.sort(key=lambda item: (item[0], item[1], item[2], item[3], item[4], item[5]))
    entries = {}
    for item in candidates:
        word = item[6]
        if word in entries:
            continue
        entries[word] = item[7]
        if len(entries) >= limit:
            break

    ordered = {k: entries[k] for k in sorted(entries)}
    with open(dst, "w", encoding="utf-8") as f:
        json.dump(ordered, f, ensure_ascii=False, separators=(",", ":"))
    print(f"wrote {len(ordered)} entries to {dst}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
