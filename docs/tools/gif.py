import sys,json
from PIL import Image
l,out=sys.argv[1:]; f=json.load(open(f'pics/{l}-film.json')); im=[Image.open(f'pics/{a}.png').convert('RGB') for a,_ in f]; W,H=im[0].size
# 一個共用色盤：取幾格拼起來算，避免顏色跳動
k=im[::6]; o=Image.new('RGB',(W,H*len(k)//4+H))
for i,x in enumerate(k): o.paste(x.resize((W//2,H//2)),(i%2*(W//2),i//2*(H//2)))
pal=o.quantize(255,method=Image.Quantize.MEDIANCUT,kmeans=2)
g=[x.quantize(palette=pal,dither=Image.Dither.NONE) for x in im]; t=0; d=[]; e=0
for _,ms in f: t+=ms; x=max(2,round((t-e)/10)); d.append(x*10); e+=x*10
d[-1]+=600
g[0].save(out,save_all=True,append_images=g[1:],duration=d,loop=0,optimize=False,disposal=1)
import os; print(l,len(g),sum(d),os.path.getsize(out)//1024,'KB')
