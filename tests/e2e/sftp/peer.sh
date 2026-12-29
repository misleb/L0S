#!/bin/sh
# peer.sh PORT -- the host's end of the e2e case sftp: OpenSSH's scp and
# sftp to the board's sshd, through QEMU's forward from PORT on the
# loopback. It waits for sshd to answer, then copies files to and from
# each volume and compares them, lists, renames and removes, checks what
# must be refused, and ends the boot with reboot. It exits 0 if each did
# what it should, else says which did not and exits 1. How long the
# large file took each way is left in build/e2e/sftp.peerdir/times.
port=$1
d=build/e2e/sftp.peerdir
rm -rf "$d" && mkdir -p "$d/tree/sub"
install -m 600 tests/e2e/ssh/etc/ssh/id_ed25519 "$d/key"
common="-i $d/key -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=5 -o LogLevel=ERROR"
on() { ssh -p "$port" $common me@127.0.0.1 "$@"; }
copy() { scp -q -P "$port" $common "$@"; }
batch() { sftp -q -P "$port" $common -b - me@127.0.0.1; }
b=me@127.0.0.1
# What went wrong, and the boot ended at once, if the board can be told.
fail() { echo "$1"; [ -f "$2" ] && cat "$2"; on reboot > /dev/null 2>&1; exit 1; }
same() { cmp "$1" "$2" > "$d/cmp" 2>&1 || fail "$3:" "$d/cmp"; }

# The board is up once a command answers; try again, for 60 seconds.
i=0
until on echo hello > "$d/hello" 2> "$d/hello.err"; do
  i=$((i + 1))
  [ $i -ge 60 ] && fail "sshd never answered:" "$d/hello.err"
  sleep 1
done

# For L0FS, more than a channel's window, 2 MB; for FAT32, less, as the
# window is no matter of the volume's. Random, so one part cannot pass
# for another.
head -c 2200001 /dev/urandom > "$d/large"
head -c 300001 /dev/urandom > "$d/medium"
printf 'a small file\n' > "$d/small"
: > "$d/empty"
printf 'one\n' > "$d/tree/one"
printf 'two\n' > "$d/tree/sub/two"

for v in data SHOW; do
  [ $v = data ] && big="$d/large" || big="$d/medium"
  t0=$(date +%s%N)
  copy "$big" "$b:/Volumes/$v/large" 2> "$d/err" || fail "$v: scp up failed:" "$d/err"
  t1=$(date +%s%N)
  copy "$b:/Volumes/$v/large" "$d/large.$v" 2> "$d/err" || fail "$v: scp down failed:" "$d/err"
  t2=$(date +%s%N)
  echo "$v: up $(((t1 - t0) / 1000000)) ms, down $(((t2 - t1) / 1000000)) ms" >> "$d/times"
  same "$big" "$d/large.$v" "$v: the large file came back changed"

  # A shorter file over a longer, and an empty one over that: scp opens
  # neither to be emptied, and sets the size after.
  copy "$d/small" "$b:/Volumes/$v/large" 2> "$d/err" || fail "$v: scp over failed:" "$d/err"
  copy "$b:/Volumes/$v/large" "$d/over.$v" 2> "$d/err" || fail "$v: scp of it back failed:" "$d/err"
  same "$d/small" "$d/over.$v" "$v: a shorter file over a longer"
  copy "$d/empty" "$b:/Volumes/$v/large" 2> "$d/err" || fail "$v: scp of an empty file failed:" "$d/err"
  copy "$b:/Volumes/$v/large" "$d/none.$v" 2> "$d/err" || fail "$v: scp of it back failed:" "$d/err"
  same "$d/empty" "$d/none.$v" "$v: an empty file over another"

  # A folder, both ways.
  copy -r "$d/tree" "$b:/Volumes/$v/tree" 2> "$d/err" || fail "$v: scp -r up failed:" "$d/err"
  copy -r "$b:/Volumes/$v/tree" "$d/tree.$v" 2> "$d/err" || fail "$v: scp -r down failed:" "$d/err"
  diff -r "$d/tree" "$d/tree.$v" > "$d/diff" 2>&1 || fail "$v: the folder came back changed:" "$d/diff"

  # As a show will be sent: a new file written beside the old, then
  # renamed over it; the rest of what sftp does, last a listing.
  batch > "$d/batch.$v" 2>&1 <<END || fail "$v: sftp failed:" "$d/batch.$v"
cd /Volumes/$v
mkdir made
put $d/small made/a
put $d/medium made/a.new
rename made/a.new made/a
get made/a $d/renamed.$v
put $d/small made/b
rm made/b
rm made/a
rmdir made
rm large
ls -1
END
  same "$d/medium" "$d/renamed.$v" "$v: the file renamed over another"
  sed '/^sftp>/d' "$d/batch.$v" | tr -d ' ' | tr '\n' ' ' > "$d/names.$v"
  [ "$(cat "$d/names.$v")" = "tree " ] || fail "$v: what is left differs:" "$d/batch.$v"
done

# A program's mode is kept on L0FS, which marks programs.
install -m 755 "$d/small" "$d/prog"
copy -p "$d/prog" "$b:/Volumes/data/prog" 2> "$d/err" || fail "scp of a program failed:" "$d/err"
copy -p "$b:/Volumes/data/prog" "$d/prog.back" 2> "$d/err" || fail "scp of a program back failed:" "$d/err"
[ -x "$d/prog.back" ] || fail "a program came back as none"

# The initramfs is read, and changed by none.
echo 'ls -1 /' | batch 2>&1 | sed '/^sftp>/d' | tr -d ' ' | tr '\n' ' ' > "$d/root"
grep -q 'Volumes' "$d/root" && grep -q 'etc' "$d/root" || fail "/ lists as:" "$d/root"
copy "$b:/etc/inittab" "$d/inittab" 2> "$d/err" || fail "scp from the initramfs failed:" "$d/err"
same tests/e2e/sftp/etc/inittab "$d/inittab" "the inittab"
copy "$d/small" "$b:/etc/x" > "$d/err" 2>&1 && fail "the initramfs was written to"
copy "$b:/Volumes/data/none" "$d/none" > "$d/err" 2>&1 && fail "a file that is not there was copied"

# One board to another, which here is itself: L0S's own scp, run in a
# session, to its sshd, into a directory and back under another name.
copy "$d/medium" "$b:/Volumes/data/mine" 2> "$d/err" || fail "scp of what the board is to copy failed:" "$d/err"
on "run scp /Volumes/data/mine me@10.0.2.15:/Volumes/SHOW" > "$d/err" 2>&1 || fail "the board's scp up failed:" "$d/err"
on "run scp me@10.0.2.15:/Volumes/SHOW/mine /Volumes/data/back" > "$d/err" 2>&1 || fail "the board's scp down failed:" "$d/err"
copy "$b:/Volumes/data/back" "$d/mine.back" 2> "$d/err" || fail "scp of what the board copied failed:" "$d/err"
same "$d/medium" "$d/mine.back" "the file the board copied to itself and back"

# Sessions one after another, more than the 16 sshd serves at once and
# the 12 files it opens: none keeps its place once it has ended.
i=0
while [ $i -lt 17 ]; do
  copy "$b:/Volumes/data/tree/one" "$d/again" 2> "$d/err" || fail "copy $i of many failed:" "$d/err"
  i=$((i + 1))
done

# The boot ended from a session.
on reboot > /dev/null 2>&1
exit 0
