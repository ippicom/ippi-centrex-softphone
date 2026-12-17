# Header and search-results images, FR and EN, following Apple's asset best practices:
# one clear idea, focal point in the centre, key elements inside the safe area
# (App Store Connect creative assets specifications), no website URL.
#   header 3840x1646 (21:9), safe area 1646x661 at (1097, 493): brand and title in it,
#     one iPhone below that runs off the bottom edge (cropping it stays natural)
#   search 3840x2560 (3:2), safe area 2168x1030 at (836, 765): text left, iPhone right
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import os
R=os.path.abspath(os.path.join(os.path.dirname(__file__), "../.."))
BLUE=(0,90,146); NAVY=(16,37,66); GREY=(80,96,120)
TITLE={'fr':"Votre téléphone professionnel sur iPhone",'en':"Your business phone on iPhone"}
SEARCH={
 'fr':("Votre téléphone\nprofessionnel\nsur iPhone","Appels, transferts, conférences,\nmessagerie vocale et annuaire\nd'entreprise, où que vous soyez."),
 'en':("Your business\nphone on iPhone","Calls, transfers, conferencing,\nvoicemail and company directory,\nwherever you are."),
}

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

def phone(path, height):
    sc=Image.open(path).convert('RGBA')
    w=round(sc.width*height/sc.height); sc=sc.resize((w,height),Image.LANCZOS)
    bezel=int(height*0.018); r=int(height*0.075)
    pw,ph=w+2*bezel,height+2*bezel
    body=Image.new('RGBA',(pw,ph),(0,0,0,0)); d=ImageDraw.Draw(body)
    d.rounded_rectangle((0,0,pw-1,ph-1),radius=r+bezel,fill=(20,22,26,255))
    mask=Image.new('L',sc.size,0); ImageDraw.Draw(mask).rounded_rectangle((0,0,w-1,height-1),radius=r,fill=255)
    body.paste(sc,(bezel,bezel),mask)
    return body

def shadowed(canvas, img, x, y, blur=60, offset=40, alpha=90):
    sh=Image.new('RGBA',canvas.size,(0,0,0,0))
    a=img.split()[3].point(lambda v: alpha if v>0 else 0)
    sh.paste((10,30,60,255),(x,y+offset),a)
    sh=sh.filter(ImageFilter.GaussianBlur(blur))
    canvas.alpha_composite(sh); canvas.alpha_composite(img,(x,y))

def background(W, H):
    bg=Image.new('RGBA',(W,H)); d=ImageDraw.Draw(bg); top=(236,243,250); bot=(214,228,243)
    for yy in range(H):
        t=yy/H; d.line([(0,yy),(W,yy)],fill=tuple(int(top[i]+(bot[i]-top[i])*t) for i in range(3))+(255,))
    return bg

def brand(bg, x, y, height, centred=False):
    logo=Image.open(f"{R}/ippi Centrex Softphone/Assets.xcassets/Logo.imageset/logo@3x.png").convert('RGBA')
    lw=int(height*2.15); logo=logo.resize((lw,round(logo.height*lw/logo.width)),Image.LANCZOS)
    f=brand_font(logo.height); d=ImageDraw.Draw(bg); gap=int(height*0.24)
    total=lw+gap+d.textlength("Centrex",font=f)
    if centred: x=int(x-total/2)
    bg.alpha_composite(logo,(x,y)); ImageDraw.Draw(bg).text((x+lw+gap,y+round(logo.height*LOGO_BASELINE)),"Centrex",font=f,fill=BLUE,anchor='ls')
    return logo.height

def inside(box, safe): return safe[0]<=box[0] and safe[1]<=box[1] and box[2]<=safe[2] and box[3]<=safe[3]

for lang in ['fr','en']:
    S=f"{R}/docs/app-store/{lang}/6.9"
    # header
    W,H=3840,1646; SAFE=(1097,493,2743,1154); cx=(SAFE[0]+SAFE[2])//2
    bg=background(W,H); d=ImageDraw.Draw(bg)
    y=SAFE[1]+10; bh=brand(bg,cx,y,96,centred=True); y+=bh+50
    size=92
    while d.textlength(TITLE[lang],font=font(size,'Bold'))>SAFE[2]-SAFE[0]-40: size-=2
    tb=d.textbbox((cx,y),TITLE[lang],font=font(size,'Bold'),anchor='ma')
    d.text((cx,y),TITLE[lang],font=font(size,'Bold'),fill=NAVY,anchor='ma')
    assert inside(tb,SAFE), (lang,tb)
    ph=phone(f"{S}/2-call.png",1500); py=tb[3]+90
    shadowed(bg,ph,cx-ph.width//2,py,blur=60,offset=40,alpha=110)
    bg.convert('RGB').save(f"{R}/docs/app-store/{lang}/header-3840x1646.png")
    # search
    W,H=3840,2560; SAFE=(836,765,3004,1795)
    bg=background(W,H)
    ph=phone(f"{S}/2-call.png",2000); px=SAFE[2]-ph.width; py=SAFE[1]+30
    shadowed(bg,ph,px,py,blur=70,offset=50,alpha=120)
    title,sub=SEARCH[lang]; d=ImageDraw.Draw(bg); room=px-120-(SAFE[0]+40)
    size=150
    while True:
        tf=font(size,'Bold'); sf=font(int(size*0.52),'Regular')
        tb=d.multiline_textbbox((0,0),title,font=tf,spacing=int(size*0.16)); sb=d.multiline_textbbox((0,0),sub,font=sf,spacing=int(size*0.14))
        bh=int(size*0.8); block=bh*1.2+int(size*0.5)+tb[3]+int(size*0.45)+sb[3]
        if max(tb[2],sb[2])<=room and block<=SAFE[3]-SAFE[1]-40: break
        size-=2
    x0=SAFE[0]+40; y=int((SAFE[1]+SAFE[3]-block)//2)
    h=brand(bg,x0,y,bh); y+=h+int(size*0.5); d=ImageDraw.Draw(bg)
    d.multiline_text((x0,y),title,font=tf,fill=NAVY,spacing=int(size*0.16)); y+=tb[3]+int(size*0.45)
    d.multiline_text((x0,y),sub,font=sf,fill=GREY,spacing=int(size*0.14))
    assert y+sb[3]<=SAFE[3], lang
    bg.convert('RGB').save(f"{R}/docs/app-store/{lang}/search-3840x2560.png")
    print(lang, "header-3840x1646.png", "search-3840x2560.png")
