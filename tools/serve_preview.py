#!/usr/bin/env python3
"""Run the exported Flutter Web artifact on the local machine only."""
from http.server import ThreadingHTTPServer, SimpleHTTPRequestHandler
from pathlib import Path
import os, webbrowser, threading
root=Path(__file__).resolve().parent
if not (root/'index.html').exists():
    root=root.parent/'build/web'
if not (root/'index.html').exists():
    raise SystemExit('请在解压后的 browser-preview 目录运行此脚本。')
os.chdir(root)
server=ThreadingHTTPServer(('127.0.0.1',0),SimpleHTTPRequestHandler)
url=f'http://127.0.0.1:{server.server_port}/'
print(f'浏览器预览：{url}；关闭窗口或 Ctrl+C 停止。',flush=True)
threading.Timer(0.5,lambda:webbrowser.open(url)).start()
try: server.serve_forever()
except KeyboardInterrupt: pass
finally: server.server_close()
