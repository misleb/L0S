#!/bin/sh
# peer.sh PORT -- the host's end of the e2e case sshd: OpenSSH's ssh to
# the board's sshd, through QEMU's forward from PORT on the loopback. It
# waits for sshd to answer, then checks a command's output, an exit
# status, a shell on a pty, and a refused key, and ends the boot with
# reboot. It exits 0 if each did what it should, else says which did
# not and exits 1.
port=$1
d=build/e2e/sshd.peerdir
rm -rf "$d" && mkdir -p "$d"
install -m 600 tests/e2e/ssh/etc/ssh/id_ed25519 "$d/key"
install -m 600 tests/e2e/ssh/host_key "$d/other"
opts="-p $port -o StrictHostKeyChecking=no -o UserKnownHostsFile=/dev/null -o IdentitiesOnly=yes -o BatchMode=yes -o ConnectTimeout=5 -o LogLevel=ERROR"
on() { ssh -i "$d/key" $opts me@127.0.0.1 "$@"; }
fail() { echo "$1"; [ -f "$2" ] && cat "$2"; exit 1; }

# The board is up once a command answers; QEMU takes a connection before
# sshd listens and drops it, so try again, for 60 seconds.
i=0
until on echo hello over sshd > "$d/hello" 2> "$d/hello.err"; do
  i=$((i + 1))
  [ $i -ge 60 ] && fail "sshd never answered:" "$d/hello.err"
  sleep 1
done
[ "$(cat "$d/hello")" = "hello over sshd" ] || fail "the command's output differs:" "$d/hello"

# A command's exit status comes back.
on exit 3 > /dev/null 2>&1
st=$?
[ $st -eq 3 ] || fail "exit 3 came back as $st"

# A shell on a pty: what is typed is echoed, run, and the shell exits.
printf 'echo in the shell\nexit\n' | on -tt > "$d/shell" 2> "$d/shell.err"
grep -q 'in the shell' "$d/shell" || fail "the shell did not run the line:" "$d/shell"

# A key authorized_keys does not hold is refused.
if ssh -i "$d/other" $opts me@127.0.0.1 echo let in > "$d/other.out" 2>&1; then
  fail "another key was let in"
fi
grep -q 'Permission denied' "$d/other.out" || fail "another key was not refused as it should be:" "$d/other.out"

# The boot ended from a session.
on reboot > /dev/null 2>&1
exit 0
