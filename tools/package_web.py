#!/usr/bin/env python3
"""Prepare a Godot web export for hosting with a per-file size limit.
Splits large files (wasm/pck) into chunks and injects a fetch shim that
reassembles them in the browser. Usage: package_web.py <export_dir> <out_dir>"""
import json, os, shutil, sys
CHUNK = 12 * 1024 * 1024
src, out = sys.argv[1], sys.argv[2]
shutil.rmtree(out, ignore_errors=True); os.makedirs(out)
parts = {}
for name in os.listdir(src):
    p = os.path.join(src, name)
    if name.endswith('.html'):
        continue
    size = os.path.getsize(p)
    if (size > CHUNK and name.endswith('.wasm')) or name.endswith('.pck'):
        names = []
        with open(p, 'rb') as f:
            i = 0
            while True:
                b = f.read(CHUNK)
                if not b: break
                pn = f"{name.replace('.', '_')}.{i}.wasm"  # .wasm: a served type on artifact hosting
                with open(os.path.join(out, pn), 'wb') as o: o.write(b)
                names.append(pn); i += 1
        parts[name] = names
    else:
        shutil.copy(p, os.path.join(out, name))
shim = """<script>
(function(){const parts=%s;const of=window.fetch.bind(window);
window.fetch=function(input,init){const url=(typeof input==='string')?input:(input&&input.url)||'';
const clean=url.split('?')[0];for(const k in parts){if(clean.endsWith(k)){
return Promise.all(parts[k].map(p=>of(p).then(r=>{if(!r.ok)throw new Error('load '+p);return r.arrayBuffer();}))).then(bufs=>{
let n=0;bufs.forEach(b=>n+=b.byteLength);const u=new Uint8Array(n);let o=0;bufs.forEach(b=>{u.set(new Uint8Array(b),o);o+=b.byteLength;});
return new Response(u,{status:200,headers:{'Content-Type':k.endsWith('.wasm')?'application/wasm':'application/octet-stream','Content-Length':String(n)}});});}}
return of(input,init);};})();
</script>
""" % json.dumps(parts)
html = open(os.path.join(src, 'index.html'), encoding='utf-8').read()
html = html.replace('<script src="index.js"></script>', shim + '<script src="index.js"></script>', 1)
html = html.replace('"ensureCrossOriginIsolationHeaders":true', '"ensureCrossOriginIsolationHeaders":false')
import re
# Artifact hosting wraps the page in its own skeleton: strip document-level tags.
html = re.sub(r'<!DOCTYPE html>\s*', '', html, flags=re.I)
html = re.sub(r'</?html[^>]*>|</?head>|</?body>', '', html, flags=re.I)
html = re.sub(r'<meta[^>]*>\s*', '', html, flags=re.I)
html = html.replace('</title>', '</title>\n<link rel="artifact-thumbnail" href="thumb.jpg">', 1)
open(os.path.join(out, 'index.html'), 'w', encoding='utf-8').write(html)
print(json.dumps(parts))
