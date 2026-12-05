"""gen_le.py / gen_le_011_014.py / gen_le_015.py から questions.json を生成する。

使い方（リポジトリのルートで）:
    python3 tools/build.py
"""
import json
import pathlib
import runpy

here = pathlib.Path(__file__).resolve().parent
root = here.parent
questions = []
for name in ("gen_le.py", "gen_le_011_014.py", "gen_le_015.py"):
    g = runpy.run_path(str(here / name), run_name="__build__")
    questions += g["Q"]

count = {}
for q in questions:
    count[q["s"]] = count.get(q["s"], 0) + 1
    q["id"] = f'{q["s"]}-{count[q["s"]]:02d}'

texts = [q["q"] for q in questions]
assert len(texts) == len(set(texts)), "問題文が重複しています"
for q in questions:
    assert ("o" in q and q["a"] and all(0 <= i < len(q["o"]) for i in q["a"])) or q.get("in"), q["id"]

(root / "questions.json").write_text(json.dumps(questions, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
print(f"questions.json: {len(questions)}問")
