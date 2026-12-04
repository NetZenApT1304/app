#!/usr/bin/env python3
"""Builds the HTML for the game icon and thumbnails. render.js turns them into PNGs."""
import os
HERE = os.path.dirname(os.path.abspath(__file__))
CSS = open(os.path.join(HERE, "common.css")).read()
GEM = open(os.path.join(HERE, "gem.svg.txt")).read()

def page(w, h, body, extra_css=""):
    return f"""<!DOCTYPE html><html><head><meta charset="utf-8"><style>{CSS}
.canvas {{ width:{w}px; height:{h}px; }}
{extra_css}</style></head><body><div class="canvas" id="art">{body}</div></body></html>"""

def gem(x, y, w, rot=0, glow=True):
    g = f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;transform:rotate({rot}deg);filter:drop-shadow(0 0 {w//5}px rgba(110,180,255,.9)) drop-shadow(0 {w//14}px {w//10}px rgba(0,0,0,.6))">{GEM}</div>'
    return g

def card(x, y, w, rank, suit, rot=0):
    h = int(w * 1.4)
    color = "red" if suit in "♥♦" else "black"
    fs = int(w * .26)
    return (f'<div class="card {color}" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;transform:rotate({rot}deg);padding:{int(w*.07)}px">'
            f'<div class="tl" style="font-size:{fs}px;align-self:flex-start">{rank}<br>{suit}</div>'
            f'<div class="mid" style="font-size:{int(w*.62)}px">{suit}</div>'
            f'<div class="br" style="font-size:{fs}px;align-self:flex-end">{rank}<br>{suit}</div></div>')

def back(x, y, w, rot=0):
    h = int(w * 1.4)
    return (f'<div class="back" style="left:{x}px;top:{y}px;width:{w}px;height:{h}px;transform:rotate({rot}deg)">'
            f'<div style="width:{int(w*.55)}px">{GEM}</div></div>')

def chip(x, y, d, color):
    return f'<div class="chip" style="left:{x}px;top:{y}px;width:{d}px;height:{d}px;background:{color}"></div>'

def stack(x, y, d, color, n):
    out = ""
    for i in range(n):
        out += f'<div class="chip" style="left:{x}px;top:{y - i*int(d*.12)}px;width:{d}px;height:{d}px;background:{color};box-shadow:0 {int(d*.06)}px 0 rgba(0,0,0,.45)"></div>'
    return out

def sparkles(points):
    return "".join(f'<div class="sparkle" style="left:{x}px;top:{y}px;width:{s}px;height:{s}px"></div>' for x, y, s in points)

def reels(x, y, w, symbols, frame="#f0be46", label=None):
    cell = int(w / 3) - 16
    cells = "".join(
        f'<div style="width:{cell}px;height:{int(cell*1.2)}px;background:linear-gradient(180deg,#fff,#dfe5f2);border-radius:16px;display:flex;align-items:center;justify-content:center;font-size:{int(cell*.62)}px;box-shadow:inset 0 -10px 18px rgba(0,0,0,.18)">{s}</div>'
        for s in symbols)
    lab = (f'<div class="pill" style="position:absolute;left:50%;transform:translateX(-50%);bottom:-34px;font-size:{int(w*.075)}px;padding:8px 30px;white-space:nowrap">{label}</div>' if label else "")
    return (f'<div style="position:absolute;left:{x}px;top:{y}px;width:{w}px;padding:20px;border-radius:28px;'
            f'background:linear-gradient(180deg,#1b3f9e,#0a1c52);border:8px solid {frame};box-shadow:0 0 50px rgba(240,190,70,.55),0 24px 50px rgba(0,0,0,.6);'
            f'display:flex;gap:16px;justify-content:center">{cells}{lab}</div>')

RED, BLUE, GREEN, BLACK, PURPLE = "#d22a3c", "#1d63d8", "#1f9a58", "#26262d", "#7a35c9"

# --- Icon 512x512 --------------------------------------------------------------
icon = page(512, 512, f"""
<div class="bg-sapphire" style="position:absolute;inset:0"></div>
<div class="rays"></div>
<div style="position:absolute;inset:14px;border-radius:40px;border:6px solid #f0be46;box-shadow:inset 0 0 40px rgba(240,190,70,.35)"></div>
{gem(121, 52, 270)}
{sparkles([(108,70,46),(380,120,60),(150,250,30),(350,40,34)])}
<div class="gold-text" style="position:absolute;left:0;right:0;top:300px;text-align:center;font-size:92px;line-height:1">SAPPHIRE</div>
<div style="position:absolute;left:0;right:0;top:398px;text-align:center;font-size:44px;font-weight:900;letter-spacing:.32em;color:#cfe3ff;text-shadow:0 4px 0 #06123a,0 0 20px rgba(80,150,255,.8);padding-left:.32em">CASINO</div>
""")

# --- Thumbnail 1: hero ---------------------------------------------------------------
hero = page(1920, 1080, f"""
<div class="bg-sapphire" style="position:absolute;inset:0"></div>
<div class="rays"></div>
{gem(830, 60, 260)}
{sparkles([(780,90,70),(1110,170,90),(700,300,40),(1220,60,50),(400,120,60),(1500,140,70),(250,700,50),(1650,760,60)])}
<div class="gold-text" style="position:absolute;left:0;right:0;top:300px;text-align:center;font-size:178px;line-height:1">SAPPHIRE CASINO</div>
<div style="position:absolute;left:0;right:0;top:500px;text-align:center">
  <span class="pill" style="font-size:44px;padding:16px 46px">SLOTS • BLACKJACK • ROULETTE • HOLD'EM • DERBY</span>
</div>
{card(150, 600, 230, "A", "♠", -16)}
{card(330, 580, 230, "K", "♥", 8)}
{stack(70, 870, 140, RED, 5)}
{stack(230, 900, 120, BLUE, 4)}
{reels(1280, 620, 520, ["💎","💎","💎"], label="JACKPOT 300x")}
{stack(1700, 880, 120, GREEN, 3)}
{chip(1140, 760, 100, PURPLE)}
<div style="position:absolute;left:0;right:0;bottom:60px;text-align:center"><span style="display:inline-block;font-size:54px;font-weight:900;color:#fff;padding:14px 50px;border-radius:999px;background:linear-gradient(180deg,#26b36b,#13804a);border:5px solid #f0be46;box-shadow:0 8px 0 #0a4a2a,0 16px 30px rgba(0,0,0,.5)">🎁 FREE CHIPS EVERY DAY</span></div>
""")

# --- Thumbnail 2: player vs player -----------------------------------------------------------
pvp = page(1920, 1080, f"""
<div class="bg-sapphire" style="position:absolute;inset:0;filter:hue-rotate(18deg)"></div>
<div class="rays"></div>
<div class="gold-text" style="position:absolute;left:0;right:0;top:70px;text-align:center;font-size:170px;line-height:1">PLAY VS FRIENDS</div>
<div style="position:absolute;left:0;right:0;top:262px;text-align:center;font-size:54px;font-weight:900;color:#e4eeff;text-shadow:0 5px 0 #06123a">Hold'em tables &amp; Blackjack Duels</div>
<div style="position:absolute;left:210px;top:420px;width:1500px;height:520px;border-radius:260px;background:radial-gradient(ellipse at 50% 40%,#16a066,#0a5a3c);border:22px solid #5b3418;box-shadow:inset 0 0 80px rgba(0,0,0,.45),0 30px 60px rgba(0,0,0,.6)"></div>
<div style="position:absolute;left:380px;top:470px;font-size:46px;font-weight:900;color:#fff;text-shadow:0 4px 0 #000">YOU</div>
{card(330, 540, 200, "A", "♥", -10)}
{card(480, 530, 200, "A", "♠", 8)}
<div style="position:absolute;right:390px;top:470px;font-size:46px;font-weight:900;color:#fff;text-shadow:0 4px 0 #000">RIVAL</div>
{back(1240, 530, 200, -8)}
{back(1390, 540, 200, 10)}
<div style="position:absolute;left:860px;top:520px;width:200px;height:200px;border-radius:50%;background:radial-gradient(circle,#ff4a5e,#a3121f);border:10px solid #f0be46;display:flex;align-items:center;justify-content:center;font-size:96px;font-weight:900;color:#fff;text-shadow:0 6px 0 #4a0008;box-shadow:0 0 60px rgba(255,80,90,.7)">VS</div>
{stack(820, 820, 110, RED, 4)}
{stack(930, 830, 110, BLUE, 5)}
{stack(1040, 820, 110, BLACK, 3)}
<div style="position:absolute;left:0;right:0;bottom:44px;text-align:center;display:flex;gap:40px;justify-content:center">
  <span class="pill" style="font-size:50px;padding:16px 50px">⚡ QUICK MATCH</span>
  <span class="pill" style="font-size:50px;padding:16px 50px">✉ INVITE FRIENDS</span>
</div>
""")

# --- Thumbnail 3: VIP lounge ---------------------------------------------------------------
vip = page(1920, 1080, f"""
<div style="position:absolute;inset:0;background:radial-gradient(ellipse at 50% 35%,rgba(240,190,70,.35),transparent 60%),linear-gradient(180deg,#0c0904,#2a1d06 55%,#0c0904)"></div>
<div class="rays" style="background:repeating-conic-gradient(from 0deg at 50% 50%,rgba(255,210,110,.08) 0deg 6deg,transparent 6deg 18deg)"></div>
<div style="position:absolute;left:0;right:0;top:40px;text-align:center;font-size:150px">⭐</div>
<div class="gold-text" style="position:absolute;left:0;right:0;top:230px;text-align:center;font-size:190px;line-height:1">VIP LOUNGE</div>
<div style="position:absolute;left:0;right:0;top:440px;text-align:center;font-size:52px;font-weight:900;color:#ffe9b8;text-shadow:0 5px 0 #2a1600">High limits • High stakes • Free drinks</div>
{reels(240, 600, 560, ["💎","💎","💎"], frame="#ffd86b", label="DIAMOND SLOTS")}
<div style="position:absolute;left:1060px;top:580px;width:640px;height:380px;border-radius:40px;background:#16161a;border:14px solid #f0be46;box-shadow:0 0 60px rgba(240,190,70,.5),0 24px 50px rgba(0,0,0,.6)"></div>
{card(1180, 620, 190, "A", "♠", -10)}
{card(1330, 610, 190, "J", "♠", 9)}
{stack(1540, 890, 120, "#d9a830", 5)}
{stack(1110, 900, 110, BLACK, 4)}
{sparkles([(300,100,70),(1550,140,90),(160,520,50),(1760,520,60),(900,980,40)])}
""")

for name, html in {"icon": icon, "thumbnail_1_casino": hero, "thumbnail_2_pvp": pvp, "thumbnail_3_vip": vip}.items():
    with open(os.path.join(HERE, name + ".html"), "w") as f:
        f.write(html)
print("built")
