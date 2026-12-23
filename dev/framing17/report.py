"""Self-contained comparison of the native renders. No network or page server required."""
import json,base64
from pathlib import Path
dest=Path(__file__).resolve().parents[2]/'artifacts/v17/framing'
data=json.loads((dest/'measurements.json').read_text(encoding='utf8'))
assert len(data)==21
for row in data:
    row["img"]="data:image/png;base64,"+base64.b64encode((dest/row['file']).read_bytes()).decode()
html="""<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>苍穹突击 · 网页飞行视角对照</title>
<style>
*{box-sizing:border-box}body{margin:0;background:#091021;color:#eff4ff;font:15px/1.55 system-ui,"Microsoft YaHei",sans-serif}main{margin:auto;width:min(1280px,94vw);padding:24px 0 32px}header,nav,.line{display:flex;align-items:center;gap:10px;flex-wrap:wrap}header{justify-content:space-between;margin-bottom:18px}
h1{font-size:clamp(21px,3vw,29px);margin:0;color:#ffefd4}small{font:bold 12px monospace;letter-spacing:2px;color:#84e3d6}nav{gap:4px}button{color:#c2d3ee;border:1px solid #374865;background:#152440;cursor:pointer;font:inherit;padding:8px 16px;border-radius:5px;touch-action:manipulation}button:hover{border-color:#78e3cd}button:focus-visible{outline:3px solid #fff4c2}button[aria-pressed=true]{background:#80e5d0;border-color:#80e5d0;color:#0c2130;font-weight:bold}nav button[aria-pressed=true],#hold.active{background:#ffb05c;border-color:#ffb05c;color:#081022}#hold{margin-left:auto;user-select:none;touch-action:none;-webkit-touch-callout:none}
figure{position:relative;margin:14px 0 10px}img{width:100%;display:block;image-rendering:pixelated}
.metrics{display:flex;align-items:center;gap:8px 30px;flex-wrap:wrap;color:#acc0dc;margin:10px 0;font-size:14px}.metrics b{font-size:18px;color:#84e3d6;margin-left:7px;font-variant-numeric:tabular-nums}.metrics strong{margin-right:auto;color:#ffbd73}footer{color:#95aac6;border-top:1px solid #354866;margin-top:14px;padding-top:12px;font-size:13px}a{color:#8cded5}details{margin-top:12px}summary{cursor:pointer;color:#91ead9}details img{margin-top:10px}p{margin:6px 0}
@media(max-width:760px){main{padding-top:12px}.line{gap:4px}button{font-size:13px;padding:7px 10px}.metrics{gap:5px 15px;font-size:12px}.metrics strong{width:100%}.metrics b{font-size:15px}#hold{margin:0}footer{font-size:12px}}
</style>
<main><header><div><small>SKY ASSAULT　 /　 1.7</small><h1>网页飞行视角对照</h1></div><nav aria-label="飞行状态" id="poses"></nav></header>
<div class="line" id="angles"><button id="hold">按住看原版</button></div>
<figure><img id="shot" width="1280" height="720" style="height:auto" alt="飞行追击视角"></figure>
<div class="metrics" id="stats" aria-live="polite"></div>
<footer><p>选一个飞行动作，再切换镜头。按住空格键或「按住看原版」可在同一位置比较。建议先对照「只拉远」和「拉远并下移」。</p>
<p>使用同一关、同一时刻和原有像素模型在Godot中渲染。各档保持该动作的视野角度，模拟1280×720网页画布。翼展按机体可见像素的水平宽度统计，排除尾焰和外描边。垂直间距从准星中心量到机体最高点，不代表整个目标区的净空。</p>
<details><summary>如果只把画面拓宽到20∶9，会有什么变化？</summary>
<p>同一高度下，两侧能看到更多地形，但飞机仍宽248像素。下图是1600×720的平飞模拟，翼展占宽从19.4%降到15.5%。在普通16∶9屏幕上强行使用这种比例会在上下留空。</p><img id="wide" alt="宽屏模拟"></details>
</footer></main>
<script>
const data=__DATA__
const el=id=>document.getElementById(id)
const modes=['当前视角','轻微拉远','只拉远','拉远并下移 · 推荐','更远视角']
const names=['平飞追击','右转倾斜','加力','减速']
const keys=['chase','turn','boost','brake']
let mode=3,pose=0,holding=false
const rows=keys.map(k=>[0,1,2,3,4].map(i=>data.find(d=>d.case===(i===3?k+'_lower':k)&&d.scale===[1.21,1.34,1.42,1.42,1.58][i])))
const fmt=x=>(Math.round(x*10)/10).toFixed(1)
function draw(){
 const i=holding?0:mode,r=rows[pose][i]
 el('shot').src=r.img
 el('shot').alt=names[pose]+' · '+modes[i]
 el('stats').innerHTML='<strong>'+names[pose]+'　/　'+modes[i]+'</strong><span>机体宽度<b>'+r.body_w+' px</b></span><span>占画面宽度<b>'+fmt(r.wing_pct)+'%</b></span><span>准星到机体的垂直间距<b>'+Math.round(r.sky_gap)+' px</b></span>'
 document.querySelectorAll('#poses button').forEach((b,j)=>b.setAttribute('aria-pressed',pose===j))
 document.querySelectorAll('#angles .option').forEach((b,j)=>b.setAttribute('aria-pressed',i===j))
 el('hold').classList.toggle('active',holding)
}
function addButtons(list,container,fn){
 list.forEach((v,i)=>{const b=document.createElement('button');b.textContent=v;b.className='option';b.onclick=()=>{fn(i);draw()};el(container).insertBefore(b,container==='angles'?el('hold'):null)})
}
addButtons(names,'poses',n=>pose=n)
addButtons(modes,'angles',n=>mode=n)
const btn=el('hold')
function hold(x){if(holding!==x){holding=x;draw()}}
btn.onpointerdown=e=>{btn.setPointerCapture(e.pointerId);hold(true)}
btn.onpointerup=btn.onlostpointercapture=btn.onpointercancel=()=>hold(false)
window.onkeydown=e=>{if(e.code==='Space'){e.preventDefault();hold(true)}}
window.onkeyup=e=>{if(e.code==='Space')hold(false)}
window.onblur=()=>hold(false)
el('wide').src=data.find(d=>d.case==='wide').img
draw()
</script></html>"""
(dest/'网页视角对照.html').write_text(html.replace('__DATA__',json.dumps(data,ensure_ascii=False)),encoding='utf8')
