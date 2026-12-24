"""Launch the isolated Dewfall build on a dedicated local browser origin."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
import sys
from pathlib import Path


if __name__ == "__main__":
    root = Path(__file__).resolve().parent / "build"
    if not all((root / f"index.{ext}").is_file() for ext in ("html", "wasm", "pck")):
        raise SystemExit("Extract the entire playtest archive first.")
    handler = partial(SimpleHTTPRequestHandler, directory=str(root))
    port = 48262 if "--combined" in sys.argv else 48261
    with ThreadingHTTPServer(("127.0.0.1", port), handler) as server:
        print(f"Open http://127.0.0.1:{port}/ in your browser. Ctrl+C stops the server.", flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass
