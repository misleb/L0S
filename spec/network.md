# The network

Two processes make the network, a driver and a stack above it, as the
disk is `virtio-blk` and `fs`:

```
net, tftp,  ──inet──▶ inet ──nic──▶ virtio-net ──DMA──▶ virtio-net card ──▶ QEMU's user network
http        ◀─pong, udp,─      ◀─frs──                                      10.0.2.2: gateway, TFTP,
              tcp notices                                                     the host's loopback
```

Those messages say where in shared memory a TCP connection's data is, and
do not hold it. A frame lies in pages the driver shares with `inet`, both
ways, and a connection's data in pages `inet` shares with its owner, both
ways. `inet` copies between the two, so a program never has another's
frames. Only where there are no such pages does a message hold the data:
with a driver that shares none or has every slot in use, a connection with
no ring, or a client that asks for no pages to send from.

`virtio-net` ([user/sbin/virtio-net](../user/sbin/virtio-net/virtio-net.l0))
drives QEMU's virtio-net. It takes the card's address from its
configuration (`VIRTIO_NET_F_MAC`), keeps 16 receive buffers of 2048
bytes on the card's receive queue, in DMA pages, and takes its interrupt
as a message. Each frame the card has written is told to the process it
shares its frames with, if one has asked, and to every process
listening, and its buffer given back once no one reads it. One to send,
in one of 16 slots it shares or copied from a message into a buffer of
its own, is offered on the transmit queue and waited for, as `virtio-blk`
waits. It serves **the nic protocol**
([user/lib/proto/nic.l0](../user/lib/proto/nic.l0)) as `nic`:

| Request | Does |
|---|---|
| `info` | `nic MAC`: the card's Ethernet address, as `52:54:00:12:34:56` |
| `link` | `link up` or `link down`: whether the card has a link; QEMU's always does |
| `stats` | `rx N tx N dropped N`: frames taken and sent, and those lost; `gem` counts those its hardware lost too, looking every half second, and says in the log at debug why |
| `listen` | `ok`; then every frame taken comes to the reply port as a notice, `frm` and the frame, 14 to 1514 bytes, and each change of the link as `lnk up` or `lnk down` |
| `send FRAME` | the frame, without its check sequence, put on the wire, padded to 60 bytes; answered only if the request names a reply port, with `ok` once the driver has taken it to send |
| `share` | `shared RX RXPAGES TX TXPAGES`: as `listen`, but frames lie in the driver's pages, which the sender now has at RX, to read, and at TX, to write, in slots of 2048 bytes. Its notices are `frs`, then each frame's place in RX and its length, and `txd`, then places in TX, each number a u32 |
| `done PLACES` | the sharer has done with the frames at those places in RX, each a u32, whose buffers are the card's again. Not answered |
| `out FRAMES` | the frames the sharer has put in TX, each its place, the start of a slot, and its length, two u32s, sent in order. Not answered: `txd` names each place once its frame has gone, or never will, and until then the slot is the driver's |

One process shares at a time. Another's `share` takes its place, and its
port then listens, to frames in messages; its own `listen` ends it too. A
`done` or `out` from anyone else is passed over, and so is a place that is
not the sharer's. If the sharer's port is full, a notice of frames is lost
and their buffers taken back, and `txd` is kept until it goes. What was
shared stays mapped in a process that no longer shares, which can then
still read the driver's pages. `inet`'s line in the log says whether its
card's frames are shared; with a driver that does not know `share`, it
listens.

On the Raspberry Pi 5 the same protocol is served by `gem`
([user/sbin/gem](../user/sbin/gem/gem.l0)), so `inet` and everything above
it are the same there; see [The network on the Raspberry Pi
5](#the-network-on-the-raspberry-pi-5).

`inet` ([user/sbin/inet](../user/sbin/inet/inet.l0)) is IPv4: Ethernet,
ARP, IPv4, ICMP, UDP and TCP, with each packet built and read in
[packet.l0](../user/sbin/inet/packet.l0) and [segment.l0](../user/sbin/inet/segment.l0)
(TCP's), as pieces of bytes, each header and then the data, which are
joined only as they are written into a slot the driver shares, or into a
message. It shares `nic`'s frames, copies each out of its buffer once,
before it checks it, so that what it checked is what it uses, and says
`done` as the message is dealt with. It is
started as `inet dhcp`, which takes its address, netmask, router and
name server from a DHCP server (below), or as `inet [ADDR/PREFIX
[GATEWAY [DNS]]]`, which sets them, by default 10.0.2.15/24 behind
10.0.2.2, with 10.0.2.3 as the name server, QEMU's user network's own.
It answers ARP for its address and
keeps up to 64 neighbours' addresses that ARP tells it; holds up to 16
datagrams for 3 seconds while ARP finds their next hop, the gateway for
any address off the link, asking again after a second; answers ICMP echo
requests; and gives each UDP datagram to the client bound to its port,
answering one to a port no one is bound to with ICMP's port
unreachable. A datagram to its own address goes no further than `inet`.
It does not fragment, nor take fragments, so a datagram's data is at
most 1472 bytes, and every datagram it sends says not to fragment it:
a router's ICMP too big (fragmentation needed, RFC 1191) about a TCP
segment it has in flight cuts that connection's segments to the next
hop's MTU less 40, of an MTU of at least 576, and sends what is in
flight again at once in segments of that size. A path smaller than
1500 bytes, as PPPoE's 1492, so takes a connection's large writes;
without it they would be dropped on the way. Everything it sends while dealing with one message,
frames and notices alike, waits in its state until that message is
done, which is how its tests see it. It serves **the inet protocol**
([user/lib/proto/inet.l0](../user/lib/proto/inet.l0)) as `inet`:

| Request | Does |
|---|---|
| `info` | `inet ADDR MASK GATEWAY MAC`: the interface |
| `dns` | `dns ADDR`: the name server the interface has, `0.0.0.0` for none, which a client's `inet_resolve` asks |
| `ntp` | `ntp ADDR`: the NTP server DHCP named, `0.0.0.0` for none or for an interface set by hand (`inet_ntp`) |
| `stats` | `rx N tx N dropped N arp N`: frames taken and sent, those passed over or lost, and the neighbours known |
| `arp` | a line `ADDR MAC` for each neighbour, by address |
| `bind PORT` | `bound PORT`: UDP datagrams to PORT come to the reply port from now on, as notices `udp SRC SPORT DPORT`, a newline, and the data; `bind 0` for a port `inet` picks, from 49152. Refused if another client holds PORT |
| `unbind PORT` | `ok`: no more of them; refused if PORT is another's |
| `send SPORT DST DPORT` | then a newline and the data: a datagram from SPORT to DPORT at DST; answered only if refused, or with `ok` if the request names a reply port |
| `ping DST SEQ` | an ICMP echo request to DST, whose id is the reply port's: answered only if refused; its reply comes to the reply port as `pong SRC SEQ TTL BYTES` |
| `connect ADDR PORT NPORT` | a TCP connection opened to PORT at ADDR, its notices to the client's port NPORT: `connecting ID LPORT`, the connection's number and local port. It is open once a notice says so |
| `listen PORT NPORT` | `listening PORT`: TCP connections to PORT are made, and told to NPORT; `listen 0` for a port `inet` picks, from 49152. Refused if PORT is listened to |
| `unlisten PORT` | `ok`: no more are made; those made go on. Only by the process that listens |
| `write ID` | then a newline and the data: given to connection ID, which sends it as the peer's window lets it. A request that names a reply port is answered `ok HELD`, the bytes the connection now holds not yet acknowledged, or, if they would pass 32768, `error: full HELD`: the data is not taken, the connection is kept, and its notice port is told `tcp ID room N` once what it holds falls to half. One that names none is answered nothing, and more than 32768 resets the connection |
| `sending ID` | `sending VA`: two pages connection ID's owner shares with `inet` and may write, at VA; the same if asked again. Refused for a connection with no ring |
| `put ID AT N` | the N bytes at AT in those pages given to connection ID, and answered, as a `write`'s are. `inet` has copied them once it answers, so the pages are the owner's again |
| `finish ID` | `ok`: connection ID is closed once its data is sent (a FIN) |
| `reset ID` | `ok`: connection ID is given up, with a reset |
| `took ID N` | connection ID's owner has read its ring's data up to N bytes from the connection's first, as far as `tcp ID data N` told it, so the ring may take that much more. Nothing answers it; refused if N is past what it was told or behind what it took |
| `tcp` | a line `ID STATE LPORT ADDR:RPORT` for each connection, then `listen PORT` for each listener; `none` for neither |

A client lets go of what it bound with `unbind`, and `inet` lets go of a
client whose port has gone when it next has something for it.

**TCP** (RFC 9293). A connection is made by `connect` or by a SYN to a
port that is listened to, goes through the three-way handshake, and is
a state machine, in [tcp.l0](../user/sbin/inet/tcp.l0), of the states of
the RFC's diagram. The machine is pure: an event, a segment, the application's `write` or
`finish`, or a timer's deadline, takes a connection and the time and
gives it back with the acts it calls for, which
[tcpstack.l0](../user/sbin/inet/tcpstack.l0) turns into frames, in `inet`'s
queue, and notices, and keeps the connections, 32 at most, and the
listeners. It keeps sequence and acknowledgement numbers modulo 2^32,
holds the data it has sent, as bytes, until it is acknowledged, and sends it again
when no acknowledgement comes: after 1 second, then 2, 4, 8, 16 and 16
more, and then gives up with a reset and `closed timeout`.

Each connection's data comes to its owner through a **ring**: 16 pages
(64 KB) of shared memory `inet` allocates as it makes the connection and
shares with the owner, whose address there the `up` or `accepted` notice
says. `inet` copies what comes in order into the ring, from its start
again once it reaches its end, and tells the owner `tcp ID data N`, the
bytes it holds from the connection's first; the owner reads them out,
`tcp_rx_take`, and says `took ID N`. Only one data notice is
unanswered at a time: what comes meanwhile is told once the owner has
said it took the last, so its port never fills with them. The window
offered is the ring's room, what it holds that the owner has not taken,
at most 32 KB, 23 segments, as a port holds 32 messages, and
`virtio-net`'s receive queue 16 frames, and what comes past them is lost;
a `took` that finds it under two segments offers the window that opened at once. An owner slow to read thus slows its peer,
down to a window of none, which the peer probes, and nothing is lost.
Before a FIN's notice, the ring's data not told yet is told, so the
owner reads it all first. `inet` gives up its ring as it forgets the
connection; the owner gives up its own as the connection is closed,
`tcp_rx_free` (`httpc`'s `http_give_up` and its closed notice do), and
the pages are freed once neither has them.

What the owner sends goes the other way through two more pages, which
`inet` allocates with the ring and shares once the owner asks
(`sending`): it fills them from their start, says `put`, and waits for
the answer before it fills them again. They are no ring: `inet` holds
what it was given itself, at most 32768 bytes, until it is acknowledged.

Every second full segment is acknowledged, not each. One that comes alone,
in order, with room in the window for two more, waits up to 20 ms for the
next, or for data that carries the acknowledgement; a shorter one, one out
of order, and one after which the window is low are acknowledged at once.
A peer whose SYN takes selective acknowledgements (RFC 2018) is told in
them which blocks past a gap `inet` holds, four at most, so that it sends
again only what is missing, and at once, not when its timer runs out. An
acknowledgement that carries data has no such blocks.

A connection `inet` cannot make a ring for, as when shared memory runs
out, or under `l0 test`, says 0 for its address and sends its data in
its notices instead, at most 4064 bytes each, offering a window of 8192
bytes less the notices it holds for an owner whose port is full: those
are kept in order and given again every 2 ms until it takes them. The
peer's window is kept, and a closed one probed with a byte. A segment that comes before
the bytes ahead of it is held, cut to the window, up to 16 of them, and
given to the client with them once they come, so that a segment lost
costs only itself. Segments carry at most 1460 bytes,
or what the peer's SYN says, so that no frame is over 1514. FIN
closes in either order, or both together, and TIME-WAIT, 4 seconds, lets
the client know the connection ended at once. A RST ends a connection
only if it is where the next byte is expected, as RFC 5961 has it, and a
segment to no connection or listener is answered with one. The TCP
checksum covers IPv4's pseudo-header. A connection to `inet`'s own address
is made inside it, with no frame. Its first sequence number is RFC
6528's: a clock that ticks every 4 microseconds, moved on by a hash of
the connection's ends keyed with a secret `inet` asks `random` for when
its first connection is made, so that one who does not know the secret
cannot guess where another's connection starts.

A client asks through its own reply port, and has the connection's notices
come to another, named in `connect` and `listen`, so that an answer is never
taken for a notice; it owns its connections by its pid. The notices, to that
port, are `tcp ID up VA` (opened, its ring at VA, 0 for none), `tcp ID
accepted SRC SPORT LPORT VA` (to the listener, which is then the owner),
`tcp ID data N` (the ring holds data up to N bytes from the first), or,
with no ring, `tcp ID data` and a newline and the data,
`tcp ID fin` (the peer will send no more), `tcp ID room N` (a write
refused as full may be made again, N bytes of it), and the last of each connection,
`tcp ID closed WHY`: `closed`, `reset`, `refused`, `timeout`, `aborted` or
`overflow`. A client whose port has gone loses its connections, with a
reset; one whose port is full has its notices held, as above.

A client opens its ring and its sending pages with `tcp_rings_open`, or
with `tcp_rx_open` its ring alone. It writes a body of any length with
`tcp_write_bytes`, which puts a range of bytes in the sending pages, up to
8192 at a time, a `put` each, or without them sends `write` requests of at
most 2048 bytes, each its head made once and joined to its piece as bytes;
each is answered to its reply port;
refused as full, it waits on the notice port for `room` and sends the
piece again, keeping every other notice that comes meanwhile and giving
them back, in order, so none is lost. `tcp_event_in` reads a notice in
place from the bytes received, a data notice as `TcpDataAt ID START`,
where in those bytes its data begins; `tcp_write` and `tcp_event_of`, on
lists, are the older programs'.

`inet` waits for a message, and looks at its connections' timers when
the kernel's alarm (call 297) rings, which it sets for the soonest
deadline of any timer that runs whenever that changes; an idle
connection, whose timer is off, wakes it for nothing. While it waits
for a DHCP server's answer, the alarm rings at the wait's end.

**DHCP.** `inet dhcp` (the demo's line) starts with no address, and gets
one as a DHCP client (RFC 2131) before it registers as `inet`, so that
clients' `name_wait` waits for it. The messages are built and read in
[dhcp.l0](../user/sbin/inet/dhcp.l0), and the exchange is
[lease.l0](../user/sbin/inet/lease.l0), run over the stack itself: `inet`
binds UDP port 68 to its own port, so the stack takes what servers send
as it takes any datagram, to 255.255.255.255, which is ours at any
address, or to the address offered, once there is one; and it sends a
DISCOVER, and then a REQUEST of the offer it takes, from 0.0.0.0 port 68
to 255.255.255.255 port 67, as datagrams of its own, which wait in the
same queue as every frame it sends. The OFFER of an address and a
server, for this card and this exchange's xid, is taken; the ACK of that
address gives the stack its address, the netmask it names, or the
address's class's, the first router it names, or none, the first
name server, or none, and the first NTP server (option 42), or none,
which `inet`'s line names after the name server if there is one; a
NAK begins again. Its DISCOVER and REQUEST list the mask, the router,
the name servers and the NTP servers as the options it wants (option
55). It sends again every 2
seconds, 5 times in all once the card has a link, and if no server has
answered says so and exits 1. A DISCOVER sent with no link is lost, so
`inet` asks the driver for the link (`link`) once it listens, counts
tries only while the link is up, and when the driver's notice says the
link has come up, sends at once and counts from one again; a link that
has not come in 30 seconds it reports, and exits 1. A Pi 5's link comes
up a few seconds after `gem` starts, which before this lost the boot's
DHCP about one time in seven. Giving the demo another
network, `make demo NET=user,net=192.168.7.0/24,dhcpstart=192.168.7.50`,
shows the address it takes is the server's.

The lease is kept. Port 68 stays bound, and `inet` asks `rtc clock` to
tell it the time every minute, when it looks at the lease: once half
its time is gone it sends a REQUEST from its address to the server that
gave it (RENEWING), and once seven eighths are, broadcast to any server
(REBINDING), each asked again every minute until it is answered; an
ACK begins the lease again, and a NAK, or the lease running out, takes
the address away, and the exchange begins again from a DISCOVER. A
lease of 0xFFFFFFFF seconds is for ever.

**Names** (RFC 1035). A client resolves a name itself, with
`inet_resolve` in [inet.l0](../user/lib/proto/inet.l0): it asks `inet`
for its name server (`dns`), binds a UDP port, sends the query for the
name's IPv4 address, built in [dns.l0](../user/lib/format/dns.l0), to port
53 there, and reads the first A record of the answer, past any CNAME;
an address dotted is taken as it is, with nothing asked. It waits 2
seconds for the answer, asks 3 times in all, and drops anything else
that comes to its port meanwhile. The query's id is 16 bits asked of
`random`, or the clock's when there is none. `net`, `tftp` and `http`
take names this way.

**The time** (SNTP, RFC 4330). `ntp` ([user/sbin/ntp](../user/sbin/ntp/ntp.l0))
sets the clock from the network, on the Pi 5, whose inittab starts it
after `inet` (QEMU's board has the host's time already). It waits up to
5 minutes for `inet` to register, which it does once DHCP has given it
an address, and for `rtc clock`. The server it asks is its argument's,
`ntp SERVER[:PORT]`, a name or dotted, at port 123 unless one is given;
else the one DHCP named (`inet`'s `ntp`); else `pool.ntp.org`. A round
resolves the server, binds a UDP port `inet` picks, and sends the
48-byte request built in [ntp.l0](../user/lib/format/ntp.l0), a token of
64 bits asked of `random` (or the clock's) in its transmit timestamp. It
waits 2 seconds for the answer on the kernel's alarm, sends again, 3
times in all, and takes only a datagram from the server's address and
port to its own whose mode is a server's and whose origin is the token.
A kiss-o'-death (stratum 0), a server not synchronized (leap indicator
3, or stratum past 15) or a transmit time of 0 ends the round refused.
The time it takes, the transmit timestamp to the nearest second, is
given `rtc clock` with `set S`, and said as `ntp: the time from SERVER
(ADDR), Oct 30  00:00 UTC`: NTP's time is UTC, as the clock counts,
and the top bar shows it in the zone `rtc clock` serves
([desktop.md](desktop.md#the-desktop)). The next round is an hour later, or a minute
after one that failed, which it warns of.

`run net` uses it from a shell, as `ifconfig` and `ping` would, and
`run tftp HOST FILE [PATH]` fetches a file over TFTP, from QEMU's TFTP
server, which serves a directory at the gateway when the demo is made
with `make demo NET=user,tftp=DIR`. It reads each 512-byte block in
place from `inet`'s notice and writes the file as the blocks come, 64
KB at a time, so a file of any size takes no more memory than that,
and waits for each block on the kernel's alarm, asking again after a
second, five times; a failure removes what it wrote. It fetches
Whistle's model, 17 MB, on QEMU in 31 s, and on a Pi 5 from the
dnsmasq that serves its network boot:

```
l0s> run net
inet 10.0.2.15 netmask 255.255.255.0 gateway 10.0.2.2
ether 52:54:00:12:34:56
l0s> run net ping 10.0.2.2
64 bytes from 10.0.2.2: seq 1 ttl 255 time 5.4 ms
64 bytes from 10.0.2.2: seq 2 ttl 255 time 4.9 ms
64 bytes from 10.0.2.2: seq 3 ttl 255 time 5.0 ms
3 sent, 3 received
l0s> run net arp
10.0.2.2 52:55:0a:00:02:02
l0s> run net dns
dns 10.0.2.3
l0s> run net resolve example.com
104.20.23.154
```

QEMU's user network answers pings to its gateway itself, its TFTP
server is there too, and its name server, 10.0.2.3, asks the host's;
what goes beyond the gateway is QEMU's to carry. `run net resolve NAME
[SERVER [PORT]]` resolves a name, as the interface's name server
answers, or another's; `run net ping HOST` and `run net send HOST PORT
TEXT...` take names too, and `run net recv PORT` waits for a datagram
and shows it.

`run http [-i] [-j] [-e] [-d BODY] [-H NAME:VALUE]... [http[s]://]HOST[:PORT][/PATH]`
asks a server over HTTP/1.1, with the client library (below), and over
TLS 1.3 for `https://` (port 443 unless given), the server's
certificate checked to `/etc/ssl/roots.pem` (below): a `GET`,
or with `-d` a `POST` of BODY, as `application/json` unless a `-H`
names the `Content-Type`. It writes the body as each piece comes, with
`-i` the head first (the status and reason, then each header); with
`-j` it reads the body as JSON and writes it back compact on one line,
or says where it is not JSON and fails; with `-e` it reads it as an
event stream and writes a line `EVENT DATA` for each event as it comes,
its data's newlines as spaces. The shell does not quote, so BODY and a
header are each one word. QEMU's user network reaches the host's
loopback as 10.0.2.2, so a server on the host, say `python3 -m
http.server 8000 --bind 127.0.0.1`, is fetched with `run http
10.0.2.2:8000/`. HOST is a name, resolved first, or an address. It
does not follow a redirect; a status that is not 2xx is said, after
the body, and fails the command. `run net tcp` shows
the connections, and `run net echo PORT` listens to TCP PORT, sends back
what the first connection sends, and says how much, for a connection
from the host to a port forwarded to the board
(`make demo NET=user,hostfwd=tcp:127.0.0.1:7000-:7000`, then `nc 127.0.0.1
7000`).

## HTTP, JSON and server-sent events

What a program says to a web service is plain code over `inet`'s TCP,
in libraries any program links, each tested on the host.

**JSON** (RFC 8259), in [json.l0](../user/lib/format/json.l0), pure:
a value is a `Json`, `JNull`, `JBool`, `JInt` (a number that fits an
`int`), `JNum` (any other number, its text as read, which `json_float`
reads as a `float`), `JStr` (a string's bytes, UTF-8, its escapes
replaced), `JArr`, or `JObj`, whose `JField`s keep the order they came
in, so an object is written back as it was read. `json_read b i j`
reads a value in place from a range of bytes and gives the index after
it, `json_whole` one with nothing but white space around it; either says
where it stopped and why, as `at N: WHY`. It refuses what the RFC does
not allow: a trailing comma, a leading zero, a single quote, a string
not closed, a control character in a string, bytes that are not UTF-8,
a lone surrogate (a pair of `\u` escapes is one character, made UTF-8),
and arrays and objects nested past 64. `json_bytes` writes a value
compact, its pieces joined once, escaping in strings only the quote,
the backslash and control characters. `json_get` (an object's first
field of a name), `json_at`, `json_items`, `json_fields`, `json_text`,
`json_int`, `json_bool` read what a program wants of a value, and
`json_obj`, `json_field` and `json_str` make one to write.

**Server-sent events**, `text/event-stream` as the WHATWG's HTML
standard reads it ("Interpreting an event stream"), in
[sse.l0](../user/lib/format/sse.l0), pure: `sse_more s b i j` takes the
next piece of a body, read in place, and gives the reader after it and
the events the piece ended, each an `SseEvent` of its name (`message`
if the stream gave none) and its data, the `data:` lines joined by
newlines. A line ends at CR, LF or CRLF, a CRLF cut between two pieces
included, and the part of a line a piece leaves is held until it ends,
so the events are the same wherever the pieces are cut. A line that
starts with `:` is a comment; `id`, `retry` and any other field are
passed over; a blank line ends an event, which is given if it has data,
and one the stream ends inside is never given.

**HTTP/1.1's messages** (RFC 9112), in
[http.l0](../user/lib/format/http.l0), pure: `http_request method host
path headers body` is a request's bytes, `METHOD PATH HTTP/1.1`, `Host`,
the headers as given, and `Content-Length` for a body (or any `POST`,
`PUT` or `PATCH`), its head made bytes once and joined to the body. An
`HttpRead` reads the response as the connection gives it:
`http_more r b i j` takes the next piece and gives the reader after it
and the parts the piece gave, `HttpHead STATUS REASON HEADERS`,
`HttpBody BYTES` as the body comes, and `HttpEnd KEEP`, whether the
connection may carry the next request (not if the response said
`Connection: close`, or was HTTP/1.0 without `keep-alive`, or its body
ran to the close); `HttpBad WHY` for what is not a response, after
which it reads nothing more. The head is read whole, up to 16384 bytes,
its lines ended by CRLF or LF; a 1xx answer is passed over; the body is
chunked (sizes in hex, extensions passed over, trailers read and
dropped), or of a `Content-Length`, or what comes until the connection
closes, which `http_closed` ends, refusing any other body cut short;
`204`, `304` and the answer to `HEAD` have none. After an end the
reader reads the next response from what follows, so two may come back
to back. `http_header` finds a header ignoring case.

**The client**, in [httpc.l0](../user/lib/proto/httpc.l0), is those
messages over `inet`'s TCP. An `HttpConn` is the stack, the client's
port its connection's notices come to, the connection, its host and the
reader of its responses. `http_connect n np host port` resolves the host
and opens a connection, waiting up to 30 seconds for `up` (with
`alarm_at` on the notice port); `http_send c req` writes a request's
bytes with `tcp_write_bytes`, and `http_ask c method path headers body`
makes the request for the connection's host first. A program that waits
on several ports gives each message that comes to the notice port to
`http_feed c b`, which reads the data a notice tells of from the
connection's ring (`HttpConn`'s `rx`, opened as `up` comes) and says
`took`, or, with no ring, in place from the notice, `TcpDataAt`, into
the parts of a response; one that waits on nothing else calls
`http_next c deadline`, which receives there until parts come or the
deadline passes. The server's `fin` ends a body that runs to the close;
the connection's end in the middle of a response is `HttpFailed WHY`. A
connection whose response ended with `keep` takes the next request, and
`http_reuse c` opens one the server closed again, giving up the old
one's ring; `http_close` finishes it, and `http_give_up` resets it and
gives up its ring, as a program that keeps going must, not to run out
of regions.

`http_url_of s` reads a URL, `http://` (which may be left out) or
`https://`, into an `HttpUrl`: whether over TLS, the server, the port (80
or 443 unless given), the path (`/` if none, a fragment dropped) and the
host as a request names it. `http_url_connect n np ap u roots` opens
either; `https_connect n np ap host port roots` opens a connection over
TLS. Before it connects it asks the clock for the time and `random` for
64 bytes on `ap`, a port of the caller's that nothing else comes to
then; once the connection is up it sends the ClientHello and receives
on `np` until the handshake is done (within the same 30 seconds) or
fails, which is its `Err`. The connection's `sec` then holds the
session: `http_send` seals the request into records, and `http_feed`
opens what comes before the reader sees it, writing back what the
session must (a KeyUpdate's answer); the server's `close_notify` ends a
body that runs to the close, and a record that does not open fails the
connection. `http_reuse` opens a new connection with a new handshake;
`http_close` sends `close_notify` first. `http_roots` reads the board's
roots from `/etc/ssl/roots.pem`.

## TLS

```
httpc ──records──▶ tls.l0 ──transcript, keys──▶ hkdf.l0, x25519.l0, chacha20.l0, aesgcm.l0
                      └──the server's chain──▶ trust.l0 ──▶ x509.l0, der.l0, rsa.l0, ecdsa.l0
```

A TLS 1.3 client (RFC 8446), in libraries any program links, each pure
and tested on the host, every primitive by its RFC's or NIST's vectors:

| Library | What |
|---|---|
| [sha512.l0](../user/lib/crypto/sha512.l0), [hkdf.l0](../user/lib/crypto/hkdf.l0) | SHA-384 and SHA-512 (with [sha256.l0](../user/lib/format/sha256.l0)'s SHA-256); a hash chosen at run time, a transcript hashed as it grows (`hash_peek`), HMAC, HKDF, and TLS's `hkdf_expand_label` and `hkdf_derive_secret` |
| [x25519.l0](../user/lib/crypto/x25519.l0) | X25519 (RFC 7748), 16 limbs of 16 bits |
| [chacha20.l0](../user/lib/crypto/chacha20.l0) | ChaCha20-Poly1305 (RFC 8439) |
| [aesgcm.l0](../user/lib/crypto/aesgcm.l0) | AES-128, 192 and 256, and GCM with 12-byte nonces, GHASH by Shoup's 4-bit table |
| [bignum.l0](../user/lib/crypto/bignum.l0), [rsa.l0](../user/lib/crypto/rsa.l0), [ecdsa.l0](../user/lib/crypto/ecdsa.l0) | numbers of 30-bit limbs, Montgomery's multiplication; RSA PKCS#1 v1.5 and PSS, and ECDSA on P-256 and P-384, verified only |
| [der.l0](../user/lib/format/der.l0), [x509.l0](../user/lib/crypto/x509.l0) | DER read in place; an X.509 certificate read whole, its names matched to a host as RFC 6125 says; PEM's certificates |
| [trust.l0](../user/lib/crypto/trust.l0) | the roots (`TrustRoots`), a server's chain checked to them (`trust_chain`), and a signature by TLS 1.3's scheme (`trust_signed`) |
| [tls.l0](../user/lib/proto/tls.l0) | the client: the ClientHello, the handshake read and checked, the keys, records sealed and opened |

**The handshake.** `tls_start host secret random roots now` makes the
ClientHello: TLS 1.3 only; X25519 only, its key share made from
`secret`; `TLS_CHACHA20_POLY1305_SHA256` then `TLS_AES_128_GCM_SHA256`;
the signature schemes ECDSA P-256 and P-384 with SHA-256 and SHA-384,
RSA-PSS with SHA-256, 384 and 512, and RSA PKCS#1 v1.5 for certificates;
the server's name (SNI) unless the host is an address; ALPN's
`http/1.1`. `tls_more t b i j` reads what the server sends, as it comes
in any pieces, records then handshake messages, into a `TlsOut`: the
session after it, the records to send back, and the data that came.
The ServerHello's key share gives the handshake's secrets; the
Certificate's chain is checked with `trust_chain`; the
CertificateVerify must verify by the server's key over the transcript;
the Finished must match; then the client's Finished is sent and both
directions are keyed for data. `tls_send` seals data into records of at
most 16384 bytes, and `tls_close` makes the `close_notify`. Once up, a
NewSessionTicket is passed over and a KeyUpdate followed, and answered
when asked. A failure is the session's stage `failed`, with why, and
nothing more is read. The whole of RFC 8448's simple 1-RTT handshake,
fed in, gives its client records byte for byte (`tls_test.l0`).

**The chain.** `trust_chain roots chain host now` reads each
certificate of the server's chain; its own, the first, must be valid at
`now`, name `host` (a dNSName of its SAN, `*` only as a whole leftmost
label; an address only an iPAddress; its CN only when it has no SAN),
allow serving TLS (extKeyUsage) and signing (keyUsage, if it says).
Then each certificate must be one the store holds, or signed by a root
whose subject is its issuer, or signed by another of the chain, in any
order, that is a CA in date, may sign certificates, and allows as many
CAs below it as there are; at most 8 deep. A certificate with a
critical extension not read is refused. A signature is by RSA PKCS#1
v1.5 or PSS, or ECDSA P-256 or P-384, over SHA-256, 384 or 512; any
other (SHA-1, Ed25519) is not trusted.

**The roots.** `/etc/ssl/roots.pem` is Mozilla's CA bundle, 118 roots
([certs/roots.pem](../certs/roots.pem), its source in
[certs/README.md](../certs/README.md)), staged by `stage_etc` into the
demo's and the Pi 5's initramfs; `install` carries it onto a system
volume with the rest of `/etc`. An e2e case has its own etc, and so
its own roots. On the host, parsing the whole bundle takes about 4 ms.

**Its cost**, on the host: a handshake to a server with an ECDSA chain
takes two X25519s (about 3 ms each) and three or four signature checks
(P-256 about 3 ms, P-384 about 7 ms, RSA-2048 about 1.5 ms, RSA-4096
about 5 ms); records seal and open at about 80 MB/s with ChaCha20 and
40 MB/s with AES-GCM.

## SSH

```
ssh, scp ──sshc.l0──▶ inet's TCP           (the connection, the login, known_hosts, the terminal)
             └──▶ sshconn.l0 ──▶ ssh.l0     (the user's authentication and a session channel; the transport)
                    └──▶ sshkey.l0 ──▶ ed25519.l0, ecdsa.l0, rsa.l0; x25519.l0, chacha20.l0, aesgcm.l0
```

An SSH 2 client, in libraries `ssh` and `scp` link (the Makefile's
`SSH`), each pure but the last and tested on the host:

| Library | What |
|---|---|
| [sshwire.l0](../user/lib/format/sshwire.l0) | SSH's data types (RFC 4251 5), read in place from bytes (`ssh_string_at`, `ssh_u32_at`, `SshField`) and built as bytes (`ssh_w_*`) |
| [ed25519.l0](../user/lib/crypto/ed25519.l0) | Ed25519 (RFC 8032): a public key, a signature made and checked, on x25519.l0's field and sha512.l0 |
| [sshkey.l0](../user/lib/crypto/sshkey.l0) | public key blobs of `ssh-ed25519`, `ecdsa-sha2-nistp256` and `ssh-rsa`, their signatures checked (`ssh_sig_ok`, RSA as `rsa-sha2-256` and `-512`); OpenSSH's private key file read (`ssh_key_of_text`) and written (`ssh_key_text`), an Ed25519 key not encrypted; `SHA256:` fingerprints; `known_hosts` read and its lines made |
| [ssh.l0](../user/lib/proto/ssh.l0) | the transport (RFC 4253): version lines, the key exchange, keys, packets sealed and opened, as `SshOut`s: the connection after a step, the bytes to send and the `SshEvent`s that happened |
| [sshconn.l0](../user/lib/proto/sshconn.l0) | the user's authentication (RFC 4252, 4256) and one session channel (RFC 4254) |
| [sshc.l0](../user/lib/proto/sshc.l0) | the connection over `inet`'s TCP, its ring read, and the login run to its end: the host's key, the methods, the prompts |
| [sshd.l0](../user/lib/proto/sshd.l0) | the server's side of the transport, as `SshdOut`s: the client's version line and KEXINIT read, the exchange answered and signed by an Ed25519 host key, `ssh-userauth` accepted, and every packet after that handed to the caller (`SshdPacket`) |
| [sshdauth.l0](../user/lib/proto/sshdauth.l0) | the server's side of the user's authentication: `authorized_keys` read, and each request answered, by `publickey` only |
| [sshdchan.l0](../user/lib/proto/sshdchan.l0) | the server's side of the session channel: the open, pty-req, shell, exec and the `sftp` subsystem, data both ways within the windows, and the exit status, EOF and close |
| [sftp.l0](../user/lib/proto/sftp.l0) | SFTP version 3, the server's side: a client's requests read from its bytes (`sftp_feed`, `SftpReq`) and each answer built |
| [sftpc.l0](../user/lib/proto/sftpc.l0) | SFTP's client side, on the same packets: each request built and the server's replies read (`sftpc_feed`, `SftpReply`) |

**The server's transport.** `sshd_start KEY SECRET COOKIE` makes the
version line and a KEXINIT offering `curve25519-sha256`, OpenSSH's
strict exchange (`kex-strict-s-v00@openssh.com`), an `ssh-ed25519` host
key and the client's three ciphers (`sshd_start_with` offers fewer);
`sshd_more d b i j` reads what the client sends, in any pieces. Of each
list the server takes the first the client names that it offers too;
the exchange hash has the client's values first, its signature is the
host key's, and each direction is keyed by its own letters of RFC 4253
7.2, the server writing with B and D and reading with A and C. A client
offering `ext-info-c` is told `server-sig-algs`. The strict exchange,
its KEXINIT first and nothing else until NEWKEYS, holds as for the
client; a second key exchange ends the connection. Once `ssh-userauth`
is accepted, the caller is told (`SshdReady`); each packet numbered 50
and up is then handed on, and answered with `sshd_send_payload`.
`sshd_test.l0` runs `ssh.l0`'s client against it on the host, with each
cipher, and its refusals: another SSH, no version line, no cipher in
common, a packet out of turn, a public key of small order.

**The server's login.** `sshdauth.l0` answers each USERAUTH_REQUEST
(`sshd_auth_step`), and takes only `publickey`: L0S has no users or
passwords, so the key is all that is asked and any user name goes with
it. The keys let in are an `authorized_keys` text's
(`sshd_authorized_keys`): a line of a key type (`ssh-ed25519`,
`ecdsa-sha2-nistp256` or `ssh-rsa`), its base64 blob and a comment. A
line that begins with options (`from=`, `command=` and the rest) lets
nothing in, since sshd keeps none of them and would let the key in
whole. A key offered without a signature is answered PK_OK if it would
be taken; with one, it is taken if the signature is the key's over the
session id and the request, by its own algorithm (RSA by SHA-2 only).
`none` is answered with the methods, `publickey`, uncounted; every other
failure counts, and the sixth tells the caller to end the connection.
`sshdauth_test.l0` tests these, and `sshd_test.l0` the client's own login
over the transport, let in and refused.

**The server's session.** `sshdchan.l0` keeps one session channel a
connection (`sshd_chan_step`), our number for it 0. A second session,
any other channel type, `env`, a subsystem but `sftp` and every global
request wanting a reply are refused; `pty-req` is answered success and
kept (`.pty`), `window-change` taken quietly. A `shell`, an `exec` or
the `sftp` subsystem, the first only, is told the caller (`SshdShell`,
`SshdExec CMD`, `SshdSftp`), and so is the client's data (`SshdInput`),
its EOF and its close. The caller's output goes with `sshd_chan_write`, as much as the client's window and
packet size let, the rest held until a WINDOW_ADJUST; our own window of
2 MB is opened again once half is taken. `sshd_chan_exit STATUS` sends,
after what is held, EOF, `exit-status` and the close. `sshdchan_test.l0`
tests each from messages built by hand, and `sshd_test.l0` a shell and a
command run by L0S's client over the transport.

**The server.** `/sbin/sshd [PORT]` listens on port 22, or PORT, once
`inet` is up, and says so with its host key's fingerprint and how many
keys may log in. It waits for `inet` as long as it takes, looking four
times a second and saying once that it waits: `inet` registers only
once it has an address, which DHCP may give late, or after a cable is
put in. Its host key is `/etc/ssh/ssh_host_ed25519_key`, an
OpenSSH private key file; with none it makes one from `random`'s bytes
and writes it there as `ssh-keygen` would (`ssh_key_text`), or, where it
cannot, keeps it for this run only, which it warns of. Each connection
is accepted with 48 bytes of `random`'s for its exchange, reads
`/etc/ssh/authorized_keys` again, and is a terminal as `tty.l0` says,
its port registered as `ssh1`, `ssh2` and so on: a shell is `sh NAME` on
it, a command `sh -c CMD` with it as its terminal, started from `/bin/sh`
and watched. What is typed is edited into lines by the same editor
`uart` uses (`tty.l0`'s `Console`); with a pty, as `ssh` asks for a
login, it is echoed and each newline written goes as CR LF. The
process's exit ends the session with its status; the connection's end
ends the process. Its connections' pure part is
[conn.l0](../user/sbin/sshd/conn.l0), tested by running `ssh.l0`'s client
against it; the e2e case `sshd` logs in with the host's OpenSSH `ssh`.

**Files over SSH.** `sshd` serves SFTP version 3, which OpenSSH's `sftp`
speaks, and its `scp` since OpenSSH 9: files read and written, listed,
renamed and removed, directories made and removed, on the volumes, and
read on the initramfs, which refuses every change. A session of the
`sftp` subsystem has no process: `conn.l0` gives `sshd` each request
`sftp.l0` read, and [files.l0](../user/sbin/sshd/files.l0) carries it out
with the ordinary file calls and the `fs` protocol, one at a time, before
anything else is served. A path is from `/`. `posix-rename@openssh.com`,
the one extension offered and what `sftp`'s `rename` uses, replaces what
is there in one step; the protocol's own rename refuses to. What is
written is delivered to `fs` each time it reaches another 64 KB of the
file, and at the close, so a full disk or a failed one is said of the
write that reaches it, or a later one, or the close. Permissions say only
whether a file is a program: a new file sent with an execute bit is
marked one on L0FS, and FAT32, which marks none, takes any.

L0S's files are read and written in order, where SFTP names a place for
each. OpenSSH's clients ask in order. A read elsewhere is read on to, or
the file started again; a write elsewhere is refused. `scp` opens the
file it writes over without emptying it, and sets its size after the last
write, so a file opened so waits for its first write: at 0 it is written
anew, at its end added to. `sftp_test.l0` tests the requests and answers
as bytes, `files_test.l0` the handles on the host's files, and the e2e
case `sftp` the host's `scp` and `sftp`, on an L0FS volume and a FAT32
one. Under QEMU's emulation 2.2 MB takes about 5 s up and 7 s down, no
slower than `cat` over `ssh`.

**The transport.** `ssh_start secret cookie` makes the version line,
`SSH-2.0-L0S_1.0`, and the KEXINIT; `ssh_more s b i j` reads what the
server sends, in any pieces. Lines before the server's version line are
passed over; one of another SSH than 2.0 (or 1.99) is refused. The
exchange is `curve25519-sha256` (RFC 8731), with OpenSSH's strict key
exchange when the server offers it too: its KEXINIT must then be its
first packet, nothing but the exchange's own packets may come during it,
and each direction's sequence numbers start again at NEWKEYS, which is
what keeps a packet from being slipped in or dropped unseen (CVE-2023-48795).
The host's key may be `ssh-ed25519`, `ecdsa-sha2-nistp256`,
`rsa-sha2-512` or `rsa-sha2-256`, and must sign the exchange hash;
packets are sealed by `chacha20-poly1305@openssh.com`,
`aes256-gcm@openssh.com` or `aes128-gcm@openssh.com`, chosen apart for
each direction, best first, and keys derived as RFC 4253 7.2 says; no
compression. Once the host's key has signed, the transport tells the
caller (`SshHostKey`) and holds what comes until the caller has looked
the key up and calls `ssh_host_accept`, which sends NEWKEYS and asks for
`ssh-userauth`. IGNORE, DEBUG, UNIMPLEMENTED and EXT_INFO are passed
over; a message it does not know, once up, is answered UNIMPLEMENTED; a
DISCONNECT ends it. Against a server written apart from it, on Python's
`cryptography` ([tests/ssh/vectors.py](../tests/ssh/vectors.py)), it
derives the same exchange hash and keys, and opens and seals the same
packets, byte for byte, with each cipher (`ssh_test.l0`).

**The login.** `sshc_login` runs the events to the end of the user's
authentication. The host's key is looked up in `/etc/ssh/known_hosts`,
by `HOST`, or `[HOST]:PORT` for any port but 22, and its type: known, it
goes on; known by another key of its type, the login is refused, saying
so; unknown, its `SHA256:` fingerprint is shown on standard error, and
`yes` typed accepts it, and adds its line to the file if the file can be
written (on a system volume it can; on the initramfs it is said that it
was not remembered). Then `none` is asked, for the methods the server
allows, and they are tried in OpenSSH's order: `publickey`, once, with
the Ed25519 key given, its signature over the session id and the
request; `keyboard-interactive`, up to three times, its prompts shown
and answered on the terminal, hidden unless the server says to echo;
`password`, up to three times, `USER@HOST's password:` asked as a hidden
line. When none is left it is `Permission denied (METHODS)`. A banner
is shown on standard error.

**The session.** One `session` channel, opened with a window of 2 MB
and packets of 32 KB, which is opened again by as much as has come once
half of it has; what is sent waits for the server's window and is cut to
its packet size. A shell asks for a pty, `dumb`, 80 by 24, its ECHO off
(the terminal here echoes), then `shell`; a command, `exec`. The data,
its standard error, its end, its exit status or signal and its close are
events. A global request, a channel request or a channel the server
opens (for forwarding) is refused.

**`ssh` and `scp`** ([programs.md](programs.md)) find the key at `-i`
or `/etc/ssh/id_ed25519`, the terminal from `tty_get`, and wait on the
connection's port and the terminal's at once. A shell's output is shown
without its escape sequences, carriage returns and bells, a sequence cut
between two packets dropped whole. The password is read with the
terminal's hidden line, `"s"` (tty.l0).

`scp` copies by SFTP ([transfer.l0](../user/bin/scp/transfer.l0)), to
OpenSSH or to another board's `sshd`. It asks what the remote path is
first: up, a directory there takes the file under its own name; down, a
directory is refused. Neither end holds the file whole: pieces of 32 KB
are asked for or sent, up to 16 ahead of the answers. A piece that comes
short, as a file's last does, has the rest asked for again from where it
ended, until the server says the file has ended, so the size it first
gave need not be right. A write that fails, on either end, stops the
copy there. `scp -O`, as OpenSSH's, speaks the older scp protocol to
`scp -t` or `scp -f` on the host, for one with no SFTP; it holds the
file whole.

**A board's key.** `make ssh-etc [KEY=PATH] [KNOWN=PATH]
[AUTHORIZED=PATH]` stages `build/ssh-etc`: the key, refused unless
`ssh-keygen -y` reads it as Ed25519 with no passphrase, mode 0600, as
`id_ed25519`; `known_hosts` from KNOWN, whose lines must not be hashed
(`ssh-keyscan HOST` makes such lines); and `authorized_keys` from
AUTHORIZED, refused unless it has an `ssh-ed25519` line, the keys
`sshd` lets in, as a laptop's `~/.ssh/id_ed25519.pub`. Each only if
given, and KEY or AUTHORIZED at least. While it is there, `make
initramfs` and `make pi5-initramfs` put it in the archive as
`/etc/ssh`, and `install` carries it onto a system volume with the rest
of `/etc`; `tools/mkrelease` leaves the key and `authorized_keys` out
of a release, which the proxy serves to any installer. `rm -rf build/ssh-etc` leaves it out
again. A key can also be copied onto the card's FAT32 boot partition
from another machine, and named with `-i`, or copied from there to
`/etc/ssh/id_ed25519` on a `/` that can be written.

**Testing.** The `ssh` e2e case runs the host's own OpenSSH `sshd`, as
the user, on a free port with the case's host key and the board's user
key, every login a script of the case's, so that the user's own shell
plays no part ([tests/e2e/ssh](../tests/e2e/ssh)).

## Reaching a model's API

```
ask ──HTTP──▶ inet ──▶ the host's proxy ──HTTPS, x-api-key──▶ api.anthropic.com
    ◀─events──       ◀─ streamed as it comes ─
```

A model's API is HTTPS only, and L0S has no TLS, so a board reaches
Anthropic's Messages API through a proxy on the development host,
[tools/api-proxy](../tools/api-proxy/proxy.py), in Python with aiohttp
in its own venv (`make proxy` makes `build/proxy/venv` and the boards'
token, `build/proxy/token`, 32 random hex digits made once, mode 600,
and the strikes and icons the app builder's previews are painted with).
`make proxy-run [PROXY_LISTEN=ADDR:PORT]` runs it on 127.0.0.1:8765
unless given, with that token and the host's `ANTHROPIC_API_KEY`,
without which it will not start. It:

- listens on the one address it is given, which must be loopback or
  private (RFC 1918), never `0.0.0.0`, or it says so and exits;
- takes `POST /v1/messages` and `/v1/messages/count_tokens`, `PUT`
  and `GET /backup`, `POST /build` and `GET /build/NAME/image`, `GET
  /release/BOARD/manifest` and `GET /release/BOARD/PART/PATH`, and
  nothing else, any other path or method a 404,
  and refuses a request without
  `Authorization: Bearer TOKEN`, compared in constant time, with a 401
  whose message is "the proxy refused this board's token"; its own
  refusals are JSON in the API's error form;
- sends the body upstream as it came, `https://api.anthropic.com`
  unless `--upstream` names another base URL, with the board's
  `content-type`, `anthropic-version` and `anthropic-beta` and no other
  header of the board's, and `x-api-key` added;
- passes back the answer's status and `content-type`, and its body as
  each piece comes, never gathered; an answer that breaks off upstream
  closes the board's connection, so the board sees it cut short;
- counts what is spent and refuses nothing for it: each answer's usage
  (input, output, cache written, cache read, from `message_start` and
  `message_delta`, or a JSON answer's) is a JSON line in
  `build/proxy/usage.jsonl` with its time (UTC), path, model and status,
  and `proxy.py --day [YYYY-MM-DD]` totals a day's;
- keeps the agent's home ([agent.md](agent.md#the-home)) in `--backup
  DIR`, `build/proxy/backup` unless given, without going upstream: a
  `PUT /backup`'s body, the home as a cpio archive (newc,
  [cpio.py](../tools/api-proxy/cpio.py)), is unpacked into `DIR/home`,
  which it replaces whole, and kept as `DIR/archive/STAMP.cpio`, STAMP
  the time in UTC; one that is not an archive, or names a path that is
  absolute or holds `..`, is a 400 and changes nothing. A `GET
  /backup` answers `DIR/home` packed as it is now, so a copy edited on
  the host goes back as it is; 404 if there is none;
- builds the agent's apps ([agent.md](agent.md#building-an-app)),
  without going upstream: a `POST /build` of `{"name", "prompt"}` has
  a Claude Code session on the host write and build the app NAME
  ([builder.py](../tools/api-proxy/builder.py)), in a folder of its
  own, `--builder-dir DIR/NAME` (`~/.local/state/l0s-builder` unless
  given), outside the L0S tree, so that L0S's own rules for its changes
  are not read there; NAME's first prompt starts its session, its
  session ID kept in the folder, and each later one resumes it. Beside
  the app's source is `l0s/`, a git worktree of L0S on the app's own
  branch, `app/NAME`, made from L0S's `main` at its first build (or the
  branch, if it is there): the session reads L0S there, and may change
  its libraries there in place when the app needs more than they have.
  Before each build the builder merges `main` into `app/NAME`, hooks
  skipped, said as a `progress` line (`main merged into app/NAME: N
  commits`), so the app is built on L0S as it is now. A merge with
  conflicts is left in progress and the session's prompt, before the
  request, names each file in conflict, to resolve keeping both sides;
  the build then fails while one of them still holds a conflict marker
  (a line starting `<<<<<<< ` or `>>>>>>> `, or `=======`), and the
  merge waits for the next build, which says so and names those still
  marked. A merge that fails otherwise is undone and fails the build.
  After a build that made a program, what it changed there is committed
  on `app/NAME` by the builder, hooks skipped, with the merge if one is
  in progress, the change's files named in the summary (with a merge,
  every file the branch changes from `main`'s); it reaches L0S only if
  the person merges the branch, by hand. The
  session is `claude -p`, its events read as stream-json, on
  `--builder-model` (`claude-opus-5-5`) at `--builder-effort`
  (`medium`), logged in as the host's Claude Code is: it is started
  without `ANTHROPIC_API_KEY` or any other of the API's variables, and
  a session whose first event names a key source other than `none` is
  ended and the build failed. It runs `--restricted`,
  `--strict-mcp-config` and `--permission-mode dontAsk`, so only what
  is allowed runs: reading, writing and editing in its folder and its
  worktree only, never `git`, which the builder alone runs, and the
  commands `l0 check`, `fmt`,
  `doc` and `spec`, `make -s -C L0S doc`, `graphify explain` and
  `affected`, `ls`, `cat`, `head`, `tail`, `wc`, `grep` and `file`,
  `l0s-app-new` ([bin/l0s-app-new](../tools/api-proxy/bin/l0s-app-new),
  L0S's `tools/l0s-app-new` writing a new app's `NAME.l0`, its test,
  `main.l0` and `preview.l0` into the folder in the shape the `l0s-ui`
  skill's `apps.md` teaches, never over a file that is there),
  and `l0s-app-build`, first on its `PATH`
  ([bin/l0s-app-build](../tools/api-proxy/bin/l0s-app-build)), which
  checks and builds every `.l0` of its folder, `main.l0` last, with
  the Makefile's `app-libs` (every program's libraries and a window's,
  and those of each Makefile variable it is given), their files the
  worktree's (`L0S_TREE`), into the program `NAME`, leaving out
  `preview.l0`; and `l0s-app-preview`
  ([bin/l0s-app-preview](../tools/api-proxy/bin/l0s-app-preview)),
  which builds the folder's `preview.l0`, a `main` calling the
  toolkit's `ui_preview` with the app's scenes ([toolkit.md](toolkit.md#previewing-on-the-host)),
  with the same libraries and `UI_PREVIEW`, for the host, and runs it:
  each scene painted as the board paints it into `preview/SCENE.png`,
  its text and icons from L0S's `build/` (`L0S_BUILD`), whose strikes
  and icons `make proxy` makes. The preview is the session's own
  program, and an L0 program can write any file its user can, so it
  runs under bubblewrap, every file read-only but `preview/`, with no
  network; with no `bwrap` on the host it is refused. An appended
  system prompt says what an L0S app is; to read `apps.md`, the recipe
  from a description to an app, first, then L0's spec and the skills;
  to start with `l0s-app-new`, fill in the view and update from the
  recipe, `user/apps/todo` its example, `l0 fmt` and `l0 check` as it
  goes, then write scenes for the states that matter, preview them and
  Read the PNGs, fixing what looks wrong before it builds with
  `l0s-app-build`, with no spec or roadmap and tests welcome but not
  needed; to write what the toolkit lacks in the app itself first and
  only then change the library in its worktree; and to end with what
  the app does and which of L0S's files it changed. The
  answer is server-sent events: `progress` `{"text"}`, the session's
  text and each tool it uses, a line each; `preview`, for each scene
  `l0s-app-preview` writes into the app's `preview/SCENE.png` during
  the build, found within half a second of its writing, even while
  the command that painted it goes on (a preview then a build in one
  command), and read again while it is not yet a whole PNG, its data not
  JSON but two lines, the scene's name (lowercase letters, digits, `-`
  and `_`, at most 32) and its PNG, recompressed at zlib's best, in
  base64, 8 MB at most before it; then `done` `{"summary",
  "size"}`, once a program newer than any before is there and is an
  ELF, or `failed` `{"why"}`; a comment every 15 s the session says
  nothing; at most 30 minutes. `GET /build/NAME/image` is the program
  then, 404 before. A name that is not a program's (lowercase letters,
  digits and `-`, a letter first, at most 32), or no prompt, is a 400;
  a build while another runs a 409, `busy_error`. A board whose
  connection closes ends the session;
- serves releases of L0S, what the installer fetches
  ([boot.md](boot.md#installing-from-the-proxy)), from `--release DIR`,
  `build/release` unless given, without going upstream
  ([release.py](../tools/api-proxy/release.py)). `make release` stages
  `build/release/pi5` and `build/release/virt` with
  [tools/mkrelease](../tools/mkrelease), each a directory per part:
  `system` (the programs as `make root` stages them, with the apps
  of the Makefile's `RELEASE_APPS`, Calculator, which the initramfs
  leaves out, as `make release-apps` stages them, and the board's
  `/etc` as its initramfs has it, `/etc/agent` included), `boot` on the
  Pi 5 (what `make pi5-card` writes: `l0.img`, `config.txt`,
  `cmdline.txt`, the device trees and `input.bin`), `agent` (the home's
  `CLAUDE.md` and `CONSTITUTION.md`), `speech` (Whistle's model, as
  `whistle.cact`) and on the Pi 5 `eeprom` (Raspberry Pi's bootloader
  image, as `pieeprom.bin`). The model and the image are fetched once
  into `build/fetch`, each from a commit the Makefile pins (Hugging
  Face's `Cactus-Compute/whistle`, rpi-eeprom's
  `firmware-2712/default`) and kept only if its SHA-256 is the one
  pinned; `WHISTLE_MODEL=FILE` and `PIEEPROM=FILE` give files of one's
  own instead. `GET
  /release/BOARD/manifest` is made from the files as they are, a line
  each, `PART SIZE SHA256 MODE PATH` (MODE `x` for a file with an
  execute bit, else `-`; PATH within the part), in order of part then
  path, a file's hash kept until its size or time changes. `GET
  /release/BOARD/PART/PATH` is the file, sent from the disk as it is
  read, never whole in memory, with its `Content-Length`. A board with
  no release, a part not one of the five, or a path that resolves
  outside the board's release or to no file, is a 404.

On the board, [proto/model.l0](../user/lib/proto/model.l0) is the
provider behind one interface. It finds the proxy and the token in two
files:

- `/etc/agent/config`, a line each, `#` a comment: `api HOST:PORT`, the
  proxy, or `api https://HOST[:PORT]`, the API itself over TLS (one of
  them is needed); `model NAME`, `claude-sonnet-5-5` if none;
  `max_tokens N`, 8192 if none; `proxy HOST:PORT`, the proxy for what
  only it serves, beside an `api` that is the API itself; any other key
  is left for its program;
- `/etc/agent/token`, the board's token for the proxy, or for the API
  itself its key, its first line;
- `/etc/agent/proxy-token`, the proxy's token, its first line, when a
  `proxy` line names it.

`model_connect n np ap c` opens the connection, to the proxy, or over
TLS to the API, its certificate checked to the board's roots.
`model_request` makes a request's bytes, `POST /v1/messages` with the
token as its bearer to the proxy, or as `x-api-key` to the API, `anthropic-version: 2023-06-01` and a body of
`model`, `max_tokens`, `stream: true` and the `system`, `messages` and
`tools` given as `Json`, so a caller adds `cache_control` where it
wants it; `model_events` reads each event of the stream as
`ModelEvent`s: `MText` (a block's text as it comes), `MToolStart` and
`MToolInput` (a tool's use and its input's JSON in pieces),
`MBlockStop`, `MStop` (why the answer stopped), `MUsage` (each count -1
where the event does not say it) and `MError`; `ping` gives none.

`ask TEXT...` ([user/bin/ask](../user/bin/ask/ask.l0)) asks it a
question: it reads the configuration, opens `api`, posts the words as
one user message, and writes each text piece as it comes, then a
newline. A 401 says the proxy refused the board's token, any other
refusal or an `error` event says the API's error message, and a
missing configuration says which file is missing.

A board on QEMU's user network reaches a proxy on the host's loopback
as 10.0.2.2: `api 10.0.2.2:8765`. A Pi 5 reaches it at the host's
address on the LAN its DHCP lease is on, where the proxy must listen on
that address (`make proxy-run PROXY_LISTEN=192.168.1.10:8765`, `api
192.168.1.10:8765`; `run net` shows the Pi's lease, and `ip -4 addr`
the host's address on that network). QEMU's user network reaches the
host's LAN address too, so one proxy there serves both boards with the
same `/etc/agent`.

A board is given the proxy by `make agent-etc API=HOST:PORT
[MODEL=NAME] [PROXY=HOST:PORT]`, which writes `build/agent-etc/config`
(`api`, and `model` and `proxy` if given) and copies
`build/proxy/token` beside it as `token`, and with `PROXY` as
`proxy-token` too.
While that directory is there, the demo's initramfs (`make initramfs`,
`make demo`) and the Pi 5's (`make pi5-initramfs`, and so
`pi5-netboot` and `pi5-card`) take it as `/etc/agent`, and `install`
carries it onto a system volume with the rest of `/etc`; `rm -rf
build/agent-etc` leaves it out again. On a `/` that can be written, a
system volume, the two files may be written at a shell instead: `mkdir
/etc/agent`, `write /etc/agent/config api HOST:PORT` and `write
/etc/agent/token TOKEN`. The token is never in the source tree: it is
made in `build/`, and the e2e case's is a test's own, which only the
stand-in's proxy takes.

With TLS a board needs no proxy: `api https://api.anthropic.com` in
`/etc/agent/config` and the API key as `/etc/agent/token` reach the API
straight from the board, which then holds the key. `build_app` and the
release's and backup's endpoints are the proxy's and do not exist there:
`install --net`, `agent backup`, `agent restore` and `agentd`'s
`build_app` ask the proxy in plain HTTP, so they ask the one a `proxy
HOST:PORT` line names, with `/etc/agent/proxy-token`'s token, never the
key (`model_proxy_read`, `model_proxy_of`); `build_app` on a
connection of its own, given up when the build ends, so the model's
requests never take it. With no `proxy` line they refuse such a
configuration before connecting, so the key never goes out
unencrypted. `make agent-etc
API=https://api.anthropic.com PROXY=HOST:PORT` writes both, the proxy's
token in `token` too, which the API's key then replaces; an update
keeps all three files (`release_kept_system`).

## The network on the Raspberry Pi 5

```
inet ──nic──▶ gem ──MDIO──▶ BCM54213PE PHY ──▶ the RJ45 port
     ◀─frm──      ──DMA, 64 GB up──▶ RP1's GEM
```

`gem` ([user/sbin/gem](../user/sbin/gem/gem.l0)) drives the Pi 5's Ethernet
port and serves the nic protocol as `nic`, as `virtio-net` does on QEMU.
It is a first draft that has run nowhere: what it writes follows Linux's
macb driver and RP1's device tree, Raspberry Pi's rpi-6.12.y. The port
is RP1's Cadence GEM, at RP1's 0x40100000, which L0's region onto RP1
holds at 0x1F00100000 ([regs.l0](../user/sbin/gem/regs.l0)), and behind it
a Broadcom BCM54213PE PHY at MDIO address 1
([phy.l0](../user/sbin/gem/phy.l0)). It:

- knows the GEM by its module ID and checks that it takes 64-bit
  addresses, since RP1 reaches the Pi's memory at the CPU's addresses (not
  0x10_0000_0000 above them, which went nowhere on a board). It takes
  the GEM's interrupt, RP1's MSI-X vector 6, level-triggered (interrupt
  166), and wakes on the kernel's alarm (call 297) to look at the link;
  on a board `inet` got a DHCP lease through it. With no RP1, as on
  QEMU, it says so and exits 0
- takes the board's Ethernet address from the firmware,
  `GET_BOARD_MAC_ADDRESS` through the mailbox
  ([mailbox.l0](../user/lib/sys/mailbox.l0), shared with `rtc`), or else
  what the GEM's first specific address already holds
- lets the PHY's reset line go if no PHY answers, as when the board
  booted from its card, whose bootloader leaves it held (a network
  boot's lets it go): RP1's GPIO 32 (`phy-reset-gpios`) made a GPIO
  its bank's RIO drives, low for 5 ms, then high, and the PHY asked
  again 50 ms after, as Linux's MDIO bus pulses it
- sets the GEM up for RGMII with MDC at pclk / 128, resets the PHY, has
  it delay both clocks (rgmii-id: shadow 7's `RGMII_SKEW_EN`, shadow 3's
  `GTXCLK_EN`), advertises every speed and autonegotiates
- keeps a receive ring of 64 buffers of 2048 bytes and a transmit ring
  of 32, in 49 DMA pages, with 16-byte descriptors (`ADDR64`); the queues
  it does not use point at one descriptor marked used. The receive
  buffers' 32 pages are those it shares to read, and 24 slots, in 12 pages,
  those it shares to send from; 8 buffers more are its own, for frames sent
  in messages, and one that finds none free is refused
- reads the receive ring on each interrupt, and the PHY's link every
  half second, on the alarm; only if the interrupt cannot be had does it
  poll, the ring between requests, every millisecond when idle. A link
  coming up sets NCFGR's speed and duplex, lays the rings
  out afresh and enables the GEM, as `macb_mac_link_up` does; a link
  going down disables it. Each is a line in the log, and a `lnk up` or
  `lnk down` notice to each listener
- waits for no frame it sends ([txq.l0](../user/sbin/gem/txq.l0)): those to
  go are given to the GEM in batches of up to 31, and those that come
  while it has one wait for the next, started when the GEM's interrupt
  (TCOMP, TXUBR) or any other message finds the last one's descriptors all
  marked used. A frame that fails, or a batch not over in 100 ms, restarts
  the GEM, whose transmit side stops at an error, and what was to go is
  lost; the log has it at debug

The Pi's DMA does not see the CPU's caches, so every page is cleaned
right after the CPU writes it and invalidated before it reads what the
GEM wrote; `gem` does both for the pages it shares too. Four descriptors
share a cache line, and cleaning a line would undo what the GEM had
written since into the others. So receive descriptors are given back four
at a time, once the GEM has used all of the line's and no one reads their
buffers, in whatever order that comes, and transmit descriptors are
written only while the GEM sends nothing, which is what the batches are
for.

On a Pi 5, wired to a Linux machine, plain TCP comes at 24 MB/s to a
program that throws it away and goes at 17.5, and a ping takes under
0.25 ms. A file of 67 MB by `sftp` comes onto the card, at 1.8 V, at
10.7 to 11.0 MB/s and goes off it at 13.2 to 13.6, with no frame lost, its CPU at the
2.4 GHz `hvs` sets (see [the Pi 5](pi5.md)). A program on the
board, its card at 3.3 V, writes a file to the card at 13.7 to 15.2 MB/s and reads it at 20.

On a board where `gem` does not come up, check, beside `gem`'s line, which names its address and the PHY's ID (0x600d84a2
for this PHY's revision 2):
- that the firmware gives the address. Without it, and with nothing in
  SA1B and SA1T, `gem` fails
- that the PHY answers. Booted from the network it does; booted from
  the card it did not until `gem` let its reset line go, which a card
  boot has confirmed: "the PHY answered once its reset line was let
  go", then the link at 1000 Mb/s and `inet`'s lease, so RP1's Ethernet
  clocks were on. "No PHY answers ..., after its reset line was let
  go" would mean the PHY is not at address 1, or GPIO 32 is not its
  line
- the link line, and frames both ways: `inet`'s lease, `ping`. A link
  with nothing sent may mean RP1's Ethernet clocks were left off by the
  firmware (`clk_eth`, `clk_eth_tsu` in RP1's clocks block, which `gem`
  does not set up), as a card's bootloader, which never used the port,
  may leave them, or the RGMII delays are doubled or missing
- the AXI pipelining register, AMP at 0x54 (`cdns,ar2r-max-pipe`,
  `cdns,aw2w-max-pipe`, `cdns,use-aw2b-fill`), as Linux sets it: 8 reads
  and 8 writes at once. `dmesg`'s "the GEM lost frames: N overran" says
  memory took the frames too slowly, as it did while the card was
  written until `rp1_up` gave RP1's DMA its priority in memory (see
  [the Pi 5](pi5.md))
- that DCFG1 gives the bus's width, and DCFG6 the queues there are

## Limits

- **The network is one card, IPv4's datagrams and a small TCP.**
  `virtio-net` drives the first card on the board, sends one frame at a
  time and waits up to 2 seconds for the card to take it, and accepts no feature but
  its address, so it neither offloads checksums nor merges buffers.
  On the Pi 5, `gem` takes frames of up to 1536 bytes in one buffer each,
  no jumbo frames and no multicast, and frames sent while it has a batch
  wait for all of that to go. A driver shares its frames with one process,
  which can read every frame that comes, and trusts it to say `done`: a
  sharer that never does leaves the card with no buffers.
  `inet` has one interface, set by its arguments or by DHCP, which
  takes no other options than the mask, the first router, the first
  name server and the first NTP server. Its lease is looked at only when `rtc clock` tells it a
  minute has begun, so with no clock running it is never renewed, and
  a lease shorter than two minutes runs out before it is; one taken
  away leaves the clients' sockets and connections bound to an address
  that is gone. A name is resolved by each client, with no cache, to
  its first IPv4 address only, from one name server, over UDP alone, so
  an answer cut short is not asked again over TCP; while it waits the
  resolver drops anything else that comes to its client's port, and
  on a board with no virtio-rng its query's id is the clock's. It neither
  fragments nor takes fragments, so a datagram holds at most 1472 bytes;
  it has no IP options, and passes over every protocol but ICMP, UDP
  and TCP, without saying so; and it keeps at most 64 neighbours,
  starting again from one when it has as many, and 16 datagrams waiting
  for ARP, for 3 seconds. Any process may bind any port no one holds,
  and send from any port, bound or not.
- **`tftp` has one block in flight**, of 512 bytes, as RFC 1350 has
  it, with none of the options for bigger blocks or a window, so a file
  comes at one block a round trip.
- **TCP has the essentials, and little else.** `inet` holds 32
  connections, each with at most 32768 bytes of the client's data not
  yet acknowledged (more is refused, or resets it if the write named no
  reply port), and offers a window of at most 32 KB, a ring's room
  (no window scaling, so a ring of more would gain nothing). Each
  connection's ring is 64 KB and a region of `inet`'s and of its
  owner's, of which a process may open 64: `inet`'s 32 connections fit,
  and an owner that keeps many connections, or drops them without
  `tcp_rx_free`, runs out. At most 64 segments that arrive out of order are
  held, within the window; one more is dropped, and asked for again once
  those before it come. The retransmission timeout
  is 1 second, doubled each time, whatever the round trip is. What an
  owner sends is copied three times, into its sending pages, out of them,
  and into the driver's. A peer's selective acknowledgements are not
  read, so what `inet` sends again is all that is not acknowledged. There
  is no congestion control, no window scaling, timestamps, urgent data,
  nor simultaneous open; the segment size is the peer's SYN's, cut only
  by an ICMP too big, and never raised again for the connection (no
  RFC 4821 probing, so a router that sends no too big still loses a
  path smaller than 1500 bytes); ICMP's other errors do not end a
  connection, only the retransmissions' running out does (after 47
  seconds). A ring's data is told and taken whole, one notice
  and one `took` at a time, so a client sees no message boundary of the
  sender's, and each batch costs two messages, however small. Without a
  ring, a client whose port is full (32 messages) is given what `inet`
  holds for it only when it next tries, every 2 ms, and the window it
  offers is counted in the notices' bytes, not the data's; what a
  connection held is queued once more as it ends, and lost if the port
  is full still. A connection's owner is the pid that opened it, which is all
  the check there is. The first sequence number's offset is L0's `hash`
  of the ends and the secret, which is no cryptographic hash, and on a
  board with no virtio-rng there is no secret, so the first sequence
  number is the clock's, and guessable.
- **JSON is read whole, and its numbers roughly.** `json_read` reads a
  value from bytes that hold all of it, so a body is gathered before it
  is read; `json_float` reads a number's first 19 digits and scales them
  by powers of ten in floats, which is the nearest float or within an
  ulp or two of it. An object's fields are a list, found by name one by
  one, which suits the handful an API's object has.
- **HTTP is HTTP/1.1, a request at a time.** A connection carries one
  request and then its
  response, never several in flight; a head may be at most 16384 bytes;
  no content coding (gzip) is asked for or read, and `http` follows no
- **The time is one server's, to the second, and trusted.** `ntp` asks
  one server a round and takes its transmit time as it comes, with no
  correction for the time the answer took to arrive, no filtering
  across servers or rounds, no slewing (the clock jumps), and no
  authentication: anyone who can answer from the server's address and
  port with the token sets the clock. With no `inet` within
  5 minutes of starting, `ntp` exits, and does not try again.
  redirect. A connection's notices go to one port, which `http_connect`
  waits on alone, passing over another connection's.
- **TLS is a client of TLS 1.3 alone, as small as servers allow.** No
  TLS 1.2 or older; X25519 alone, so a server that asks for another
  group (a HelloRetryRequest) is refused; no client certificate, so a
  server that asks for one is refused; no resumption, no early data, no
  OCSP stapling or revocation of any kind; a record of at most 16384
  bytes, no record_size_limit. The code is not constant-time: its
  timing depends on keys and data, which matters for the session keys a
  network observer could time, if anyone could time it that finely. A
  certificate's nameConstraints and policies are not read (one marked
  critical is refused). The roots are those staged at build time, and
  the date is the board's clock's: one that says before 2024 refuses
  every certificate, and one set wrongly (ntp is not authenticated)
  could pass an expired one. On a Pi 5 `random` is `rng200`'s;
  without it `https://`
  fails, saying so.
- **SSH is a client of a shell, a command or a file, in lines.** One
  key exchange, curve25519-sha256 alone: a server's second, which
  OpenSSH asks for after a gigabyte under ChaCha20, ends the
  connection, and so does a server with no curve25519. The key offered
  is one Ed25519 key, not encrypted (a passphrase's bcrypt is not
  read); no agent, no certificates, no ECDSA or RSA keys of the user's.
  known_hosts' hashed hosts (`|1|`), patterns and markers match nothing.
  One channel: no port forwarding, X11, agent forwarding, or escapes
  such as `~.`; of the subsystems, SFTP alone, in `scp`. The terminals are of lines
  (desktop.md, Limits), so a shell's pty is `dumb` and full-screen
  programs cannot be used; nothing typed reaches the server until its
  line is ended, the window's size is never told, and lines typed ahead
  go to `ssh` while it runs, even after the remote shell has ended. A
  command gets no input. `scp` copies one file, with no `-r` and no
  times or modes kept, and takes an SFTP server's answers only in the
  order it asked, as OpenSSH and `sshd` give them. A copy that stops
  partway leaves what was written, over what was there. There is no
  `sftp` program. Not constant-time, as TLS.
- **`sshd` gives a shell, a command or every file, by key, to anyone
  whose key is listed.** L0S has no users, so every login is the same
  and its user name is passed over; there are no passwords, no `authorized_keys`
  options (a line with them lets nothing in), no certificates, and no
  limit by address. The host key is Ed25519 alone; one it makes on the
  initramfs, which cannot be written, is new at each start, so a
  client warns of a changed key. One key exchange, as the client's: a
  client's second, which OpenSSH asks for after a gigabyte, ends the
  connection. One session a connection, a shell, a command or
  SFTP: no forwarding of ports, X11 or the agent, no `env`, no other
  subsystem. The terminal is of lines, as uart's:
  a pty's size and modes are passed over, so full-screen programs cannot
  be used, and a command's input is edited into lines as a shell's is,
  CR a newline and Ctrl-D on an empty line its end. At most 16
  connections at once; one more is reset. The authorized keys are read
  again for each connection, the host key only at the start.
- **SFTP is what OpenSSH's `sftp` and `scp` and L0S's `scp` need.**
  `scp -O`, the older protocol, is not served. A file is written in order, anew or at its
  end, never in its middle, and cut only to nothing; one written over
  loses what is past the last write. No times or owners, no links, no
  `df`; a name with a space is refused, as `fs`'s requests are words. A
  listing does not say which files are programs, which a file's own
  attributes do. A copy that stops partway leaves what was written. At
  most 32 handles a connection and 12 files open over all of them; every
  other connection waits while a file is read or written.
- **A model's API is the host's, unless reached over TLS.** Through the
  proxy, the key and the TLS are the host's: the board speaks plain HTTP to it over the local network,
  so a board is tied to a host that runs it, and anything on that
  network that has the board's token can spend on the host's key. The
  proxy knows one token, forwards to one base URL, and caps nothing it
  counts; `ask` sends one message, with no system prompt and no tools.
