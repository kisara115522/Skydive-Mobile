"""Wrap a built PKG and a self-contained copy of the phone guide for Finder."""
import base64
import html
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

root=Path(__file__).resolve().parent.parent
guide=root/"shared"/"guide"


def picture(path, title):
    raw=base64.b64encode(path.read_bytes()).decode("ascii")
    return f'<img loading="lazy" alt="{html.escape(title)}" src="data:image/png;base64,{raw}">'


def page():
    steps=json.loads((guide/"steps.json").read_text())
    parts=['''<!doctype html><html lang="zh-Hans"><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Skydive Mobile · 安装与使用</title>
<style>
*{box-sizing:border-box}html{color-scheme:dark;background:#0b1113;color:#f2f8fa;font:16px/1.65 system-ui}
body{max-width:960px;margin:auto;padding:4vw}header{padding:24px 0 30px}h1{font-size:clamp(30px,5vw,48px);margin:0}
a,b{color:#83f1c6}a{text-underline-offset:4px}nav{display:flex;gap:8px 24px;flex-wrap:wrap}
section{border-top:1px solid #324041;padding:40px 0;display:grid;grid-template-columns:1fr 44%;gap:32px}
h2{font-size:24px;margin:4px 0 18px}p{white-space:pre-line}img{display:block;width:100%;height:auto;border-radius:14px;border:1px solid #344245}
figure{margin:0;display:flex;align-items:center;gap:14px}figure img{width:47%}
@media(max-width:670px){section{display:block}img{margin:20px auto}}
@media print{section{break-inside:avoid}body{color:#14211e}a,b{color:#155f46}}
</style><header><b>Skydive Mobile</b><h1>从安装到第一次对话</h1>
<p>用手机查看 Mac 桌面，按住说话和 Skydive 对话。先打开磁盘映像里的 PKG，再打开「应用程序 → Skydive Mobile」。</p>
<p><a href="https://github.com/kisara115522/Skydive-Mobile/tree/feature/in-app-mac-login">从源码构建</a>　<a href="https://github.com/kisara115522/Skydive-Mobile/releases">安装包更新</a>　<a href="https://tailscale.com/download">安装 Tailscale</a>　<a href="https://login.tailscale.com/admin/dns">DNS 控制台</a></p><nav>''']
    for n,step in enumerate(steps,1):
        parts.append(f'<a href="#s{n}">{n}　{html.escape(step["title"])}</a>')
    parts.append('</nav></header>')
    for n,step in enumerate(steps,1):
        title=step["title"]
        parts.append(f'<section id="s{n}"><div><b>步骤 {n:02}</b><h2>{html.escape(title)}</h2>')
        parts.append('<p>'+html.escape(step["body"])+'</p>')
        for key,name in (("android","Android"),("ios","iPhone")):
            if step.get(key):
                parts.append(f'<p><b>{name}</b>　{html.escape(step[key])}</p>')
        parts.append('</div><div>'+picture(guide/(step["image"]+".png"),title)+'</div></section>')
        if n==4:
            phones=''.join(picture(root/'assets'/(name+'.png'),name) for name in ('android','iphone'))
            parts.append(f'<section><div><h2>手机上的操作入口</h2>左图为 Android，右图为 iPhone。点「图文教程」即可随时查看步骤。</div><figure>{phones}</figure></section>')
        if n==7:
            parts.append(picture(root/'assets'/'landscape.png','横屏时按住说话按钮在底部中央'))
    return ''.join(parts)+'</html>'


def main():
    pkg=Path(sys.argv[1]).resolve(strict=True)
    if pkg.suffix!='.pkg' or not pkg.is_file():
        raise SystemExit("Pass the full installer PKG")
    dmg=pkg.with_suffix(".dmg")
    if dmg.exists():
        raise SystemExit("Destination already exists")
    folder=Path(tempfile.mkdtemp(prefix="image-",dir=pkg.parent))
    shutil.copyfile(pkg,folder/pkg.name)
    guide_file=folder/"安装与使用.html"
    guide_file.write_text(page(),encoding="utf-8")
    subprocess.run(["hdiutil","create","-volname","Skydive Mobile","-format","UDZO",
                    "-srcfolder",str(folder),str(dmg)],check=True)
    subprocess.run(["hdiutil","verify",str(dmg)],check=True)
    print("Guide",guide_file)
    print("Disk image",dmg)


if __name__=="__main__":
    main()
