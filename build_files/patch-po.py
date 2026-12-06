#!/usr/bin/python3
"""번역 문자열 몇 개를 바꿈: patch-po.py <입력.po> <출력.po> <바꿀표.tsv>
바꿀표 한 줄: 문맥(없으면 -)<TAB>원문<TAB>새 번역. msgunfmt가 만든 한 줄짜리 항목만 다룸."""
import sys

src, dst, table = sys.argv[1:4]
want = {}
for line in open(table, encoding="utf-8"):
    if line.strip() and not line.startswith("#"):
        ctx, mid, new = line.rstrip("\n").split("\t")
        want[(None if ctx == "-" else ctx, mid)] = new
out, ctx, mid, hits, done = [], None, None, 0, set()
for line in open(src, encoding="utf-8"):
    if line.startswith("msgctxt "):
        ctx = line[8:].strip()[1:-1]
    elif line.startswith("msgid "):
        mid = line[6:].strip()[1:-1]
    elif line.startswith("msgstr ") and (ctx, mid) in want:
        line = 'msgstr "' + want[(ctx, mid)] + '"\n'
        hits += 1
        done.add((ctx, mid))
    if line.strip() == "":
        ctx = mid = None
    out.append(line)
open(dst, "w", encoding="utf-8").writelines(out)
print(f"{src}: {hits}/{len(want)} 바꿈")
for key in want:
    if key not in done:
        print(f"  번역 파일에 없음(그대로 둠): {key}")
