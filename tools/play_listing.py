r"""Push the 1.1.0 Play listing (text from docs/store/PLAY_STORE.md, icon, feature graphic, 8 phone shots).
Dry run unless --commit. Does not touch any release track.

    python tools/play_listing.py [--commit]
"""
import re
import sys
from pathlib import Path

from google.oauth2 import service_account
from googleapiclient.discovery import build
from googleapiclient.http import MediaFileUpload

KEY = r"C:\Users\PC\Documents\studio-secrets\rhyme-aa29b-e99b011ad7d7.json"
PKG = "com.idealai.silversuite"
ROOT = Path(__file__).resolve().parents[1]
commit = "--commit" in sys.argv
md = (ROOT / "docs/store/PLAY_STORE.md").read_text(encoding="utf-8")
cell = lambda f: re.search(r"^\| " + re.escape(f) + r"[^|]*\| `([^`]+)`", md, re.M).group(1)
title, short = cell("Title"), cell("Short description")
full = re.search(r"^## Full description\s*\n+```[a-z]*\n(.*?)\n```", md, re.S | re.M).group(1).strip()
assert len(title) <= 30 and len(short) <= 80 and len(full) <= 4000, (len(title), len(short), len(full))
shots = sorted((ROOT / "store/screenshots/android").glob("*.png"))
assert len(shots) == 8, shots

creds = service_account.Credentials.from_service_account_file(KEY, scopes=["https://www.googleapis.com/auth/androidpublisher"])
E = build("androidpublisher", "v3", credentials=creds, cache_discovery=False).edits()
eid = E.insert(packageName=PKG, body={}).execute()["id"]
try:
    E.listings().update(packageName=PKG, editId=eid, language="en-US",
                        body={"language": "en-US", "title": title, "shortDescription": short,
                              "fullDescription": full}).execute()
    E.details().update(packageName=PKG, editId=eid, body={
        "defaultLanguage": "en-US", "contactEmail": "support@idealailabs.com",
        "contactWebsite": "https://nalhamzy.github.io/silver-suite/"}).execute()
    for kind in ("icon", "featureGraphic", "phoneScreenshots"):
        E.images().deleteall(packageName=PKG, editId=eid, language="en-US", imageType=kind).execute()
    up = lambda kind, p: E.images().upload(packageName=PKG, editId=eid, language="en-US", imageType=kind,
                                           media_body=MediaFileUpload(str(p), mimetype="image/png")).execute()
    up("icon", ROOT / "store/icon-512.png")
    up("featureGraphic", ROOT / "store/feature-graphic.png")
    for s in shots:
        up("phoneScreenshots", s)
    print("listing:", title, "|", short, "| full", len(full), "| shots", [s.stem for s in shots])
    E.validate(packageName=PKG, editId=eid).execute()
    print("validated")
    if commit:
        E.commit(packageName=PKG, editId=eid).execute()
        print("COMMITTED")
        eid = None
finally:
    if eid:
        E.delete(packageName=PKG, editId=eid).execute()
        print("edit deleted (dry run)")
