#!/bin/bash
# Linux Essentials 練習問題の正解と別解を、実際にコマンドを実行して確かめる
# 使い方: bash tools/verify.sh   （一部の確認に root 権限が必要）
T=$(mktemp -d); cd "$T" || exit 1
pass=0; fail=0
chk(){ if [ "$2" == "$3" ]; then echo "OK  $1"; pass=$((pass+1)); else echo "NG  $1 : got[$2] want[$3]"; fail=$((fail+1)); fi; }

# 012.1 変数・クォート・エスケープ
NAME=taro; chk "echo \$NAME" "$(echo $NAME)|$(echo ${NAME})|$(echo "$NAME")" "taro|taro|taro"
USER=taro; chk "echo '\$USER'" "$(echo '$USER')" '$USER'
HOME_BAK=$HOME; HOME=/home/taro; chk "echo \\\$HOME" "$(echo \$HOME)" '$HOME'; HOME=$HOME_BAK
chk "NAME = taro はエラー" "$(bash -c 'NAME = taro' 2>&1 | grep -c 'command not found')" "1"
chk "type cd" "$(type cd)" "cd is a shell builtin"
chk "export で子に渡る" "$(export V=1; bash -c 'echo $V')|$(W=1; bash -c 'echo ${W:-none}')" "1|none"
# 012.3 パス
mkdir -p home/taro/work; cd home/taro/work; cd ../..; chk "cd ../.." "$(basename $PWD)" "home"; cd "$T"
touch .hidden; chk "ls -a で隠しファイル" "$(ls | grep -c hidden)|$(ls -a | grep -c hidden)" "0|1"
mkdir -p r/s; touch r/s/x; chk "ls -R" "$(ls -R r | grep -c '^x$')" "1"
mkdir -p fh/a; touch fh/a/n.txt fh/b.txt fh/c.log
chk "find -name *.txt" "$(find fh -name "*.txt" | sort | tr '\n' ' ')" "fh/a/n.txt fh/b.txt "
chk "find -type f -name" "$(find fh -type f -name "*.txt" | wc -l)" "2"
# 012.4 ファイル管理
touch memo.txt; mv memo.txt note.txt; chk "mv rename" "$(ls note.txt memo.txt 2>/dev/null)" "note.txt"
mkdir old; touch old/f; chk "rmdir 空でないと失敗" "$(rmdir old 2>/dev/null && echo ok || echo ng)" "ng"
rm -r old; chk "rm -r" "$([ -e old ] && echo exists || echo gone)" "gone"
touch new.txt; chk "touch 新規は空" "$(stat -c %s new.txt)" "0"
touch Report.txt report.txt; chk "大小文字は別" "$(ls Report.txt report.txt | wc -l)" "2"
touch file1.txt file2.txt file10.txt; chk "file?.txt" "$(ls file?.txt | tr '\n' ' ')" "file1.txt file2.txt "
mkdir docs; echo d > docs/a; for o in -r -R -a --recursive; do rm -rf backup; cp $o docs backup; chk "cp $o" "$(cat backup/a)" "d"; done
# 013.1 アーカイブ
for o in czf zcf -czf -zcf czvf -czvf cvzf -cvzf; do rm -f backup.tar.gz; tar $o backup.tar.gz docs >/dev/null; chk "tar $o" "$(tar tzf backup.tar.gz | grep -c 'docs/a')" "1"; done
tar cf backup.tar docs; chk "tar tf 一覧" "$(tar tf backup.tar | grep -c docs/a)|$([ -e docs ] && echo kept)" "1|kept"
tar cJf data.tar.xz docs; mkdir xj; tar xJf data.tar.xz -C xj; chk "tar xJf" "$(cat xj/docs/a)" "d"
chk "tar xzf は xz に失敗" "$(tar xzf data.tar.xz -C xj 2>/dev/null && echo ok || echo ng)" "ng"
echo hello > report.txt; gzip report.txt; chk "gzip 元ファイルは消える" "$(ls report.txt* | tr '\n' ' ')" "report.txt.gz "
if command -v zip >/dev/null; then zip -qr docs.zip docs; chk "zip -r" "$(unzip -l docs.zip | grep -c 'docs/a')" "1"; else echo "SKIP zip（未インストール）"; fi
seq 1 20000 > big; gzip -k big; xz -k big; bzip2 -k big; chk "xz が最小" "$(ls -S big.gz big.bz2 big.xz | tail -1)" "big.xz"
# 013.2 リダイレクト・文字列
e(){ echo out; echo err >&2; }
e 2> error.log >/dev/null; chk "2> で標準エラーのみ" "$(cat error.log)" "err"
echo 1 > log.txt; echo 2 >> log.txt; chk ">> 追記" "$(wc -l < log.txt)" "2"
printf 'a cat\nb dog\nc cow\n' > pets.txt
chk "grep -E 'cat|dog'" "$(grep -E 'cat|dog' pets.txt | wc -l)|$(grep -E '(cat|dog)' pets.txt | wc -l)" "2|2"
chk "grep -i" "$(echo ERROR | grep -ci error)" "1"
chk "a.c" "$(printf 'abc\nac\nabbc\nbac\n' | grep -x 'a.c')" "abc"
chk "a.c 部分一致も abc のみ" "$(printf 'abc\nac\nabbc\nbac\n' | grep 'a.c')" "abc"
seq 1 10 > access.log; for o in "-n 5" "-5" "-n5"; do chk "head $o" "$(head $o access.log | wc -l)" "5"; done
printf 'b\na\nb\n' > names.txt; chk "sort|uniq -c" "$(sort names.txt | uniq -c | awk '{print $1$2}' | tr '\n' ' ')" "1a 2b "
printf 'x,y,z\n1,2,3\n' > data.csv
for o in "-d, -f2" "-d , -f 2" "-f2 -d," "-d, -f 2" "-d , -f2"; do chk "cut $o" "$(cut $o data.csv | tr '\n' ' ')" "y 2 "; done
# 013.3 スクリプト
cat > greet.sh <<'EOF'
#!/bin/bash
echo "$1|$#"
[ -f /etc/hosts ] && echo file
A=yes; [ "$A" = "yes" ] && echo eq
for i in a b c; do echo $i; done | tr '\n' ' '; echo
TODAY=$(date +%F); [ "$TODAY" = "$(date +%F)" ] && echo subst
exit 0
EOF
for m in u+x +x a+x 755 744 700; do chmod 644 greet.sh; chmod $m greet.sh; chk "chmod $m で実行可" "$([ -x greet.sh ] && echo x)" "x"; done
chk "スクリプト各種" "$(./greet.sh Alice Bob | tr '\n' '/')" "Alice|2/file/eq/a b c /subst/"
./greet.sh >/dev/null; chk "exit 0 → \$?=0" "$?" "0"
chk "PATH にカレントなし" "$(cd "$T"; greet.sh 2>&1 | grep -c 'command not found')" "1"
touch g1.txt g2.txt; chk "for f in *.txt" "$(for f in g*.txt; do echo $f; done | tr '\n' ' ')" "g1.txt g2.txt "
# 014 デバイス・プロセス・ネットワーク
chk "/dev/null" "$(echo x > /dev/null; wc -c < /dev/null)" "0"
chk "/dev/zero" "$(head -c 3 /dev/zero | od -An -tx1 | tr -d ' ')" "000000"
chk "/dev/urandom 読める" "$(head -c 16 /dev/urandom | wc -c)" "16"
chk "free -h" "$(free -h | grep -c Mem)" "1"
chk "free --human" "$(free --human | grep -c Mem)" "1"
chk "/proc/cpuinfo" "$([ -r /proc/cpuinfo ] && echo r)" "r"
if command -v ip >/dev/null; then chk "ip addr/a" "$(ip addr show >/dev/null 2>&1 && ip a >/dev/null 2>&1 && ip a s >/dev/null 2>&1 && echo ok || echo ng)" "ok"; else echo "SKIP ip（未インストール）"; fi
# 015 権限
touch notes.txt; for m in 644 0644; do chmod 000 notes.txt; chmod $m notes.txt; chk "chmod $m" "$(stat -c %A notes.txt)" "-rw-r--r--"; done
touch report.txt; chmod 644 report.txt; chmod g+w report.txt; chk "g+w" "$(stat -c %A report.txt)" "-rw-rw-r--"
touch p; chmod 754 p; chk "754" "$(stat -c %A p)" "-rwxr-xr--"
chk "ls -l で d" "$(ls -ld docs | cut -c1)" "d"
chk "/tmp sticky" "$(stat -c %A /tmp | cut -c10)" "t"
ln -s /etc/hosts mylink; chk "ln -s" "$(readlink mylink)" "/etc/hosts"
ln --symbolic /etc/hosts mylink2; chk "ln --symbolic" "$(readlink mylink2)" "/etc/hosts"
mkdir nx; chmod 600 nx; chk "dirのxなしはcd不可(非root)" "$( [ "$(id -u)" = 0 ] && echo skip || (cd nx 2>/dev/null && echo in || echo denied))" "$( [ "$(id -u)" = 0 ] && echo skip || echo denied)"
chk "root UID" "$(id -u root)" "0"
chk "id 出力" "$(id | grep -c 'uid=')" "1"
if [ "$(id -u)" = 0 ]; then
  getent group dev >/dev/null && groupdel dev; groupadd dev; chk "groupadd" "$(getent group dev | cut -d: -f1)" "dev"; groupdel dev
  id taro &>/dev/null || useradd taro; touch data.csv; chown taro data.csv; chk "chown taro" "$(stat -c %U data.csv)" "taro"; userdel taro
  chk "/etc/shadow は root のみ" "$(stat -c %a /etc/shadow | cut -c3)" "0"
fi
chk "/etc/passwd は誰でも読める" "$(stat -c %A /etc/passwd | cut -c8)" "r"
echo "--- pass=$pass fail=$fail"
rm -rf "$T"
