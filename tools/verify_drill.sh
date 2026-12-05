#!/bin/bash
# パーミッション・セキュリティ記述問題の正解と別解を実機で検証する
T=$(mktemp -d); cd "$T" || exit 1
pass=0; fail=0
chk(){ if [ "$2" == "$3" ]; then echo "OK  $1"; pass=$((pass+1)); else echo "NG  $1 : got[$2] want[$3]"; fail=$((fail+1)); fi; }
mode(){ stat -c %a "$1"; }
sym(){ stat -c %A "$1"; }

# 8進数と記号表示の対応
touch a; chmod 644 a; chk "644=rw-r--r--" "$(sym a)" "-rw-r--r--"
chmod 750 a; chk "750=rwxr-x---" "$(sym a)" "-rwxr-x---"
chmod 4755 a; chk "4755=rwsr-xr-x" "$(sym a)" "-rwsr-xr-x"
chmod 2755 a; chk "2755=rwxr-sr-x" "$(sym a)" "-rwxr-sr-x"
mkdir d; chmod 1777 d; chk "1777=drwxrwxrwt" "$(sym d)" "drwxrwxrwt"
# umask
(umask 027; mkdir u1; touch u2; chk "umask027 dir" "$(mode u1)" "750"; chk "umask027 file" "$(mode u2)" "640")
(umask 077; touch u3; chk "umask077 file" "$(mode u3)" "600")
(umask 022; chk "umask 表示" "$(umask)" "0022")
(umask 0077; chk "umask 0077 設定" "$(umask)" "0077")
# シンボリックモード
touch script.sh; chmod 644 script.sh; chmod u+x script.sh; chk "u+x" "$(mode script.sh)" "744"
for m in o-rwx o= o-wrx; do touch r; chmod 777 r; chmod $m r; chk "$m" "$(mode r)" "770"; done
for m in 600 0600; do touch s; chmod 777 s; chmod $m s; chk "chmod $m" "$(mode s)" "600"; done
for m in u=rwx,g=rx,o=rx u=rwx,go=rx u=rwx,o=rx,g=rx a=rx,u+w a=rx,u=rwx; do touch v; chmod 000 v; chmod $m v; chk "$m == 755" "$(mode v)" "755"; done
mkdir sh; chmod 755 sh; chmod g+s sh; chk "g+s dir" "$(sym sh)" "drwxr-sr-x"
for m in +t o+t a+t; do mkdir -p pb; chmod 777 pb; chmod $m pb; chk "$m" "$(sym pb)" "drwxrwxrwt"; done
chk "ls -ld" "$(ls -ld /etc | cut -c1)" "d"
chk "ls -dl" "$(ls -dl /etc | wc -l)" "1"
# 所有者・グループ
id taro &>/dev/null || useradd taro; id hanako &>/dev/null || useradd hanako
getent group dev >/dev/null || groupadd dev; getent group sales >/dev/null || groupadd sales
mkdir -p home/taro/x; touch home/taro/x/f
chown -R taro home/taro; chk "chown -R" "$(stat -c %U home/taro/x/f)" "taro"
chown root -R home/taro; chown --recursive taro home/taro; chk "chown --recursive" "$(stat -c %U home/taro/x/f)" "taro"
touch project.txt; chgrp dev project.txt; chk "chgrp" "$(stat -c %G project.txt)" "dev"
chgrp root project.txt; chown :dev project.txt; chk "chown :dev" "$(stat -c %G project.txt)" "dev"
touch data.csv; chown hanako:sales data.csv; chk "chown u:g" "$(stat -c %U:%G data.csv)" "hanako:sales"
chown root:root data.csv; chown hanako.sales data.csv 2>/dev/null; chk "chown u.g" "$(stat -c %U:%G data.csv)" "hanako:sales"
# find -perm の別解（SUID/SGID）
touch su sg; chmod 4755 su; chmod 2755 sg
for p in -4000 -u+s -u=s /4000 /u+s /u=s; do chk "find -perm $p" "$(find . -maxdepth 1 -perm $p -type f -name 's?' | tr '\n' ' ')" "./su "; done
for p in -2000 -g+s -g=s /2000 /g+s /g=s; do chk "find -perm $p" "$(find . -maxdepth 1 -perm $p -type f -name 's?' | tr '\n' ' ')" "./sg "; done
chk "find -type f -perm" "$(find . -maxdepth 1 -type f -perm -4000 -name 's?')" "./su"
# アカウント
chage -M 90 taro; chk "chage -M" "$(chage -l taro | grep -i 'Maximum' | grep -o '[0-9]*$')" "90"
chage --maxdays 30 taro; chk "chage --maxdays" "$(chage -l taro | grep -i 'Maximum' | grep -o '[0-9]*$')" "30"
passwd -x 90 taro >/dev/null 2>&1; chk "passwd -x" "$(chage -l taro | grep -i 'Maximum' | grep -o '[0-9]*$')" "90"
echo 'taro:Pw-12345' | chpasswd
usermod -L taro; chk "usermod -L" "$(getent shadow taro | cut -d: -f2 | cut -c1)" "!"
usermod -U taro; chk "usermod -U" "$(getent shadow taro | cut -d: -f2 | cut -c1 | grep -c '!')" "0"
usermod --lock taro; chk "usermod --lock" "$(getent shadow taro | cut -d: -f2 | cut -c1)" "!"
usermod --unlock taro; chk "usermod --unlock" "$(getent shadow taro | cut -d: -f2 | cut -c1 | grep -c '!')" "0"
# ulimit
chk "ulimit -n" "$(ulimit -n | grep -cE '^[0-9]+|unlimited$')" "1"
chk "ulimit -a に open files" "$(ulimit -a | grep -c 'open files')" "1"
# lsof / fuser / gpg のオプション確認
chk "lsof -i :port 構文" "$(lsof -i :65000 >/dev/null 2>&1; echo $?)" "1"
chk "lsof -iTCP:port 構文" "$(lsof -iTCP:65000 >/dev/null 2>&1; echo $?)" "1"
chk "fuser -m" "$(fuser --help 2>&1 | grep -c -e '-m,--mount')" "1"
chk "gpg -k" "$(gpg --dump-options | grep -c -x -e '--list-keys' -e '--list-public-keys')" "2"
TMOUT=600; chk "TMOUT 変数" "$(bash -ic 'echo ok' 2>/dev/null; echo ${TMOUT})" "ok
600"
userdel taro; userdel hanako; groupdel dev; groupdel sales
echo "--- pass=$pass fail=$fail"
rm -rf "$T"
