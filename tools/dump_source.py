#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""导出游戏原文（英文/韩文）与现有译文对照，便于校对和接手翻译。

输出 work/source.csv，可用 Excel / VSCode 打开。
注意：导出的原文只用于本地校对，请勿提交到仓库（.gitignore 已排除 work/）。

用法:
    python tools/dump_source.py --game "D:/SteamLibrary/steamapps/common/INARI Playtest"
"""
import argparse
import csv
import json
import os
import sys

try:
    import UnityPy
except ImportError:
    sys.exit("缺少 UnityPy：请先执行  pip install UnityPy")

TABLES = ["UITable", "ReportTable", "BarkTable", "ItemTable", "TutorialTable", "DialogueTable"]


def read_table(bundle_dir, bundle):
    rows = {}
    env = UnityPy.load(os.path.join(bundle_dir, bundle))
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        tree = obj.read_typetree()
        if "m_TableData" not in tree:
            continue
        name = tree["m_Name"].replace("_ko", "").replace("_en", "")
        rows[name] = {e["m_Id"]: e["m_Localized"] for e in tree["m_TableData"]}
    return rows


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", required=True)
    ap.add_argument("--translations",
                    default=os.path.join(repo_root, "translations", "zh.json"))
    ap.add_argument("--out", default=os.path.join(repo_root, "work", "source.csv"))
    args = ap.parse_args()

    bundle_dir = os.path.join(args.game, "Inari_Data", "StreamingAssets", "aa", "StandaloneWindows64")
    en = read_table(bundle_dir, "localization-string-tables-english(en)_assets_all.bundle")
    ko = read_table(bundle_dir, "localization-string-tables-korean(ko)_assets_all.bundle")

    zh, keys = {}, {}
    if os.path.exists(args.translations):
        for e in json.load(open(args.translations, encoding="utf-8")):
            zh.setdefault(e["table"], {})[e["id"]] = e["zh"]
            keys.setdefault(e["table"], {})[e["id"]] = e.get("key", "")

    os.makedirs(os.path.dirname(args.out), exist_ok=True)
    with open(args.out, "w", encoding="utf-8-sig", newline="") as f:
        w = csv.writer(f)
        w.writerow(["table", "id", "key", "en", "ko", "zh"])
        for table in TABLES:
            ids = list(ko.get(table, {}).keys()) or list(en.get(table, {}).keys())
            for i in ids:
                key = keys.get(table, {}).get(i, "")
                w.writerow([table, i, key, en.get(table, {}).get(i, ""),
                            ko.get(table, {}).get(i, ""), zh.get(table, {}).get(i, "")])
    print("已导出：%s" % os.path.abspath(args.out))


if __name__ == "__main__":
    main()
