#!/usr/bin/env python3
"""Render daily default-branch commits from public Foray repositories."""
import json
import os
import time
import urllib.parse
import urllib.request
from collections import Counter
from datetime import date, datetime, timedelta, timezone
from pathlib import Path
from xml.sax.saxutils import escape

ORG = "ZQU-Foray"
BASE = "https://api.github.com"
ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "profile/assets/commit-heatmap.svg"


def get(url):
    headers = {"Accept": "application/vnd.github+json", "User-Agent": "foray-profile-heatmap"}
    token = os.getenv("GH_TOKEN")
    if token:
        headers["Authorization"] = f"Bearer {token}"
    for attempt in range(4):
        try:
            with urllib.request.urlopen(urllib.request.Request(url, headers=headers), timeout=25) as response:
                return json.load(response), response.headers.get("Link", "")
        except Exception:
            if attempt == 3:
                raise
            time.sleep(2 ** attempt)


def pages(url):
    while url:
        data, links = get(url)
        yield from data
        url = next((part.split("<", 1)[1].split(">", 1)[0] for part in links.split(",") if 'rel="next"' in part), None)


def main():
    today = datetime.now(timezone.utc).date()
    start = today - timedelta(days=364)
    since = datetime.combine(start, datetime.min.time(), timezone.utc).isoformat().replace("+00:00", "Z")
    counts = Counter()
    repos = [repo for repo in pages(f"{BASE}/orgs/{ORG}/repos?type=public&per_page=100") if not repo["fork"] and not repo["archived"]]
    for repo in repos:
        url = f"{BASE}/repos/{ORG}/{urllib.parse.quote(repo['name'])}/commits?sha={urllib.parse.quote(repo['default_branch'])}&since={since}&per_page=100"
        try:
            for commit in pages(url):
                stamp = commit["commit"]["committer"]["date"]
                day = date.fromisoformat(stamp[:10])
                if start <= day <= today:
                    counts[day] += 1
        except urllib.error.HTTPError as error:
            if error.code != 409:  # empty repository
                raise
    first = start - timedelta(days=(start.weekday() + 1) % 7)
    weeks = ((today - first).days // 7) + 1
    width = 46 + weeks * 12 + 18
    maximum = max(counts.values(), default=0)
    colors = ["#ebedf0", "#f6c5cf", "#e97591", "#bd244d", "#80001f"]
    lines = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {width} 146" role="img" aria-labelledby="title desc">',
             '<title id="title">Foray 公开仓库提交热力图</title>',
             f'<desc id="desc">截至 {today.isoformat()}，过去 365 天共有 {sum(counts.values())} 次默认分支提交，覆盖 {len(repos)} 个公开非归档仓库。</desc>',
             '<rect width="100%" height="100%" rx="10" fill="#ffffff" stroke="#d0d7de"/>',
             '<text x="18" y="25" fill="#24292f" font-family="Arial,sans-serif" font-size="13" font-weight="bold">Foray · Commit Activity</text>',
             f'<text x="18" y="43" fill="#57606a" font-family="Arial,sans-serif" font-size="10">{sum(counts.values())} commits · past 365 days · public default branches</text>']
    last_month = None
    for week in range(weeks):
        for weekday in range(7):
            day = first + timedelta(days=week * 7 + weekday)
            if day < start or day > today:
                continue
            count = counts[day]
            level = 0 if not count else min(4, max(1, (count * 4 + maximum - 1) // maximum))
            x, y = 38 + week * 12, 57 + weekday * 12
            lines.append(f'<rect x="{x}" y="{y}" width="9" height="9" rx="2" fill="{colors[level]}"><title>{day.isoformat()}: {count} commits</title></rect>')
            if day.day <= 7 and day.month != last_month:
                lines.append(f'<text x="{x}" y="54" fill="#57606a" font-family="Arial,sans-serif" font-size="9">{day:%b}</text>')
                last_month = day.month
    lines.append('</svg>')
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Wrote {OUT}: {sum(counts.values())} commits from {len(repos)} repositories")


if __name__ == "__main__":
    main()
