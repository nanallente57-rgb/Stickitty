# 文字表和程式對不對得上：四種語言都有、{0} 沒漏、程式裡用到的都在表裡、表裡沒有多的、程式裡沒有寫死的中文
import glob, json, os, re, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
W = json.load(open('shared/words.json')); bad = []; used = set()
for k, v in W.items():
    if len(v) != 4 or not all(x.strip() for x in v): bad.append(f'{k}：要有四種語言')
    if len({tuple(re.findall(r'\{\d\}', x)) for x in v}) != 1 : bad.append(f'{k}：{{0}} 對不上')
    if len({x.count('\n') for x in v}) != 1: bad.append(f'{k}：行數不一樣')
    if re.search('[說這個們還點記檔請開關應該號碼體寫]', v[1]): bad.append(f'{k}：簡體裡有正體字')
for f in glob.glob('mac/Sources/*.swift') + glob.glob('windows/*.cs'):
    for n, l in enumerate(open(f), 1):
        used |= set(re.findall(r'\bT\("([\w.]+)"', l)) | set(re.findall(r'/\*T\*/ ?"([\w.]+)"', l)); code = re.sub(r'(^|\s)//.*', '', l)
        for s in re.findall(r'"((?:[^"\\]|\\.)*)"', code):
            if re.search('[一-龥ぁ-ん]', s) and '不翻' not in l: bad.append(f'{f}:{n} 寫死的字：{s}')
used |= {k for k in W if k.startswith(('cat.', 'font.'))}
bad += [f'表裡沒有：{k}' for k in used - set(W) if not k.endswith('.')] + [f'沒用到：{k}' for k in set(W) - used]
print('\n'.join(bad) or f'文字表 {len(W)} 條，四種語言都對得上'); sys.exit(bool(bad))
