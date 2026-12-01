#!/usr/bin/env bash
# 原创 IP 去敏 · 敏感词清零验收（docs/design/gta6/06_original_ip_rename.md §7.3）
# 用法：bash docs/design-notes/ip_rename_scan.sh [game_dir]      退出码 0 = 零残留（PASS）
# 只扫“玩家可见 + 随包发布”的文本。内部 ID（小写 key，如 gta6_m1 / jason / LM_RAUL / vcpd_corrupt /
# 实体类型 AmmuNation / 常量 SRC_VICE）按 06 §0 原则保留，正则已刻意避开它们（大小写敏感）。
set -u
G="${1:-/workspace/gta-demo/game}"
export P='GTA|Grand Theft|Rockstar|Take-Two|\bVice\b|Leonida|Jason|Lucia|Raul|M[ée]ndez|VCPD|VCIA|Fleeca|Ammu-|Sinfrontera|Jack of Hearts|Ocean Beach|Y Hotel|Waxman|Rialto|Venture|Auto World|Quick Spray|Pay.?n.?Spray|Phoenix|Scoop|Salton|Harbor West|Stockyard|Crosstown|Tequesta|Rockridge|Balsero|Washington Beach|Bayside|Little Cuba|Port VC|Big House|Boobie|Dre.?Quan|Brian|Randy|Karim|Nicole|Felipe|Valentina|Andrea|Yasmani|Kozlov|Heder|Hampton|Bautista|Caminos|Duval|Polilla|Only Raw|Schafter|罪城|快喷|WASTED|BUSTED'
hits=0
echo "== [A] project.godot / export_presets.cfg / icon.svg（全文，含应用名、描述与图标文字） =="
rg -n --pcre2 "$P" "$G/project.godot" "$G/export_presets.cfg" "$G/icon.svg" && hits=1
echo "== [B] 脚本与场景中的字符串字面量（跳过 # 注释行） =="
rg -n --pcre2 "^(?!\s*#).*\"[^\"]*(?:$P)[^\"]*\"" "$G/scripts" "$G/scenes" && hits=1
echo "== [C] 对外文件名 / 存档路径（大小写不敏感，跳过注释） =="
rg -n -i --pcre2 '^(?!\s*[;#]).*(config/name=.*(gta|vice)|config/description=.*(gta|vice)|export_path=.*gta|user://gta|gta_ui_font|gta_gba)' "$G/project.godot" "$G/export_presets.cfg" "$G/scripts" && hits=1
echo "== [D] 全部随包 JSON / LDtk 的字符串值（先解码 \\uXXXX 再匹配，key 不查） =="
python3 - "$G" <<'PY' || hits=1
import json, os, re, sys
g = sys.argv[1]; pat = re.compile(os.environ["P"]); bad = 0
files = []
for d in ("data", "levels", "assets"):
    for root, _, fs in os.walk(os.path.join(g, d)):
        files += [os.path.join(root, f) for f in fs if f.endswith((".json", ".ldtk", ".ldtkl"))]
def walk(o, p, f):
    global bad
    if isinstance(o, dict):
        for k, v in o.items(): walk(v, f"{p}.{k}", f)
    elif isinstance(o, list):
        for i, v in enumerate(o): walk(v, f"{p}[{i}]", f)
    elif isinstance(o, str) and pat.search(o):
        bad += 1; print(f"{os.path.relpath(f, g)}:{p} = {o}")
for f in sorted(files):
    walk(json.load(open(f, encoding="utf-8")), "", f)
print(f"[D] {len(files)} files, {bad} hits")
sys.exit(1 if bad else 0)
PY
if [ $hits -eq 0 ]; then echo "PASS: 玩家可见 / 随包文本 0 残留"; else echo "FAIL: 仍有残留（见上）"; fi
exit $hits
