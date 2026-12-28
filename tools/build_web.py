"""Build the web version of the game into a folder you can publish.

Usage:  python3 tools/build_web.py /path/to/godot /path/to/output_folder

Needs Godot 4.3 plus its Web export templates installed (Godot menu: Editor > Manage Export Templates).
The engine file (wasm, about 35 MB) and the game data are written as base64 text files, because some hosts
(for example Claude artifacts) cap file size at 32 MiB and only serve common file types. A small script in
index.html decodes them again at load time.
"""
import base64, os, shutil, subprocess, sys

godot, out = sys.argv[1], os.path.abspath(sys.argv[2])
project = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
raw = os.path.join(out, "_raw")
shutil.rmtree(out, ignore_errors=True)
os.makedirs(raw)
subprocess.run([godot, "--headless", "--path", project, "--export-release", "Web", os.path.join(raw, "index.html")],
               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

wasm = open(os.path.join(raw, "index.wasm"), "rb").read()
half = len(wasm) // 2
for name, blob in [("index.wasm.1.txt", wasm[:half]), ("index.wasm.2.txt", wasm[half:]),
                   ("index.pck.txt", open(os.path.join(raw, "index.pck"), "rb").read())]:
    open(os.path.join(out, name), "w").write(base64.b64encode(blob).decode())
for name in os.listdir(raw):
    if name not in ("index.wasm", "index.pck", "index.html"):
        shutil.copy(os.path.join(raw, name), out)

shim = """<meta name="claude:search" content="A playable 3D prototype of a fantasy dice-and-board game. Roll a die around a ring board, earn gold, unlock and upgrade weapon pads that fire when you land on them, and defeat enemies in the middle. Grey-box placeholder art; a Monopoly-style board game mixed with tower defence.">
		<script>
/* Hosts may only serve common file types, so the engine (wasm) and game data (pck) are shipped as base64 text and decoded here. */
(function () {
	const orig = window.fetch.bind(window);
	function decode(b64) {
		const bin = atob(b64);
		const out = new Uint8Array(bin.length);
		for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
		return out;
	}
	async function text(name) { return (await orig(name)).text(); }
	window.fetch = async function (input, init) {
		const url = (typeof input === 'string' ? input : (input && input.url) || '').split('?')[0];
		if (url.endsWith('index.wasm')) {
			const parts = [];
			for (const p of ['index.wasm.1.txt', 'index.wasm.2.txt']) parts.push(decode(await text(p)));
			const whole = new Blob(parts, { type: 'application/wasm' });
			return new Response(whole, { status: 200, headers: { 'Content-Type': 'application/wasm', 'Content-Length': String(whole.size) } });
		}
		if (url.endsWith('index.pck')) {
			const whole = new Blob([decode(await text('index.pck.txt'))], { type: 'application/octet-stream' });
			return new Response(whole, { status: 200, headers: { 'Content-Type': 'application/octet-stream', 'Content-Length': String(whole.size) } });
		}
		return orig(input, init);
	};
})();
		</script>"""
html = open(os.path.join(raw, "index.html")).read()
html = html.replace("<title>Riot Dice</title>", "<title>Riot Dice</title>\n\t\t" + shim, 1)
html = html.replace('"ensureCrossOriginIsolationHeaders":true', '"ensureCrossOriginIsolationHeaders":false')
# Riot Dice loading page: dark ground, the logo, a paint-pink progress bar (no Godot branding)
html = html.replace("</style>", """#status { background-color: #15161b; }
#status-splash { max-width: 78%; max-height: 62%; margin: auto; object-fit: contain; }
#status-progress { accent-color: #ff2d95; height: 14px; bottom: 12%; width: 56%; }
</style>""", 1)
open(os.path.join(out, "index.html"), "w").write(html)
shutil.rmtree(raw)
print("Web build written to", out)
