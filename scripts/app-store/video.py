# Header (21:9) and search (3:2) videos, FR and EN, from the raw tour recordings.
# Apple (asset best practices): one clear idea, focal point in the centre, key elements inside
# the safe area, no website URL, no quick cuts, works muted, loops.
# Timeline: title in the safe area -> an iPhone plays the tour (the same order as the
# screenshots) -> "ippi Centrex" -> loop. The search video adds a short caption per screen,
# left of the phone and inside the safe area; the header's safe area is too narrow for it.
import subprocess, os, tempfile
from PIL import Image, ImageDraw, ImageFont, ImageFilter
R=os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
V=os.environ.get("RAW_VIDEOS") or tempfile.mkdtemp()
L=tempfile.mkdtemp()
BLUE=(0,90,146); NAVY=(16,37,66); GREY=(80,96,120)
TEXT={
 'fr':dict(title="Votre téléphone professionnel sur iPhone",
           sub=["Appels, transferts, conférences,","messagerie vocale et annuaire d'entreprise,","où que vous soyez."],
           caps=["Appelez depuis\nvotre poste","Vos appels pro,\npartout","Transfert direct\nou accompagné","Vos appels\nrécents","L'annuaire de\nl'entreprise","Messagerie\nvocale","Renvois\net réglages"]),
 'en':dict(title="Your business phone on iPhone",
           sub=["Calls, transfers, conferencing,","voicemail and company directory,","wherever you are."],
           caps=["Call from\nyour extension","Business calls,\nanywhere","Blind or\nattended transfer","Recent\ncalls","Your company\ndirectory","Voicemail","Forwarding\nand settings"]),
}
# Raw tour (same order as the screenshots): keypad from 2 s, call 5-8, transfer sheet 8-11.3,
# sheet closing 11.3-11.9 (cut), Recents 11.9-14.25, Contacts -16.75, Voicemail -19.25, Settings -20.8.
SEG=[(2.2,11.3),(11.9,20.8)]; START=3.4
def out_t(raw): return START+(raw-SEG[0][0]) if raw<=SEG[0][1] else START+(SEG[0][1]-SEG[0][0])+(raw-SEG[1][0])
END=out_t(SEG[1][1])          # the tour stops playing
T=round(END+3.2,1)            # the phone leaves, "ippi Centrex", then the loop starts again
SCREENS=[2.2,5.0,8.0,11.9,14.25,16.75,19.25,20.8]
CAPT=[(max(out_t(a),START+0.8),out_t(b)) for a,b in zip(SCREENS,SCREENS[1:])]
CAPT[-1]=(CAPT[-1][0],END-0.3)
# name: (W, H, safe area from Apple's creative assets specifications, captions)
FORMATS={'header-3840x1646':(3840,1646,(1097,493,2743,1154),False),
         'search-3840x2560':(3840,2560,(836,765,3004,1795),True)}

# Plus Jakarta Sans, the font of www.ippi.com (variable font, weight axis 200-800)
JAKARTA=os.path.join(os.path.dirname(os.path.abspath(__file__)),"fonts","PlusJakartaSans-latin.woff2")
WEIGHTS={'Regular':400,'Medium':500,'Semibold':600,'Bold':700}
def font(size, weight):
    f=ImageFont.truetype(JAKARTA, size); f.set_variation_by_axes([WEIGHTS[weight]]); return f
# Logo artwork (logo@3x.png, 648x396): baseline of "ippi" (bottom of the i stems) and top of its
# lowercase letters. "Centrex" sits on that baseline with the same x-height, so the descender
# of the p hangs below the line instead of lifting the logo.
LOGO_BASELINE=268/396
LOGO_XHEIGHT=(268-115)/396
def brand_font(logo_h):
    probe=font(1000,'Semibold'); bb=probe.getbbox("x",anchor='ls')
    return font(max(1,round(1000*LOGO_XHEIGHT*logo_h/-bb[1])),'Semibold')
def measure(lines, f, spacing=0, align='left'):
    bb=ImageDraw.Draw(Image.new('RGBA',(1,1))).multiline_textbbox((0,0),lines,font=f,spacing=spacing,align=align)
    return [int(round(v)) for v in bb]
def text_png(path, lines, f, fill, align='center', spacing=0, bar=None):
    bb=measure(lines,f,spacing,align); pad=int(int(f.size)*0.3); top=0
    w=bb[2]-bb[0]+2*pad; h=bb[3]-bb[1]+2*pad
    if bar: top=bar[1]*3; h+=top
    im=Image.new('RGBA',(w,h),fill+(0,)); d=ImageDraw.Draw(im)
    if bar:
        bx=w-pad-bar[0] if align=='right' else pad
        d.rounded_rectangle((bx,pad//2,bx+bar[0],pad//2+bar[1]),radius=bar[1]//2,fill=BLUE+(255,))
    d.multiline_text((pad-bb[0],pad-bb[1]+top),lines,font=f,fill=fill+(255,),spacing=spacing,align=align)
    im.save(path); return w,h,pad
def brand_png(path, height):
    logo=Image.open(f"{R}/ippi Centrex Softphone/Assets.xcassets/Logo.imageset/logo@3x.png").convert('RGBA')
    lw=int(height*2.15); logo=logo.resize((lw,round(logo.height*lw/logo.width)),Image.LANCZOS)
    bf=brand_font(logo.height); cw=int(ImageDraw.Draw(logo).textlength("Centrex",font=bf)); gap=int(height*0.24)
    im=Image.new('RGBA',(lw+gap+cw+20,logo.height),BLUE+(0,)); im.alpha_composite(logo,(0,0))
    ImageDraw.Draw(im).text((lw+gap,round(logo.height*LOGO_BASELINE)),"Centrex",font=bf,fill=BLUE+(255,),anchor='ls'); im.save(path); return im.size
def blob(path, size, color, alpha):
    a=Image.new('L',(size,size),0); ImageDraw.Draw(a).ellipse((size//6,size//6,size*5//6,size*5//6),fill=alpha)
    im=Image.new('RGBA',(size,size),color+(0,)); im.putalpha(a.filter(ImageFilter.GaussianBlur(size//10))); im.save(path)
def ease_in(st,d):  return f"pow(1-clip((t-{st:.2f})/{d:.2f},0,1),3)"
def ease_out(st,d): return f"pow(clip((t-{st:.2f})/{d:.2f},0,1),2)"

for lang,tx in TEXT.items():
  for name,(W,H,SAFE,captions) in FORMATS.items():
    sx0,sy0,sx1,sy1=SAFE; sw_,sh_=sx1-sx0,sy1-sy0; cx=(sx0+sx1)//2
    pre=f"{L}/{lang}-{name}"; inputs=[]; fc=[]
    def add(path, still=True):
        inputs.extend(["-loop","1","-framerate","30","-t",str(T),"-i",path] if still else ["-i",path]); return inputs.count("-i")-1
    # background with slow light (full bleed: it may be cropped anywhere)
    bg=Image.new('RGB',(W,H)); d=ImageDraw.Draw(bg); top=(238,244,251); bot=(212,227,243)
    for yy in range(H): t=yy/H; d.line([(0,yy),(W,yy)],fill=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3)))
    bg.save(f"{pre}-bg.png"); i_bg=add(f"{pre}-bg.png")
    bs=int(H*1.1); blob(f"{pre}-b1.png",bs,BLUE,60); blob(f"{pre}-b2.png",bs,(255,255,255),170)
    i_b1=add(f"{pre}-b1.png"); i_b2=add(f"{pre}-b2.png")
    fc.append(f"[{i_bg}:v]format=rgba[s0]")
    fc.append(f"[s0][{i_b1}:v]overlay=x='{W*0.62:.0f}+{W*0.06:.0f}*sin(2*PI*t/{T})':y='{-H*0.35:.0f}+{H*0.08:.0f}*cos(2*PI*t/{T})'[s1]")
    fc.append(f"[s1][{i_b2}:v]overlay=x='{-W*0.12:.0f}+{W*0.05:.0f}*cos(2*PI*t/{T})':y='{H*0.15:.0f}+{H*0.07:.0f}*sin(2*PI*t/{T})'[s2]")
    cur="s2"; n=[2]
    def over(idx, x, y, fin, fout=None, dur=0.5, dout=0.45):
        global cur
        f=f"[{idx}:v]format=rgba,fade=t=in:st={fin:.2f}:d={dur}:alpha=1"
        if fout is not None: f+=f",fade=t=out:st={fout:.2f}:d={dout}:alpha=1"
        n[0]+=1; tag=f"s{n[0]}"
        fc.append(f+f"[l{n[0]}]"); fc.append(f"[{cur}][l{n[0]}]overlay=x='{x}':y='{y}'[{tag}]"); cur=tag

    # intro: brand, title, subtitle, sized to fit the safe area and centred in it
    size=int(sh_*0.17)
    while True:
        bw,bh=brand_png(f"{pre}-brand.png",int(size*1.1))
        tw,th,_=text_png(f"{pre}-title.png",tx['title'],font(size,'Bold'),NAVY)
        subs=[text_png(f"{pre}-sub{j}.png",s,font(int(size*0.6),'Regular'),GREY) for j,s in enumerate(tx['sub'])]
        block=bh+int(size*0.35)+th+int(size*0.1)+sum(h for _,h,_ in subs)
        if max([bw,tw]+[w for w,_,_ in subs])<=sw_ and block<=sh_+int(size*0.6): break
        size-=2
    y=(sy0+sy1-block)//2; slide=int(size*0.4); lift=int(size*0.6)
    items=[(f"{pre}-brand.png",bw,bh,0.2,int(size*0.35)),(f"{pre}-title.png",tw,th,0.55,int(size*0.1))]+\
          [(f"{pre}-sub{j}.png",w,h,0.95+0.18*j,0) for j,(w,h,_) in enumerate(subs)]
    for path,w,h,st,after in items:
        over(add(path),f"{cx-w//2}",f"{y}+{slide}*{ease_in(st,0.6)}-{lift}*{ease_out(3.0,0.5)}",st,3.0)
        y+=h+after

    # phone: centred in the safe area (header), or on its right with captions on the left (search)
    ph=int(H*(0.84 if not captions else 0.80)); scw=round(ph*1320/2868); bez=int(ph*0.018); r=int(ph*0.075)
    pw,phh=scw+2*bez,ph+2*bez
    px=(cx-pw//2) if not captions else (sx1-pw); py=(H-phh)//2
    pad=int(ph*0.06); body=Image.new('RGBA',(pw+2*pad,phh+2*pad),(10,30,60,0))
    sh=Image.new('L',body.size,0); ImageDraw.Draw(sh).rounded_rectangle((pad,pad+int(pad*0.4),pad+pw,pad+phh+int(pad*0.4)),radius=r+bez,fill=110)
    body.putalpha(sh.filter(ImageFilter.GaussianBlur(int(pad*0.5))))
    frame=Image.new('RGBA',(pw,phh),(0,0,0,0)); ImageDraw.Draw(frame).rounded_rectangle((0,0,pw-1,phh-1),radius=r+bez,fill=(20,22,26,255))
    body.alpha_composite(frame,(pad,pad)); body.save(f"{pre}-phone.png")
    m=Image.new('L',(scw,ph),0); ImageDraw.Draw(m).rounded_rectangle((0,0,scw-1,ph-1),radius=r,fill=255); m.save(f"{pre}-mask.png")
    motion=f"{H}*{ease_in(START,0.8)}+{H}*pow(clip((t-{END-0.3:.2f})/0.7,0,1),3)"
    i_ph=add(f"{pre}-phone.png"); n[0]+=1
    fc.append(f"[{cur}][{i_ph}:v]overlay=x={px-pad}:y='{py-pad}+{motion}'[s{n[0]}]"); cur=f"s{n[0]}"
    i_raw=add(f"{V}/raw-{lang}.mp4",still=False); i_m=add(f"{pre}-mask.png")
    fc.append(f"[{i_raw}:v]fps=30,scale={scw}:{ph}:flags=lanczos,split[ra][rb]")
    fc.append(f"[ra]trim={SEG[0][0]}:{SEG[0][1]},setpts=PTS-STARTPTS[ta];[rb]trim={SEG[1][0]}:{SEG[1][1]},setpts=PTS-STARTPTS[tb]")
    fc.append(f"[ta][tb]concat=n=2:v=1,format=rgba[tour];[{i_m}:v]format=gray[mk];[tour][mk]alphamerge,setpts=PTS+{START}/TB[tv]")
    n[0]+=1; fc.append(f"[{cur}][tv]overlay=x={px+bez}:y='{py+bez}+{motion}':eof_action=pass[s{n[0]}]"); cur=f"s{n[0]}"

    if captions:
        right=px-int(H*0.05); room=right-sx0
        for j,(a,b) in enumerate(CAPT):
            cs=int(H*0.042)
            while True:
                w,h,cpad=text_png(f"{pre}-cap{j}.png",tx['caps'][j],font(cs,'Bold'),NAVY,align='right',spacing=int(cs*0.15),bar=(int(cs*1.1),int(cs*0.14)))
                if w-cpad<=room: break
                cs-=2
            over(add(f"{pre}-cap{j}.png"),f"{right-w+cpad}-{int(cs*0.7)}*{ease_in(a,0.45)}",f"{(sy0+sy1-h)//2}",a,b-0.35,dur=0.4,dout=0.35)

    # closing card: "ippi Centrex" in the middle of the safe area (no website: Apple's rule)
    bw2,bh2=brand_png(f"{pre}-brand2.png",int(sh_*0.2))
    st=END+0.4
    over(add(f"{pre}-brand2.png"),f"{cx-bw2//2}",f"{(sy0+sy1-bh2)//2}+{slide}*{ease_in(st,0.6)}",st,T-0.6,dur=0.5,dout=0.5)

    out=f"{R}/docs/app-store/{lang}/video-{name}.mp4"
    subprocess.run(["ffmpeg","-v","error","-y",*inputs,"-filter_complex",";".join(fc)+f";[{cur}]format=yuv420p[out]",
        "-map","[out]","-t",str(T),"-r","30","-c:v","libx264","-preset","slow","-crf","18","-profile:v","high",
        "-pix_fmt","yuv420p","-movflags","+faststart","-an",out],check=True)
    print(out)
