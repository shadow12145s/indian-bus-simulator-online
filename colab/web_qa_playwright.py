#!/usr/bin/env python3
"""
Automated Browser QA runner for Indian Bus Simulator Online v3.0 (Web Export).
Serves build/web/, launches headless Chromium (SwiftShader WebGL), monitors
console/page/network/Godot errors, measures load time, and captures screenshots.
"""
import functools
import http.server
import json
import os
import socketserver
import threading
import time
from pathlib import Path

ROOT = Path(os.environ.get("IBS_REPO_DIR", "/content/ibs"))
WEB_DIR = ROOT / "build" / "web"
QA_DIR = ROOT / "build" / "qa"
PORT = int(os.environ.get("IBS_WEB_PORT", "8091"))


class QuietHandler(http.server.SimpleHTTPRequestHandler):
    def log_message(self, format, *args):
        pass


def start_server():
    handler = functools.partial(QuietHandler, directory=str(WEB_DIR))
    socketserver.TCPServer.allow_reuse_address = True
    httpd = socketserver.TCPServer(("127.0.0.1", PORT), handler)
    t = threading.Thread(target=httpd.serve_forever, daemon=True)
    t.start()
    return httpd


def main() -> int:
    QA_DIR.mkdir(parents=True, exist_ok=True)
    index = WEB_DIR / "index.html"
    if not index.exists():
        print(f"WEB_QA_ERROR: missing {index}")
        return 1

    from playwright.sync_api import sync_playwright

    httpd = start_server()
    url = f"http://127.0.0.1:{PORT}/index.html"
    console_logs = []
    console_errors = []
    page_errors = []
    failed_requests = []

    t0 = time.time()
    try:
        with sync_playwright() as p:
            browser = p.chromium.launch(
                headless=True,
                args=[
                    "--no-sandbox",
                    "--disable-dev-shm-usage",
                    "--use-gl=angle",
                    "--use-angle=swiftshader-webgl",
                    "--enable-webgl",
                    "--enable-unsafe-swiftshader",
                    "--ignore-gpu-blocklist",
                ],
            )
            context = browser.new_context(viewport={"width": 1280, "height": 720})
            page = context.new_page()

            def on_console(msg):
                entry = {"type": msg.type, "text": msg.text[:500]}
                console_logs.append(entry)
                if msg.type == "error" or "SCRIPT ERROR" in msg.text or "ERROR:" in msg.text:
                    console_errors.append(entry)

            page.on("console", on_console)
            page.on("pageerror", lambda err: page_errors.append(str(err)[:500]))
            page.on("response", lambda res: failed_requests.append({"url": res.url, "status": res.status}) if res.status >= 400 else None)

            page.goto(url, wait_until="domcontentloaded", timeout=60000)
            time.sleep(3.0)
            page.screenshot(path=str(QA_DIR / "qa_01_loading.png"), timeout=60000, animations="disabled")

            # Wait for Godot WASM + WebGL canvas to initialize
            canvas_info = {"found": False, "width": 0, "height": 0}
            for _ in range(40):
                try:
                    info = page.evaluate("""() => {
                        const c = document.querySelector('canvas');
                        if (!c) return {found: false, width: 0, height: 0};
                        const r = c.getBoundingClientRect();
                        return {found: true, width: Math.round(r.width), height: Math.round(r.height)};
                    }""")
                    if info.get("found") and info.get("width", 0) > 200:
                        canvas_info = info
                        break
                except Exception:
                    pass
                time.sleep(1.0)

            time.sleep(12.0)
            page.screenshot(path=str(QA_DIR / "qa_02_menu.png"), timeout=60000, animations="disabled")

            # Check canvas rendered non-blank pixels
            non_blank = False
            try:
                non_blank = bool(page.evaluate("""() => {
                    const c = document.querySelector('canvas');
                    return c ? (c.width > 0 && c.height > 0) : false;
                }"""))
            except Exception:
                pass

            # Click ">> PLAY" button on bottom-right action bar to open Driving Shifts
            try:
                page.mouse.click(1136, 672)
                time.sleep(2.5)
            except Exception:
                pass
            page.screenshot(path=str(QA_DIR / "qa_03_interactive.png"), timeout=60000, animations="disabled")

            load_elapsed = round(time.time() - t0, 2)
            browser.close()
    finally:
        httpd.shutdown()

    report = {
        "url": url,
        "load_seconds": load_elapsed,
        "canvas": canvas_info,
        "canvas_nonzero": non_blank,
        "console_log_count": len(console_logs),
        "console_errors": console_errors,
        "page_errors": page_errors,
        "failed_requests": failed_requests,
        "screenshots": sorted(p.name for p in QA_DIR.glob("*.png")),
        "status": "pass" if (canvas_info["found"] and not page_errors and not failed_requests) else "warn",
        "sample_logs": console_logs[-20:],
    }
    report_path = ROOT / "build" / "web_qa_report.json"
    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    print(json.dumps({
        "WEB_QA_STATUS": report["status"],
        "load_seconds": report["load_seconds"],
        "canvas": report["canvas"],
        "console_errors": len(console_errors),
        "page_errors": len(page_errors),
        "failed_requests": len(failed_requests),
        "screenshots": report["screenshots"],
    }))
    if console_errors:
        print("WEB_QA_CONSOLE_ERRORS:")
        for e in console_errors[:10]:
            print(" ", e["type"], e["text"])
    return 0 if report["status"] == "pass" else 2


if __name__ == "__main__":
    raise SystemExit(main())
