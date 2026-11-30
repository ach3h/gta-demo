# 渲染 docs/design/gta6/01_vice_city_map_spec.md：在仓库根目录运行 python3 docs/design-notes/render_gta6_01.py
import json,subprocess,re
d=json.load(open('docs/design-notes/vice_city_entities.json'))
tpl=open('docs/design-notes/gta6_01_template.md').read()
asc=open('docs/design-notes/vice_city_ascii.txt').read().rstrip('\n')
face={'N':'北','S':'南','E':'东','W':'西'}
def rr(r): return f"x {r[0]}–{r[2]}, y {r[1]}–{r[3]}"
L=["| ID | 字符 | 名称 | 街区 | 占地（闭区间） | 尺寸 | 入口朝向 | 入口 / 交互点 | `building_id` | 关联任务 |","|---|---|---|---|---|---|---|---|---|---|"]
for l in d['landmarks']:
    r=l['rect'];L.append(f"| `{l['id']}` | `{l['char']}` | {l['name']} | {l['district']} | {rr(r)} | {r[2]-r[0]+1}×{r[3]-r[1]+1} | {face[l['door']]} | ({l['entry'][0]}, {l['entry'][1]}) | `{l['building_id']}` | {l['missions']} |")
Z=["| ID | 字符 | 名称 | 范围 | 用途 |","|---|---|---|---|---|"]+[f"| `{z['id']}` | `{z['char']}` | {z['name']} | {rr(z['rect'])} | {z['use']} |" for z in d['zones']]
P=["| ID | 坐标 | 说明 |","|---|---|---|"]+[f"| `{p['id']}` | ({p['xy'][0]}, {p['xy'][1]}) | {p['desc']} |" for p in d['points']]
RD=[f"| `{r['id']}` | {r['name']} | {rr(r['rect'])} | {'东西' if r['axis']=='EW' else '南北'} | {'护栏 1 + 桥面 4 + 护栏 1（桥面 x 44–54，x 43/55 为引桥口）' if r['id'].startswith('CW') else '人行道 1 + 车道 4 + 人行道 1'} |" for r in d['roads']]
LG=[f"| `{k}` | {v['desc']} | `{v['intgrid']}` | {v['value']} | {v['compat_value']} |" for k,v in d['legend'].items()]
cs=d['containers']; C=[]
for i in range(0,8,2):
    a,b=cs[i],cs[i+1]; C.append(f"| {a['id']} | x {a['rect'][0]}–{a['rect'][2]}, y {a['rect'][1]} | {b['id']} | x {b['rect'][0]}–{b['rect'][2]}, y {b['rect'][1]} |")
out=subprocess.run(['python3','docs/design-notes/gen_vice_city_map.py','--check','--routes'],capture_output=True,text=True).stdout
checks=[l.strip()[5:] for l in out.splitlines() if l.strip().startswith('[OK]')]
CK=[f"| {i+1} | {c} | ✅ |" for i,c in enumerate(checks)]
routes=[]
for l in out.splitlines():
    m=re.match(r'\s+(.+?)\s+(\d+) tiles ≈ (\d+) px',l)
    if m:
        n,t,p=m.group(1),int(m.group(2)),int(m.group(3)); routes.append(f"| {n} | {t} | {p} | {p/260:.1f} s | {p/160:.1f} s |")
for k,v in {'ASCII':asc,'LANDMARKS':"\n".join(L),'ZONES':"\n".join(Z),'POINTS':"\n".join(P),'ROADS':"\n".join(RD),'LEGEND':"\n".join(LG),'CONTAINERS':"\n".join(C),'CHECKS':"\n".join(CK),'ROUTES':"\n".join(routes)}.items():
    tpl=tpl.replace('{{'+k+'}}',v)
assert '{{' not in tpl
open('docs/design/gta6/01_vice_city_map_spec.md','w').write(tpl)
print('rendered',len(tpl),len(checks),len(routes))
