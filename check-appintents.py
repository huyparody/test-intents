#!/usr/bin/env python3
"""Chan doan vi sao App Intents / Siri Shortcuts khong hien ra.

Doc file metadata ma Xcode sinh o build phase ExtractAppIntentsMetadata:
    YourApp.app/Metadata.appintents/extract.actionsdata

iOS CHI doc file nay. Khong co no thi khong co shortcut nao, va build van
success khong mot warning. Do la ly do van de nay rat kho thay.

Dung:
    python3 check-appintents.py /duong/dan/YourApp.app
    python3 check-appintents.py --find MyAppScheme

Chi dung thu vien chuan cua Python 3, khong can cai gi them.
"""

import glob
import json
import os
import subprocess
import sys

USAGE = __doc__


def load(bundle):
    """Tra ve dict metadata cua mot bundle, hoac None neu khong co."""
    path = os.path.join(bundle, "Metadata.appintents", "extract.actionsdata")
    if not os.path.exists(path):
        return None
    with open(path) as handle:
        return json.load(handle)


def count(data, key):
    value = data.get(key) or []
    return len(value)


def items(data, key):
    """actions/entities/... co the la dict hoac list tuy phien ban Xcode."""
    value = data.get(key) or {}
    return list(value.values()) if isinstance(value, dict) else list(value)


def summarise(bundle, label):
    data = load(bundle)
    if data is None:
        print("[%s] KHONG co Metadata.appintents" % label)
        return None

    print(
        "[%s] actions=%d  entities=%d  enums=%d  queries=%d  autoShortcuts=%d"
        % (
            label,
            count(data, "actions"),
            count(data, "entities"),
            count(data, "enums"),
            count(data, "queries"),
            count(data, "autoShortcuts"),
        )
    )

    shortcuts = data.get("autoShortcuts") or []
    if not shortcuts and count(data, "actions"):
        print("   Co intent nhung KHONG co AppShortcut nao -> xem muc 4.")

    for shortcut in shortcuts:
        print("   -", shortcut.get("actionIdentifier", "?"))
        for phrase in shortcut.get("phraseTemplates") or []:
            key = phrase.get("key", phrase) if isinstance(phrase, dict) else phrase
            warn = "" if "${applicationName}" in str(key) else "   <-- THIEU applicationName!"
            print('       "%s"%s' % (key, warn))
    return data


def find_app(scheme):
    """Tim .app moi nhat trong DerivedData khop voi ten scheme."""
    root = os.path.expanduser("~/Library/Developer/Xcode/DerivedData")
    pattern = os.path.join(root, "%s-*" % scheme, "Build", "Products", "*", "*.app")
    hits = sorted(glob.glob(pattern), key=os.path.getmtime, reverse=True)
    return hits


def main():
    args = sys.argv[1:]
    if not args or args[0] in ("-h", "--help"):
        print(USAGE)
        return 0

    if args[0] == "--find":
        if len(args) < 2:
            print("Thieu ten scheme. Vi du: --find MyApp")
            return 2
        hits = find_app(args[1])
        if not hits:
            print("Khong tim thay .app nao cho scheme '%s' trong DerivedData." % args[1])
            return 1
        for hit in hits:
            print(hit)
        print()
        print("Chon mot duong dan o tren roi chay lai khong kem --find.")
        return 0

    app = args[0].rstrip("/")
    if not os.path.isdir(app):
        print("Khong phai thu muc: %s" % app)
        return 2

    print("App:", app)
    print()
    print("=== 1. Metadata cua app target ===")
    top = summarise(app, "APP")
    if top is None:
        print()
        print("  ExtractAppIntentsMetadata khong chay, hoac khong co intent nao")
        print("  trong source cua app target. Thu clean build truoc khi ket luan:")
        print("    rm -rf ~/Library/Developer/Xcode/DerivedData/<Project>-*")

    print()
    print("=== 2. Framework long trong app ===")
    frameworks = os.path.join(app, "Frameworks")
    found = False
    if os.path.isdir(frameworks):
        for name in sorted(os.listdir(frameworks)):
            if name.endswith(".framework"):
                found = True
                summarise(os.path.join(frameworks, name), name)
    if not found:
        print("(khong co .framework nao -> package duoc link TINH vao binary chinh)")
        print("  => metadata cua package phai nam gop trong muc 1.")

    print()
    print("=== 3. Intent den tu module nao ===")
    if top:
        modules = {}
        for group in ("actions", "entities", "enums", "queries"):
            for item in items(top, group):
                name = (item or {}).get("fullyQualifiedTypeName", "")
                module = name.split(".")[0] if "." in name else "(khong ro)"
                modules[module] = modules.get(module, 0) + 1
        for module, total in sorted(modules.items()):
            print("  %-34s %d type" % (module, total))
        real = [m for m in modules if m != "(khong ro)"]
        if len(real) <= 1:
            print()
            print("  CHI CO 1 MODULE. Neu intent cua ban nam trong SPM package thi")
            print("  package do KHONG duoc extract -> xem muc 4.")
    else:
        print("  (bo qua, khong co metadata)")

    print()
    print("=== 4. Doc ket qua ===")
    print("""
Khong co Metadata.appintents
    ExtractAppIntentsMetadata khong chay. Kiem tra day la app target that,
    va build lai tu DerivedData sach.

actions > 0 nhung autoShortcuts = 0
    Intents OK, AppShortcutsProvider khong duoc nhan. Nguyen nhan hay gap
    nhat: provider dang nam trong SPM package. Provider PHAI o app target.
    Intents/entities thi o package duoc (nho AppIntentsPackage), nhung
    AppShortcutsProvider thi khong.

Muc 3 chi liet ke module cua app
    Intents trong package khong vao duoc metadata. Kiem tra moi package co
    khai bao AppIntentsPackage, va app target liet ke chung trong
    includedPackages.

Phrase bi danh dau THIEU applicationName
    Phrase do bi loai am tham. Moi phrase bat buoc chua \\(.applicationName).

Tat ca deu dung nhung Siri van khong nhan
    - App phai duoc mo it nhat mot lan sau khi cai.
    - Simulator khong co Siri; kiem tra bang Shortcuts app.
    - Toi da 10 AppShortcut cho ca app, vuot la bi cat.
    - Chi mot AppShortcutsProvider trong toan bo app.
    - Doi phrase ma van thay cai cu: xoa app, clean build, cai lai.
""".strip())
    return 0


if __name__ == "__main__":
    sys.exit(main())
