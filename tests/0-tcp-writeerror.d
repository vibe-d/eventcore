/++ dub.sdl:
	name "test"
	dependency "eventcore" path=".."
+/
module test;

import eventcore.core;
import core.time : Duration, msecs;
import std.socket : InternetAddress;
import std.stdio : writeln;

bool s_done;

void main()
{
	version (Posix) {

	// larger than the socket buffers of both ends, so that the write is
	// still pending when the peer goes away
	auto data = new ubyte[](32 * 1024 * 1024);

	auto baddr = new InternetAddress(0x7F000001, 40031);
	auto server = eventDriver.sockets.listenStream(baddr, StreamListenOptions.defaults, null);

	eventDriver.sockets.waitForConnections(server, (srv, incoming, scope addr) {
		auto tm = eventDriver.timers.create();
		eventDriver.timers.set(tm, 100.msecs, 0.msecs);
		eventDriver.timers.wait(tm, (tm) {
			// closing with unread data resets the connection
			assert(!eventDriver.sockets.releaseRef(incoming));
			assert(!eventDriver.sockets.releaseRef(server));
		});
	});

	eventDriver.sockets.connectStream(baddr, null, (sock, status) {
		assert(status == ConnectStatus.connected);
		eventDriver.sockets.write(sock, data, IOMode.all, (sock, wstatus, bytes) {
			assert(wstatus != IOStatus.ok);
			assert(bytes > 0 && bytes < data.length);
			eventDriver.sockets.releaseRef(sock);
			s_done = true;
		});
	});

	ExitReason er;
	do er = eventDriver.core.processEvents(Duration.max);
	while (er == ExitReason.idle);
	assert(er == ExitReason.outOfWaiters);
	assert(s_done);

	} else {
		writeln("Skipping: the size of a pending write is specific to the POSIX socket buffers.");
	}
}
