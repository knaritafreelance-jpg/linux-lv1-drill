#!/bin/bash
# 問題の正解を実機で検証する
T=$(mktemp -d); cd "$T" || exit 1
pass=0; fail=0
chk(){ if [ "$2" == "$3" ]; then echo "OK  $1"; pass=$((pass+1)); else echo "NG  $1 : got[$2] want[$3]"; fail=$((fail+1)); fi; }

touch f; chmod 754 f; chk "chmod 754" "$(stat -c %A f)" "-rwxr-xr--"
(umask 022; touch u1; mkdir d1; chk "umask022 file" "$(stat -c %a u1)" "644"; chk "umask022 dir" "$(stat -c %a d1)" "755")
mkdir st; chmod 1777 st; chk "sticky表示" "$(stat -c %A st)" "drwxrwxrwt"
chk "SUID passwd" "$(stat -c %A /usr/bin/passwd | cut -c4)" "s"
chk "find -perm -4000に含まれる" "$(find /usr/bin -maxdepth 1 -perm -4000 -name passwd)" "/usr/bin/passwd"
HOME=/home/taro; chk "シングルクォート" "$(echo '$HOME')" '$HOME'
chk "sort -n" "$(printf '10\n9\n100\n' | sort -n | tr '\n' ' ')" "9 10 100 "
printf 'root:x:0:0::/root:/bin/bash\ntaro:x:1000:1000::/home/taro:/bin/sh\n' > pw
chk "cut -d: -f1" "$(cut -d: -f1 pw | tr '\n' ' ')" "root taro "
chk "passwd 7th=shell" "$(cut -d: -f7 pw | head -1)" "/bin/bash"
echo abc > t.txt; chk "tr < file" "$(tr 'a-z' 'A-Z' < t.txt)" "ABC"
chk "tr file引数はエラー" "$(tr 'a-z' 'A-Z' t.txt 2>&1 >/dev/null | grep -c extra)" "1"
chk "uniq隣接のみ" "$(printf 'a\nb\na\n' | uniq | wc -l)" "3"
chk "sort|uniq" "$(printf 'a\nb\na\n' | sort | uniq | wc -l)" "2"
chk "wc -l" "$(printf '1\n2\n3\n' > w; wc -l w)" "3 w"
chk "wc -l < file" "$(wc -l < w)" "3"
e(){ echo out; echo err >&2; }
e > a.log 2>&1; chk "> f 2>&1 両方" "$(wc -l < a.log)" "2"
r=$(e 2>&1 > b.log); chk "2>&1 > f はerrが端末" "$r|$(cat b.log)" "err|out"
chk "2>/dev/null" "$(e 2>/dev/null)" "out"
echo 1 > ap; echo 2 >> ap; chk ">> 追記" "$(wc -l < ap)" "2"
chk "tee" "$(echo hi | tee tt)|$(cat tt)" "hi|hi"
chk "xargs" "$(printf 'a\nb\n' | xargs echo)" "a b"
chk "パイプは標準出力のみ" "$(e 2>/dev/null | wc -l)|$( (e | wc -l) 2>/dev/null)" "1|1"
printf '#c\nx error\ny\n' > g; chk "grep -v" "$(grep -v error g | tr '\n' ' ')" "#c y "
chk "grep ^#" "$(grep '^#' g)" "#c"
chk "sed g" "$(echo 'old old' | sed 's/old/new/g')" "new new"
chk "sed no g" "$(echo 'old old' | sed 's/old/new/')" "new old"
chk "for seq" "$(for i in $(seq 1 3); do echo $i; done | tr '\n' ' ')" "1 2 3 "
cat > s.sh <<'EOF'
#!/bin/bash
echo "$#"; shift; echo "$1"; echo "$(basename $0)"
f(){ echo $#; }; set -- "a b" c; f "$@"; f "$*"
case x in x) echo case;; esac
EOF
chmod +x s.sh; chk "スクリプト変数" "$(./s.sh a b c | tr '\n' ' ')" "3 b s.sh 2 1 case "
chk "bash -n 構文のみ" "$(echo 'echo run' > n.sh; bash -n n.sh)" ""
chk "&& 成功時のみ" "$(false && echo x; true && echo y)" "y"
mkdir dd1; chk "test -d" "$([ -d dd1 ] && echo d)$([ -f dd1 ] && echo f)" "d"
chk "mkdir -p" "$(mkdir -p a/b/c && [ -d a/b/c ] && echo ok)" "ok"
echo data > orig; ln orig hl; chk "hardlink 同一inode" "$(stat -c %i orig)" "$(stat -c %i hl)"
rm orig; chk "元削除後も読める" "$(cat hl)" "data"
chk "dirにハードリンク不可" "$(ln dd1 dl 2>/dev/null && echo made || echo ng)" "ng"
ln -s /etc/hosts mylink; chk "ln -s" "$(readlink mylink)" "/etc/hosts"
touch -d '3 days ago' new; touch -d '10 days ago' old; chk "find -mtime -7" "$(find . -maxdepth 1 -name 'new' -mtime -7; find . -maxdepth 1 -name 'old' -mtime -7)" "./new"
echo hello > src; dd if=src of=dst bs=4M status=none; chk "dd if→of" "$(cat dst)" "hello"
mkdir cpd; touch cpd/x; cp -r cpd cpd2; chk "cp -r" "$(ls cpd2)" "x"
tar czf ar.tar.gz src; mkdir ex; tar xzf ar.tar.gz -C ex; chk "tar xzf" "$(cat ex/src)" "hello"
chk "file コマンド" "$(file -b src | grep -c text)" "1"
chk "iconv SHIFT_JIS有効" "$(echo あ | iconv -f UTF-8 -t SHIFT_JIS | iconv -f SHIFT_JIS -t UTF-8)" "あ"
chk "LANG=C" "$(LANG=C LC_ALL=C ls /nonexist 2>&1 | grep -c 'No such file')" "1"
chk "LC_ALL優先" "$(LANG=C LC_ALL=C.UTF-8 locale | grep LC_CTYPE)" 'LC_CTYPE="C.UTF-8"'
python3 - <<'EOF' && pass=$((pass+1)) || fail=$((fail+1))
import ipaddress as I
assert I.ip_network('10.0.0.0/26').num_addresses-2==62
assert str(I.ip_network('0.0.0.0/255.255.255.240').prefixlen)=='28'
p=lambda a: any(I.ip_address(a) in I.ip_network(n) for n in ['10.0.0.0/8','172.16.0.0/12','192.168.0.0/16'])
assert [p(a) for a in ['10.1.2.3','172.32.0.1','192.168.10.1','8.8.8.8']]==[True,False,True,False]
assert I.ip_address('::1').is_loopback and I.ip_address('::').is_unspecified and I.ip_address('fe80::1').is_link_local
print("OK  ネットワーク計算(/26,/28,private,IPv6)")
EOF
chk "services 53/123/22" "$(grep -E '^(domain|ntp|ssh)\s' /etc/services | awk '{print $1":"$2}' | sort -u | tr '\n' ' ')" "domain:53/tcp domain:53/udp ntp:123/udp ssh:22/tcp "
chk "env は関数を含まない" "$(f2(){ :; }; export V=1; env | grep -c '^f2'; set | grep -c '^f2 ')" "$(printf '0\n1')"
echo "--- pass=$pass fail=$fail"
rm -rf "$T"
