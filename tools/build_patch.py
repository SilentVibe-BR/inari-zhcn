#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""从本机游戏文件生成中文补丁到 build/ 目录（不修改游戏本体）。

用法:
    python tools/build_patch.py --game "D:/SteamLibrary/steamapps/common/INARI Playtest"

依赖:
    pip install UnityPy
"""
import argparse
import json
import os
import shutil
import struct
import sys

try:
    import UnityPy
except ImportError:
    sys.exit("缺少 UnityPy：请先执行  pip install UnityPy")

STRINGS_BUNDLE = "localization-string-tables-korean(ko)_assets_all.bundle"
LOCALES_BUNDLE = "localization-locales_assets_all.bundle"
ASSETS_BUNDLE = "localization-assets-korean(ko)_assets_all.bundle"
TARGET_BUNDLES = [LOCALES_BUNDLE, STRINGS_BUNDLE, ASSETS_BUNDLE]
LOCALE_DISPLAY_NAME = "简体中文"


def load_translations(path):
    with open(path, encoding="utf-8") as f:
        data = json.load(f)
    by_table = {}
    for e in data:
        by_table.setdefault(e["table"], {})[e["id"]] = e["zh"]
    return by_table


def patch_string_tables(game, out, zh):
    src = os.path.join(game, STRINGS_BUNDLE)
    env = UnityPy.load(src)
    n = 0
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        tree = obj.read_typetree()
        table_name = tree["m_Name"].replace("_ko", "")
        table = zh.get(table_name, {})
        for entry in tree["m_TableData"]:
            if entry["m_Id"] in table:
                entry["m_Localized"] = table[entry["m_Id"]]
                n += 1
        obj.save_typetree(tree)
    with open(os.path.join(out, STRINGS_BUNDLE), "wb") as f:
        f.write(next(iter(env.files.values())).save(packer="lz4"))
    return n


def patch_locale_name(game, out):
    env = UnityPy.load(os.path.join(game, LOCALES_BUNDLE))
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        tree = obj.read_typetree()
        if tree["m_Name"].startswith("Korean"):
            tree["m_LocaleName"] = LOCALE_DISPLAY_NAME
            obj.save_typetree(tree)
    with open(os.path.join(out, LOCALES_BUNDLE), "wb") as f:
        f.write(next(iter(env.files.values())).save(packer="lz4"))


def patch_font_fallback(game, out):
    """把简繁字形完整的霞鹜文楷挂到其它 TMP 字体的 fallback 列表上。"""
    env = UnityPy.load(os.path.join(game, ASSETS_BUNDLE))
    lxgw = None
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        try:
            tree = obj.read_typetree()
        except Exception:
            continue
        if "m_AtlasPopulationMode" in tree and tree["m_Name"].startswith("LXGWWenKaiKR"):
            lxgw = obj.path_id
    if lxgw is None:
        raise RuntimeError("未找到 LXGWWenKaiKR 字体，游戏版本可能已变更")

    count = 0
    for obj in env.objects:
        if obj.type.name != "MonoBehaviour":
            continue
        try:
            tree = obj.read_typetree()
        except Exception:
            continue
        if "m_AtlasPopulationMode" not in tree or obj.path_id == lxgw:
            continue
        lst = tree.get("m_FallbackFontAssetTable") or []
        if lxgw not in [x["m_PathID"] for x in lst]:
            lst.append({"m_FileID": 0, "m_PathID": lxgw})
            tree["m_FallbackFontAssetTable"] = lst
            obj.save_typetree(tree)
            count += 1
    with open(os.path.join(out, ASSETS_BUNDLE), "wb") as f:
        f.write(next(iter(env.files.values())).save(packer="lz4"))
    return count


def patch_catalog(game, out, aa_dir):
    """Addressables 会校验 bundle 的 CRC。改写后的 bundle 无法复现原 CRC，
    因此把对应条目的 CRC 置 0（跳过校验），并同步写入新的文件大小。"""
    data = bytearray(open(os.path.join(aa_dir, "catalog.bin"), "rb").read())
    for name in TARGET_BUNDLES:
        old_size = os.path.getsize(os.path.join(aa_dir, "StandaloneWindows64", name))
        new_size = os.path.getsize(os.path.join(out, name))
        pos = data.find(struct.pack("<I", old_size))
        if pos <= 0:
            raise RuntimeError("catalog 中找不到 %s 的大小字段" % name)
        data[pos - 4:pos] = struct.pack("<I", 0)
        data[pos:pos + 4] = struct.pack("<I", new_size)
    with open(os.path.join(out, "catalog.bin"), "wb") as f:
        f.write(bytes(data))


def main():
    repo_root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    ap = argparse.ArgumentParser()
    ap.add_argument("--game", required=True, help="游戏根目录（含 Inari.exe）")
    ap.add_argument("--out", default=os.path.join(repo_root, "build"), help="输出目录")
    ap.add_argument("--translations",
                    default=os.path.join(repo_root, "translations", "zh.json"))
    args = ap.parse_args()

    aa_dir = os.path.join(args.game, "Inari_Data", "StreamingAssets", "aa")
    sub_dir = os.path.join(aa_dir, "StandaloneWindows64")
    if not os.path.isdir(sub_dir):
        sys.exit("目录不正确：%s" % aa_dir)

    os.makedirs(args.out, exist_ok=True)
    zh = load_translations(args.translations)

    n = patch_string_tables(sub_dir, args.out, zh)
    print("已写入字符串表条目：%d" % n)
    patch_locale_name(sub_dir, args.out)
    print("语言名称已改为：%s" % LOCALE_DISPLAY_NAME)
    print("字体 fallback 已挂载：%d 个字体" % patch_font_fallback(sub_dir, args.out))
    patch_catalog(args.game, args.out, aa_dir)
    print("catalog.bin 已重写（CRC 置 0）")
    print("\n输出目录：%s" % os.path.abspath(args.out))


if __name__ == "__main__":
    main()
