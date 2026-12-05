"""記述問題（オプション入力）の正解候補を、実際にコマンドの空欄に当てはめて実行して確かめる。

使い方（リポジトリのルートで）:  python3 tools/verify_options.py
一部（useradd など）は root 権限が必要。ssh・man など作業環境にないコマンドは SKIP と表示する。
"""
import json, os, re, shutil, subprocess, tempfile, pathlib

root = pathlib.Path(__file__).resolve().parent.parent
Q = json.loads((root / "questions.json").read_text(encoding="utf-8"))
T = tempfile.mkdtemp()
os.chdir(T)

def sh(c, inp=None, t=5):
    try:
        r = subprocess.run(["bash", "-c", c], input=inp, capture_output=True, text=True, timeout=t)
        return r.returncode, r.stdout + r.stderr
    except subprocess.TimeoutExpired:
        return "timeout", ""

def setup():
    shutil.rmtree(T, ignore_errors=True); os.makedirs(T); os.chdir(T)
    sh("""mkdir -p etcd/sub vlog logd/s docs home/taro/sub www/a share
    touch etcd/f etcd/sub/g home/taro/sub/f www/a/f share/f; head -c 2048 /dev/urandom > vlog/big
    echo d > docs/a; tar czf backup.tar.gz docs; tar cf backup.tar docs; command -v zip >/dev/null && zip -qr docs.zip docs
    echo x > report.txt; gzip -k report.txt
    printf 'ok\\nerror 1\\nerror 2\\n' > app.log; echo error > logd/s/x
    printf 'b\\na\\nc\\n' > names.txt; printf '10\\n9\\n100\\n' > nums.txt; echo 'one two three' > essay.txt
    echo 'echo hi' > script.sh; echo hi > old.txt; echo s > src.txt; echo d > dst.txt; touch .hid
    printf 'x,y\\n1,2\\n' > data.csv; printf 'cat\\ndog\\ncow\\n' > pets.txt; seq 1 9 > access.log""")

def localize(c):
    for a, b in [("/etc/hosts mylink", "/etc/hosts ml"), (" /etc/apt", " etcd"), (" /etc", " etcd"), (" /var/log", " vlog"), ("/home/taro", "home/taro"),
                 (" /var/www", " www"), (" /srv/share", " share"), (" ~", " ."), ("find /home", "find home"),
                 ("project/src/main", "pp/src/main")]:
        c = c.replace(a, b)
    return c

# コマンドごとの期待結果（実行結果 out・終了コード rc を受け取って真偽を返す）
CHECK = [
    (r"^ls -R|^ls --recursive", lambda o, r: "etcd/sub:" in o),
    (r"^ls -F|^ls --classify", lambda o, r: "sub/" in o),
    (r"^ls -?-?[a-z=]*l[a-z=]* etcd$|^ls --format", lambda o, r: "sub" in o and o.lstrip().startswith(("total", "合計"))),
    (r"^echo ", lambda o, r: o == "a\tb\n"),
    (r"^ls (-t|--sort)", lambda o, r: r == 0),
    (r"^ls --help", lambda o, r: "Usage" in o or "使用法" in o),
    (r"^ls .* vlog$", lambda o, r: re.search(r"2\.0K|2K", o)),
    (r"^ls .* etcd$", lambda o, r: "sub/" in o),
    (r"^ls -R|^ls --recursive", lambda o, r: "etcd/sub:" in o),
    (r"^ls -l?d|^ls -dl|^ls -l -d|^ls -d -l", lambda o, r: o.count("\n") == 1),
    (r"^ls -?-?a|^ls -A|^ls --all|^ls --almost", lambda o, r: ".hid" in o),
    (r"^mkdir ", lambda o, r: r == 0 and os.path.isdir("pp/src/main")),
    (r"^tar .*backup.tar.gz$", None), (r"^tar .*backup.tar$", lambda o, r: "docs/a" in o),
    (r"^unzip ", lambda o, r: "docs/a" in o),
    (r"^grep .* app.log$", None), (r"^grep .* vlog$|^grep .* logd$", None),
    (r"^grep .*pets.txt", lambda o, r: o.count("\n") == 2),
    (r"^sort -r|^sort --reverse", lambda o, r: o.split() == ["c", "b", "a"]),
    (r"^sort ", lambda o, r: o.split() == ["9", "10", "100"]),
    (r"^wc ", lambda o, r: o.split()[0] == "3"),
    (r"^head ", lambda o, r: o.count("\n") == 5),
    (r"^cut ", lambda o, r: o.split() == ["y", "2"]),
    (r"^df ", lambda o, r: re.search(r"\d[KMGT]", o)),
    (r"^free ", lambda o, r: re.search(r"[KMG]i", o)),
    (r"^ps ", lambda o, r: r == 0 and o.count("\n") > 1 and ("USER" in o.split("\n")[0] or "UID" in o.split("\n")[0])),
    (r"^bash .*-x|^bash -o xtrace", lambda o, r: "+ echo hi" in o),
    (r"^bash ", lambda o, r: r == 0 and o == ""),
    (r"^type ", lambda o, r: o.strip() == "builtin"),
    (r"^find ", lambda o, r: True),
    (r"^ln ", lambda o, r: r == 0 and os.path.islink("ml")),
    (r"^chmod ", lambda o, r: r == 0 and oct(os.stat("www/a/f").st_mode)[-3:] == "755"),
    (r"^chgrp ", lambda o, r: r == 0),
    (r"^chown ", lambda o, r: r == 0),
    (r"^id ", lambda o, r: r == 0),
    (r"^cp ", lambda o, r: r == 0),
]

# 所有者・グループの変更を試すためのユーザーとグループ（root のときだけ）
if os.geteuid() == 0:
    subprocess.run("id taro >/dev/null 2>&1 || useradd taro; getent group dev >/dev/null || groupadd dev", shell=True)
ok = ng = skip = 0
for q in Q:
    if "in" not in q: continue
    m = re.search(r"`([^`]*＿＿[^`]*)`", q["q"])
    if not m: print("NOTEMPLATE", q["id"]); ng += 1; continue
    for a in q["in"]:
        setup()
        c = localize(m.group(1).replace("＿＿", a))
        cmd = c.split()[0]
        if not shutil.which(cmd) and cmd not in ("echo", "type", "kill"):
            skip += 1; continue
        if cmd in ("useradd", "usermod", "userdel", "passwd", "groupadd", "sudo", "su", "journalctl", "systemctl"):
            skip += 1; continue  # アカウント・サービスを変更するものは別スクリプト（verify.sh）で確認
        good = False
        if cmd == "tail":
            rc, o = sh(c, t=1); good = rc == "timeout"
        elif cmd == "kill":
            rc, o = sh(f"sleep 30 & P=$!; {c.replace('1234', '$P')}; wait $P; echo rc=$?"); good = "rc=137" in o
        elif cmd == "rm":
            rc, o = sh(c, inp="y\n"); good = not os.path.exists("old.txt") and "remove" in o
        elif cmd == "cp" and "src.txt" in c:
            rc, o = sh(c, inp="n\n"); good = open("dst.txt").read() == "d\n" and "overwrite" in o
        elif cmd == "gzip" and c.endswith(".gz"):
            os.remove("report.txt"); rc, o = sh(c); good = os.path.exists("report.txt")
        elif cmd == "gzip":
            os.remove("report.txt.gz"); rc, o = sh(c); good = os.path.exists("report.txt") and os.path.exists("report.txt.gz")
        elif cmd == "tar" and c.endswith("backup.tar.gz"):
            shutil.rmtree("docs"); rc, o = sh(c); good = os.path.exists("docs/a")
        elif cmd == "grep" and c.endswith("app.log"):
            rc, o = sh(c)
            good = (o.startswith("2:error 1") if "n" in a and "count" not in a else o.strip() == "2") if "-i" not in a and "ignore" not in a else True
        elif cmd == "grep" and (c.endswith("vlog") or c.endswith("logd")):
            rc, o = sh(c.replace("vlog", "logd")); good = "logd/s/x:error" in o
        else:
            rc, o = sh(c)
            for pat, f in CHECK:
                if re.search(pat, c):
                    good = bool(f(o, rc)) if f else rc == 0; break
            else:
                good = rc == 0
        if good: ok += 1
        else: ng += 1; print(f"NG [{q['id']}] {c} :: rc={rc} {o[:100]!r}")
print(f"--- ok={ok} ng={ng} skip={skip}")
shutil.rmtree(T, ignore_errors=True)
if os.geteuid() == 0:
    subprocess.run("userdel taro 2>/dev/null; groupdel dev 2>/dev/null", shell=True)
