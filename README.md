# INARI: The Seven Daughters 简体中文补丁

Steam 游戏 [INARI: The Seven Daughters](https://store.steampowered.com/app/5573140/)（AppID 5573140）的非官方简体中文汉化。游戏本身只内置英文和韩文，本补丁把全部 967 条文本译成简体中文。

> 仓库只包含**译文文本与构建脚本**，不包含任何游戏资源。补丁文件由脚本从你自己已购买的游戏文件中生成。

## 特性

- 覆盖主菜单、设置、操作提示、UI、物品、教程、文献、角色对白、旁白、章节标题、说话人名字，共 **967 条**
- 保留游戏原有的逐字显示、抖动、闪光、变色、震屏等富文本标签，演出效果与原版一致
- 术语与人名统一（见文末对照表），对白按场景语气处理，不是逐词直译
- 三种难度、存档界面、区域名全部本地化
- 附带卸载脚本，随时可还原

## 前置条件

- 正版游戏（Playtest 分支，Unity 6000.3.9f1 构建）
- Python 3.9+ 与 `pip install UnityPy`
- 补丁为 Windows 版制作，脚本本身跨平台，macOS / Linux 只需把路径换成对应位置

## 使用步骤

1. 完全退出游戏。

2. 安装依赖：

   ```bash
   pip install UnityPy
   ```

3. 生成补丁文件（不会修改游戏本体）：

   ```bash
   python tools/build_patch.py --game "E:\SteamLibrary\steamapps\common\INARI Playtest"
   ```

   输出在 `build/`：三个 bundle 和一个改过的 `catalog.bin`。

4. 安装：

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\install.ps1
   ```

   脚本会自己从 Steam 注册表和 `libraryfolders.vdf` 里找游戏目录，找不到才问你；也可以直接指定：

   ```powershell
   powershell -ExecutionPolicy Bypass -File tools\install.ps1 -Game "E:\SteamLibrary\steamapps\common\INARI Playtest"
   ```

   安装前会把原文件备份到 `backup/`，装完对 4 个文件逐个做 SHA256 校验；如果发现游戏文件不是原版（装过别的补丁、或游戏更新过），会先给出提示再让你确认。

5. 启动游戏，主菜单点 **语言** 切到 **简体中文**。

   语言项是循环切换的，多点几下即可在 英文 / 简体中文 之间切换。

6. 卸载：`powershell -ExecutionPolicy Bypass -File tools\uninstall.ps1`（同样认 `-Game`）

脚本存为 UTF-8 with BOM，Windows PowerShell 5.1 和 PowerShell 7 都能直接跑，不需要改执行策略以外的设置。游戏装在 `Program Files` 下时，复制会失败并提示以管理员身份运行。

## 实现原理

游戏使用 Unity Localization + Addressables，资源都在
`Inari_Data\StreamingAssets\aa\StandaloneWindows64\` 下的 bundle 里：

| bundle | 内容 |
| --- | --- |
| `localization-locales_assets_all.bundle` | 两个 Locale 资产：English(1)、Korean(0) |
| `localization-string-tables-korean(ko)_...` | 六张 StringTable |
| `localization-assets-korean(ko)_...` | TMP 字体资源 |

三个关键点：

1. **顶替韩文语言槽。** 新增独立 locale 需要重建 Addressables catalog，不可行；因此把韩文表的内容整体替换为中文、把 Locale 的 `m_LocaleName` 改成「简体中文」。语言列表里看到的「简体中文」实际占用的是原韩文槽位——这是刻意的取舍，不是 bug。

2. **字体 fallback。** 包内的 `NotoSerifKR`、`Eulyoo1945` 等字体都被子集化，缺「你 / 这 / 测 / 译 / 简」等简体字；只有 `LXGWWenKaiKR`（霞鹜文楷，27024 字形）覆盖简体。脚本把霞鹜文楷追加进其余 10 个 TMP 字体的 `m_FallbackFontAssetTable`。

3. **关闭 CRC 校验。** Addressables 会对 bundle 做 CRC 校验，改写后的包必然 CRC 不匹配（游戏报 `CRC Mismatch` 并回退英文）。试过 CRC32、JAMCRC、CRC32C、MPEG2、BZIP2 等六种算法都无法复现游戏的计算值，所以直接把 `catalog.bin` 中对应条目的 CRC 字段置 0 跳过校验，并同步写入新的文件大小。

## 目录结构

```
translations/zh.json   译文（table / id / key / zh）
tools/build_patch.py   从游戏文件生成补丁到 build/
tools/dump_source.py   导出 英文/韩文/译文 对照 CSV，便于校对
tools/install.ps1      安装（含备份）
tools/uninstall.ps1    卸载还原
```

## 参与翻译

1. `python tools/dump_source.py --game "<你的游戏目录>"` 导出 `work/source.csv`（已被 `.gitignore` 排除，请勿提交）

   > 请在**未安装本补丁**的游戏上导出。装过补丁后韩文表里已经是中文，`ko` 列会和 `zh` 列重复。
2. 在 `translations/zh.json` 里按 `table` + `id` 补全或修改 `zh`
3. 注意保留所有富文本标签：`<waitfor=x>` `<shake>` `<speed=x>` `<size=x>` `<color=#xxxxxx>` `<br>` `<i>` `{impact s= t=}` `/impact` `{Key:xxx}`
4. 提交 PR，说明改了哪些条目

校对建议：`zh.json` 里同一条目的标签集合应与原文一致（`<i>`、`<bounce>` 之类纯视觉标签可酌情省略，但 `<waitfor>`、`{impact}`、`{Key:}` 必须成对保留）。

## 人名与术语

| 原文 | 译名 | 原文 | 译名 |
| --- | --- | --- | --- |
| Kanae | 卡娜艾 | Aki | 亚纪 |
| Izuna | 饭纲 | Yuki | 雪 |
| Ikane | 伊兼 | Katori | 卡托莉 |
| Yume | 梦 | Tsumugi | 纺 |
| Ubo | 乌博 | Kyoro | 京吕 |
| Saha | 萨哈 | Kamura | 卡姆拉 |
| The Dragon Lord | 龙主 | The Reaper | 处刑者 |
| High Realm | 高天界 | Mortal Realm | 凡界 |
| Crimson Gardens | 绯红花园 | Bronze Citadel | 青铜城塞 |
| Kotosen District | 科托森区 | Crimson Blossoms | 绯红之花 |
| Bundlebug | 缠缠虫 | Kunai | 苦无 |
| Soul Flame | 灵魂之焰 | Soul Shard | 灵魂碎片 |

## 已知问题

- 教程弹窗里内嵌的英文视频（mp4）字幕是硬编码画面，无法翻译
- 极少数开发期占位条目原文即为空，译文也留空
- 游戏更新后 bundle 结构可能变化，`build_patch.py` 会明确报错而不是产出坏包
- Steam「验证游戏文件完整性」会覆盖补丁，重新执行安装脚本即可

## 免责声明

本项目是非官方粉丝汉化，与 1HP STUDIO、Devolver Digital 无关，未获其授权或认可。仓库不含任何游戏美术、音频、字体或原始文本资源；生成的补丁仅供已购买游戏的玩家在本地使用。请勿将生成的 bundle 用于分发或商业用途。若版权方提出异议，仓库将立即停止维护。

## 许可证

- 脚本代码：[MIT](LICENSE)
- 译文文本：[CC BY-NC-SA 4.0](LICENSE-TRANSLATION)
