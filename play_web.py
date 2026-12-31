"""Launch the isolated Dewfall build on a dedicated local browser origin."""
from functools import partial
from ipaddress import ip_address, ip_interface
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import sys
from pathlib import Path


if __name__ == "__main__":
    root = Path(__file__).resolve().parent / "build"
    if not all((root / f"index.{ext}").is_file() for ext in ("html", "wasm", "pck")):
        raise SystemExit("Extract the entire playtest archive first.")
    handler = partial(SimpleHTTPRequestHandler, directory=str(root))
    port = 48262 if "--combined" in sys.argv else 48261
    bind = "127.0.0.1"
    if "--wifi" in sys.argv:
        # Bind one explicit interface and accept clients on its home subnet.
        address = ip_interface(sys.argv[sys.argv.index("--wifi")+1])
        if address.version != 4 or not address.network.is_private or address.network.prefixlen < 16:
            raise SystemExit("Specify the Wi-Fi interface with its private prefix, e.g. 192.168.1.5/24")
        bind = str(address.ip)
        port = int(sys.argv[sys.argv.index("--wifi")+2])

    class Preview(ThreadingHTTPServer):
        def verify_request(self, request, client):
            return bind == "127.0.0.1" or ip_address(client[0]) in address.network

    with Preview((bind, port), handler) as server:
        print(f"Open http://{bind}:{port}/ in your browser. Ctrl+C stops the server.", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
