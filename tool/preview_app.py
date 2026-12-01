#!/usr/bin/env python3
"""Build the real Flutter app, then serve only that fresh build on this computer."""
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
import re
import shutil
import subprocess
import sys

ROOT = Path(__file__).resolve().parents[1]
OUTPUT = ROOT / 'build' / 'preview'
PORT = 8123


class PreviewHandler(SimpleHTTPRequestHandler):
    """Never cache a build, and support the byte ranges used for audio seeking."""

    extensions_map = {
        **SimpleHTTPRequestHandler.extensions_map,
        '.js': 'text/javascript', '.mjs': 'text/javascript',
        '.json': 'application/json', '.wasm': 'application/wasm',
    }
    remaining = None

    def end_headers(self):
        self.send_header('Cache-Control', 'no-store')
        super().end_headers()

    def send_head(self):
        self.remaining = None
        path = Path(self.translate_path(self.path))
        match = re.fullmatch(r'bytes=(\d+)-(\d*)', self.headers.get('Range', ''))
        if not match or not path.is_file():
            return super().send_head()
        size = path.stat().st_size
        start = int(match[1])
        end = min(int(match[2] or size - 1), size - 1)
        if start > end:
            self.send_response(416)
            self.send_header('Content-Range', f'bytes */{size}')
            self.send_header('Content-Length', '0')
            self.end_headers()
            return None
        source = path.open('rb')
        source.seek(start)
        self.remaining = end - start + 1
        self.send_response(206)
        self.send_header('Content-Type', self.guess_type(str(path)))
        self.send_header('Accept-Ranges', 'bytes')
        self.send_header('Content-Range', f'bytes {start}-{end}/{size}')
        self.send_header('Content-Length', str(self.remaining))
        self.end_headers()
        return source

    def copyfile(self, source, outputfile):
        try:
            if self.remaining is None:
                super().copyfile(source, outputfile)
            else:
                outputfile.write(source.read(self.remaining))
        except (BrokenPipeError, ConnectionResetError, ConnectionAbortedError):
            pass  # Browsers normally cancel audio requests when playback changes.


def build():
    flutter = shutil.which('flutter')
    if not flutter:
        raise SystemExit('Flutter was not found on PATH.')
    lockfile = ROOT / 'pubspec.lock'
    original = lockfile.read_bytes()
    # Remove only this script's generated folder, never build/web.
    if OUTPUT.exists():
        shutil.rmtree(OUTPUT)
    try:
        subprocess.run(
            [flutter, 'build', 'web', '--release', '--no-pub', '--output', str(OUTPUT)],
            cwd=ROOT, check=True,
        )
    finally:
        # A different local Flutter version can rewrite SDK-pinned packages.
        if lockfile.read_bytes() != original:
            lockfile.write_bytes(original)


def main():
    # Reserve the port first; requests are answered only after a successful build.
    handler = partial(PreviewHandler, directory=str(OUTPUT))
    with ThreadingHTTPServer(('127.0.0.1', PORT), handler, bind_and_activate=False) as server:
        server.allow_reuse_address = False
        server.server_bind()
        build()
        server.server_activate()
        print(f'Preview ready: http://localhost:{PORT}', flush=True)
        try:
            server.serve_forever()
        except KeyboardInterrupt:
            pass


if __name__ == '__main__':
    try:
        main()
    except subprocess.CalledProcessError as error:
        sys.exit(error.returncode)
