#!/usr/bin/env python3
"""Run the Care Finder product page checks with a clean Chrome profile.

In a Python 3.12 virtual environment on a Mac with Google Chrome installed:
    python -m pip install playwright==1.66.1 axe-playwright-python==0.1.10
    python Scripts/check_web.py

The local preview serves only Website under its production URL prefix on loopback.
Use --seed to replay navigation or --live to check the public page after deployment.
Use --push for local UI and accessibility checks without release performance limits.
Budgets apply to the local preview, on a fresh 390x844 touch or 1366x900 desktop page.
Require a usable heading and controls within 2.5 s, a 32 MiB JavaScript heap ceiling
(sampled before and after interaction, excluding native codecs and axe), and a visible
scroll response within 500 ms for both the first and subsequent fast wheel gestures.
Chrome emulation and axe do not replace hardware and screen reader checks.
"""

import argparse
import random
import re
import sys
from contextlib import contextmanager
from functools import partial
from http.server import SimpleHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from tempfile import TemporaryDirectory
from threading import Thread
from time import monotonic

from axe_playwright_python.sync_playwright import Axe
from playwright.sync_api import expect, sync_playwright

SLUG = "kerncarefinder"
SITE = Path(__file__).resolve().parents[1] / "Website"


class Preview(SimpleHTTPRequestHandler):
    def log_message(self, *args):
        pass

    def copyfile(self, source, output):
        try:
            super().copyfile(source, output)
        except (BrokenPipeError, ConnectionResetError):
            pass  # Chrome cancels pending video reads on theme changes.


@contextmanager
def preview(live):
    if live:
        yield f"https://cmgarcia.com/{SLUG}/"
        return
    with TemporaryDirectory() as root:
        (Path(root) / SLUG).symlink_to(SITE, target_is_directory=True)
        handler = partial(Preview, directory=root)
        with ThreadingHTTPServer(("127.0.0.1", 0), handler) as server:
            Thread(target=server.serve_forever, daemon=True).start()
            try:
                yield f"http://127.0.0.1:{server.server_port}/{SLUG}/"
            finally:
                server.shutdown()


def audit(page):
    report = Axe().run(page, options={
        "runOnly": {"type": "tag", "values": [
            "wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"
        ]},
        "resultTypes": ["violations"],
    })
    if report.violations_count:
        raise AssertionError(report.generate_report())


def check_copy(page):
    # The public name changed. Existing bookmarks and repository links still use the original slug.
    brand = page.locator("header .brand")
    expect(brand).to_have_accessible_name("Care Finder")
    expect(brand).to_have_attribute("href", f"/{SLUG}/")
    expect(page.locator("footer")).to_contain_text("Care Finder · Kern County")
    expect(page).to_have_title(re.compile(r"^Care Finder — .+Kern County$"))
    for selector in ('meta[name="application-name"]', 'meta[property="og:site_name"]'):
        expect(page.locator(selector)).to_have_attribute("content", "Care Finder")
    canonical = f"https://cmgarcia.com/{SLUG}"
    expect(page.locator('link[rel="canonical"]')).to_have_attribute("href", canonical)
    expect(page.locator('meta[property="og:url"]')).to_have_attribute("content", canonical)
    expect(page.locator('meta[property="og:title"]')).to_have_attribute("content", page.title())
    expect(page.locator('meta[property="og:image:alt"]')).to_have_attribute("content", "Care Finder app icon")
    description = page.locator('meta[name="description"]').get_attribute("content")
    assert description and "Care Finder" in description and "offline" in description
    expect(page.locator('meta[property="og:description"]')).to_have_attribute("content", description)
    expect(page.locator(".nav-github")).to_have_accessible_name(re.compile(r"GitHub, Care Finder\b"))
    expect(page.locator(".hero .iphone-frame")).to_have_accessible_name("Care Finder iPhone preview")
    expect(page.locator("#hero-demo")).to_have_attribute("aria-label", re.compile("^Care Finder demo"))
    expect(page.get_by_role("tablist")).to_have_accessible_name("Care Finder screens")
    # Include text that only appears in a link preview or after a tour step is selected.
    copy = page.locator("body").inner_text()
    labels = page.locator("[alt], [data-alt], [aria-label], meta[content]").evaluate_all("""nodes =>
        nodes.flatMap(node => ['alt', 'data-alt', 'aria-label', 'content'].map(key => node.getAttribute(key) || ''))
    """)
    previous_name = re.compile(r"\bkern\s+care\s+finder\b", re.I)
    for text in [copy, *labels]:
        assert not previous_name.search(text), "Previous app name in " + text[:150]
    expect(page.get_by_role("heading", level=1)).to_contain_text("Kern County")
    expect(page.get_by_role("link", name="How it works")).to_have_attribute("href", "#tour")
    expect(page.locator("#tour-list")).to_contain_text("Youth")
    expect(page.locator("#tour-detail")).to_contain_text("Clarvida Wasco Children")
    expect(page.locator("#privacy")).to_contain_text("location or searches")


def check_layout(page, scale):
    # Test root text enlargement separately from phone viewport emulation.
    page.evaluate("scale => document.documentElement.style.fontSize = scale", scale)
    issues = page.evaluate("""width => {
        const issues = [];
        const doc = document.documentElement;
        if (doc.scrollWidth > width + 1) issues.push('page width ' + doc.scrollWidth);
        for (const e of document.querySelectorAll('h1,h2,h3,p,button,a,li,small,strong')) {
            const r = e.getBoundingClientRect();
            if (!r.width || !r.height) continue;
            if (r.left < -1 || r.right > width + 1 ||
                (e.clientWidth && e.scrollWidth > e.clientWidth + 2) ||
                (getComputedStyle(e).overflowY !== "visible" &&
                 e.clientHeight && e.scrollHeight > e.clientHeight + 2)) {
                issues.push(e.tagName + ' ' + e.innerText.trim().slice(0,55));
            }
        }
        return issues;
    }""", page.viewport_size["width"])
    if issues:
        raise AssertionError(f"Overflow at {scale} text: {issues}")


def scroll_latency(page):
    # Measure input to the next frame after a real viewport change.
    elapsed = []
    for delta in (1750, -1750, 1750, -1750):
        before = page.evaluate("scrollY")
        start = monotonic()
        page.mouse.wheel(0, delta)
        page.wait_for_function("y => Math.abs(scrollY-y) > 100", arg=before)
        page.evaluate("new Promise(resolve => requestAnimationFrame(() => resolve()))")
        elapsed.append(round((monotonic() - start) * 1000, 1))
    return elapsed


def anchors(page, rng):
    links = page.locator('a[href^="#"]')
    targets = links.evaluate_all("links => links.map(link => link.hash)")
    if "#tour" not in targets:
        raise AssertionError("Missing tour link")
    for target in set(targets):
        expect(page.locator(target)).to_have_count(1)
    # Exercise only in-page links, never third-party destinations or phone actions.
    visible = [link for link in links.all() if link.is_visible()]
    assert visible, "No in-page links available"
    rng.shuffle(visible)
    for link in visible:
        destination = link.get_attribute("href")
        # Let Chrome paint the source position before Enter starts a new scroll.
        # Seed 20261224 visits both #crisis links in succession on desktop.
        link.evaluate("""async a => {
            a.scrollIntoView({behavior: "instant", block: "center"});
            a.focus({preventScroll: true});
            await new Promise(done => requestAnimationFrame(() => requestAnimationFrame(done)));
        }""")
        expect(link).to_be_focused()
        page.keyboard.press("Enter")
        page.wait_for_function("""hash => {
            if (location.hash !== hash) return false;
            const doc = document.documentElement;
            const padding = parseFloat(getComputedStyle(doc).scrollPaddingTop) || 0;
            const top = document.querySelector(hash).getBoundingClientRect().top;
            const atEnd = scrollY + innerHeight >= doc.scrollHeight - 1;
            return Math.abs(top - padding) <= 1 || (atEnd && top >= padding && top < innerHeight);
        }""", arg=destination)
        expect(page.locator(destination)).to_be_in_viewport()


def playing(page, movie, name):
    expect(movie).to_be_in_viewport()
    page.wait_for_function("""({video, name}) =>
        video.currentSrc.endsWith('/' + name) && video.videoWidth > 0 &&
        video.muted && video.loop && !video.paused && video.currentTime > .05 &&
        video.getVideoPlaybackQuality().totalVideoFrames > 1""",
        arg={"video": movie.element_handle(), "name": name})


def selected(page, tab, theme):
    expect(tab).to_have_attribute("aria-selected", "true")
    expect(page.get_by_role("tab", selected=True)).to_have_count(1)
    expect(page.get_by_role("tabpanel")).to_have_attribute("aria-labelledby", tab.get_attribute("id"))
    expect(tab).to_have_js_property("tabIndex", 0)
    shot = page.locator("#tour-shot")
    filename = tab.get_attribute("data-" + theme)
    assert filename and filename.endswith(f"_{theme}.png")
    expect(shot).to_have_attribute("src", filename)
    expect(shot).to_have_attribute("alt", tab.get_attribute("data-alt"))
    shot.evaluate("img => img.decode()")


def exercise(page, rng, theme, phone):
    toggle = page.locator("#demo-toggle")
    toggle.evaluate("button => button.scrollIntoView({block:'center',behavior:'instant'})")
    expect(page.locator(f"#hero-{theme}-btn")).to_have_attribute("aria-pressed", "true")
    for mode in (theme, "dark" if theme == "light" else "light", theme):
        button = page.locator(f"#hero-{mode}-btn")
        if phone:
            button.tap()
        else:
            button.click()
        expect(button).to_have_attribute("aria-pressed", "true")
        expect(page.locator("#hero-shot")).to_have_attribute("alt", re.compile(r"^Care Finder map\b"))
        selected(page, page.locator("#tour-map"), mode)
        movie = page.locator("#hero-demo")
        playing(page, movie, f"demo-{mode}.mp4")
        expect(toggle).to_have_accessible_name("Pause demo")
        toggle.press("Space")
        expect(toggle).to_have_accessible_name("Play demo")
        expect(movie).to_have_js_property("paused", True)
        toggle.press("Enter")
        playing(page, movie, f"demo-{mode}.mp4")

    tabs = page.get_by_role("tab")
    count = 4
    expect(tabs).to_have_count(count)
    order = list(range(count))
    rng.shuffle(order)
    for index in order:
        tab = tabs.nth(index)
        if phone:
            tab.tap()
        else:
            tab.click()
        selected(page, tab, theme)
    expect(movie).to_have_js_property("paused", True)
    tabs.nth(order[-1]).focus()
    for key, index in (("End", count - 1), ("ArrowRight", 0), ("ArrowLeft", count - 1), ("Home", 0)):
        page.keyboard.press(key)
        expect(tabs.nth(index)).to_be_focused()
        selected(page, tabs.nth(index), theme)

    tour = page.locator("#tour-toggle")
    tour.click()
    expect(tour).to_have_accessible_name("Pause tour")
    selected(page, tabs.nth(1), theme)
    tour.click()
    expect(tour).to_have_accessible_name("Play tour")

    calls = page.locator('a[href^="tel:"]').all()
    assert len(calls) == 3
    for call in calls:
        digits = "".join(char for char in call.inner_text() if char.isdigit())
        assert digits and call.get_attribute("href") == "tel:" + digits


def stills(page, theme):
    still = page.locator("#hero-shot")
    still.scroll_into_view_if_needed()
    still.evaluate("img => img.decode()")
    assert still.evaluate("img => img.naturalWidth > 0 && img.alt.length > 10")
    assert still.get_attribute("src").endswith(f"_{theme}.png")
    expect(still).to_have_accessible_name(re.compile(r"^Care Finder map\b"))
    selected(page, page.locator("#tour-map"), theme)
    expect(page.locator("#demo-toggle")).to_have_accessible_name("Play demo")
    assert page.locator("video").evaluate_all("movies => movies.every(video => video.paused)")
    expect(page.locator("#tour-toggle")).to_have_accessible_name("Play tour")


def run(browser, url, options, width, height, theme):
    phone = width < 700
    rng = random.Random(options.seed)
    page = browser.new_page(viewport={"width": width, "height": height},
                            is_mobile=phone, has_touch=phone, color_scheme=theme)
    page.set_default_timeout(12000 if options.live else 5000)
    errors = []
    page.on("pageerror", lambda error: errors.append(str(error)))
    page.on("response", lambda r: errors.append(f"{r.url} {r.status}") if r.status >= 400 else None)
    cdp = page.context.new_cdp_session(page)
    print(f"{width}x{height} {theme} seed={options.seed}", flush=True)
    page.goto(url, wait_until="domcontentloaded")
    expect(page.get_by_role("heading", level=1)).to_be_visible()
    expect(page.locator('#demo-toggle').first).to_be_visible()
    ready = round(page.evaluate("performance.now()"))
    heap = [cdp.send("Runtime.getHeapUsage")["usedSize"]]
    scrolls = scroll_latency(page)
    check_layout(page, "100%")
    check_copy(page)
    page.keyboard.press("Tab")
    expect(page.locator("a:focus, button:focus")).to_have_count(1)
    anchors(page, rng)
    exercise(page, rng, theme, phone)
    heap.append(cdp.send("Runtime.getHeapUsage")["usedSize"])
    peak = round(max(heap) / (1024 ** 2), 2)
    print(f"Ready {ready}/2500 ms, sampled heap {peak}/32 MiB, "
          f"scrolls {scrolls}/500 ms", flush=True)
    if not options.live and not options.push and (ready > 2500 or peak > 32 or max(scrolls) > 500):
        raise AssertionError("Local performance budget exceeded")
    for logo in page.locator("header img, footer img").all():
        logo.evaluate("img => img.decode()")
    audit(page)
    page.emulate_media(reduced_motion="reduce")
    page.reload(wait_until="domcontentloaded")
    stills(page, theme)
    check_layout(page, "200%")
    audit(page)
    if errors:
        raise AssertionError(errors)
    page.close()


if __name__ == "__main__":
    if not __debug__:
        sys.exit("Run without -O to enable all assertions")
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--seed", type=int, default=20261224)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--live", action="store_true")
    mode.add_argument("--push", action="store_true")
    args = parser.parse_args()
    with preview(args.live) as address, sync_playwright() as api:
        chrome = api.chromium.launch(channel="chrome")
        print(f"Chrome {chrome.version} {address}", flush=True)
        for size in ((390, 844), (1366, 900)):
            for mode in ("light", "dark"):
                run(chrome, address, args, *size, mode)
        chrome.close()
    print("Product page checks passed")
