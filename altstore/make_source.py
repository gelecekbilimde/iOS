#!/usr/bin/env python3
"""AltStore Classic kaynak dosyasını (source.json) üretir; eski sürümleri korur, yenisini başa ekler.

Kullanım: make_source.py eski.json yeni.json
Ortam: TAG, VERSION, BUILD, BUNDLE, SIZE, NOTES, GITHUB_REPOSITORY
"""
import datetime
import json
import os
import sys

REPO = os.environ.get("GITHUB_REPOSITORY", "gelecekbilimde/iOS")
RAW = f"https://raw.githubusercontent.com/{REPO}/main"


def main(old_path: str, new_path: str) -> None:
    try:
        with open(old_path, encoding="utf-8") as f:
            old = json.load(f)
    except (OSError, ValueError):
        old = {}
    old_versions = []
    for app in old.get("apps", []):
        old_versions = app.get("versions", [])

    tag = os.environ.get("TAG", "")
    download = os.environ.get("DOWNLOAD_URL") or f"https://github.com/{REPO}/releases/download/{tag}/GelecekBilimde-AltStore.ipa"
    version = {
        "version": os.environ["VERSION"],
        "buildVersion": os.environ.get("BUILD", "1"),
        "date": datetime.datetime.now(datetime.timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
        "localizedDescription": (os.environ.get("NOTES") or "Yenilikler için GitHub sürüm notlarına bakın.").strip()[:2000],
        "downloadURL": download,
        "size": int(os.environ.get("SIZE", "0")),
        "minOSVersion": "16.0",
    }
    key = lambda v: (v.get("version"), v.get("buildVersion"))
    versions = [version] + [v for v in old_versions if key(v) != key(version) and "altstore-builds" not in v.get("downloadURL", "")][:9]

    source = {
        "name": "Gelecek Bilimde",
        "identifier": "net.gelecekbilimde.altstore",
        "subtitle": "Gelecek Bilimde'nin iOS uygulaması",
        "description": "Gelecek Bilimde'nin özgür (GPL-3.0-or-later) iOS uygulaması. AltStore sürümünde YouTube ses kipi de var.",
        "iconURL": f"{RAW}/GelecekBilimdeApp/Assets.xcassets/AppIcon.appiconset/gelecekBilimdeAppIcon.png",
        "website": f"https://github.com/{REPO}",
        "tintColor": "#00B73B",
        "apps": [
            {
                "name": "Gelecek Bilimde",
                "bundleIdentifier": os.environ.get("BUNDLE", "com.gelecekbilimde.GelecekBilimde"),
                "developerName": "Gelecek Bilimde",
                "subtitle": "Bilim makaleleri, akış, videolar ve podcast",
                "localizedDescription": (
                    "Gelecek Bilimde makaleleri, bilim akışı (haberler, dergiler, arXiv, DergiPark), YouTube videoları "
                    "ve podcast tek uygulamada. Sana göre sıralama, Zotero içe ve dışa aktarma, yeni yayın bildirimleri. "
                    "AltStore sürümünde YouTube videolarını ekran kapalıyken dinleyebileceğin ses kipi de var."
                ),
                "iconURL": f"{RAW}/GelecekBilimdeApp/Assets.xcassets/AppIcon.appiconset/gelecekBilimdeAppIcon.png",
                "tintColor": "#00B73B",
                "category": "education",
                "versions": versions,
                "appPermissions": {"entitlements": [], "privacy": {}},
            }
        ],
        "news": [],
    }
    with open(new_path, "w", encoding="utf-8") as f:
        json.dump(source, f, ensure_ascii=False, indent=2)
        f.write("\n")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
