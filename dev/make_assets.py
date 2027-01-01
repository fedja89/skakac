"""Draws the tile faces and icon and synthesises the sounds. Needs Pillow, numpy and DejaVu Sans Bold."""
import math, os, sys, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont
OUT = sys.argv[1]
FONT = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
N, S = 256, 4
def face(name, bg, edge, draw):
    im = Image.new("RGB", (N*S, N*S), edge); d = ImageDraw.Draw(im)
    m = 14*S; d.rounded_rectangle((m, m, N*S-m, N*S-m), 34*S, fill=bg); draw(d)
    im.resize((N, N), Image.LANCZOS).save(f"{OUT}/tiles/{name}.png")
def number(n, ink):
    def f(d):
        d.text((N*S/2, N*S/2), str(n), font=ImageFont.truetype(FONT, 165*S), fill=ink, anchor="mm")
    return f
C = N*S/2
def bomb(d):
    k = "#2a1608"
    for a in range(0, 360, 45):
        r = math.radians(a); w = math.radians(11)
        d.polygon([(C+62*S*math.cos(r-w*1.6), C+62*S*math.sin(r-w*1.6)), (C+100*S*math.cos(r), C+100*S*math.sin(r)),
                   (C+62*S*math.cos(r+w*1.6), C+62*S*math.sin(r+w*1.6))], fill=k)
    d.ellipse((C-56*S, C-56*S, C+56*S, C+56*S), fill=k)
    d.ellipse((C-34*S, C-36*S, C-8*S, C-10*S), fill="#ffd9a8")
def portal(d):
    for r, c in ((92, "#8f7bff"), (74, "#1a1438"), (58, "#b9acff"), (42, "#1a1438"), (24, "#ffffff")):
        d.ellipse((C-r*S, C-r*S, C+r*S, C+r*S), fill=c)
face("one", "#35c759", "#1f8a3b", number(1, "#0b3d1a")); face("two", "#3ccbe8", "#1f8ba3", number(2, "#07323d"))
face("three", "#f0524a", "#a82a24", number(3, "#3f0906")); face("four", "#d957d6", "#93318f", number(4, "#3a0a38"))
face("five", "#ffcf33", "#b88a0a", number(5, "#4a3500")); face("bomb", "#ff9a3c", "#b35a10", bomb)
face("teleport", "#1a1438", "#0c081f", portal)
im = Image.new("RGBA", (128, 128), (0,)*4); d = ImageDraw.Draw(im)
d.rounded_rectangle((8, 8, 119, 119), 26, outline=(255, 255, 255, 255), width=9); im.save(f"{OUT}/marker.png")
# same silhouette as HEAD in board_view.gd
HEAD = [(-.52,0),(.5,0),(.46,.3),(.3,.62),(.34,.86),(.62,.74),(.86,.8),(.92,1.02),(.66,1.34),(.4,1.62),(.3,1.92),(.1,1.68),(-.2,1.52),(-.46,1.16),(-.58,.66)]
im = Image.new("RGBA", (1024, 1024), (0,)*4); d = ImageDraw.Draw(im)
d.rounded_rectangle((30, 30, 994, 994), 200, fill="#12424a"); d.rounded_rectangle((170, 760, 854, 900), 50, fill="#ffcf33")
d.polygon([(470+x*300, 740-y*300) for x, y in HEAD], fill="#f4efe2"); d.ellipse((560, 330, 604, 374), fill="#12424a")
im.resize((256, 256), Image.LANCZOS).save(f"{OUT}/icon.png")
# Sounds: soft attacks, low-passed, wooden taps, kalimba and singing bowls in C pentatonic, a little room.
R = 44100; rng = np.random.default_rng(7)
def t(s): return np.arange(int(R*s))/R
def soft(x, hz):
    f = np.fft.rfftfreq(x.size, 1/R); return np.fft.irfft(np.fft.rfft(x)/(1+(f/hz)**4), x.size)
def noise(s, lo, hi): x = rng.normal(size=int(R*s)); return soft(x, hi)-soft(x, lo)
def norm(x): return x/np.max(np.abs(x))
def rise(x, s): n = int(R*s); x[:n] *= .5-.5*np.cos(np.pi*np.arange(n)/n); return x
def room(x, tail=.9, wet=.25):
    ir = soft(rng.normal(size=int(R*tail)), 1800)*np.exp(-t(tail)*6/tail); n = x.size+ir.size
    y = np.fft.irfft(np.fft.rfft(x, n)*np.fft.rfft(ir, n), n); return np.pad(x, (0, ir.size))+wet*np.max(np.abs(x))*norm(y)
def save(name, x, vol):
    x = norm(x)*vol; n = int(R*.08); x[-n:] *= np.linspace(1, 0, n)
    with wave.open(f"{OUT}/sounds/{name}.wav", "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x*32767).astype("<i2").tobytes())
def kalimba(f, s=.9):
    x = t(s); return rise(np.sin(2*np.pi*f*x)*np.exp(-x*5)+.18*np.sin(2*np.pi*2*f*x)*np.exp(-x*9)+.05*np.sin(2*np.pi*5.4*f*x)*np.exp(-x*30), .006)
def bowl(f, s=2.2):
    x = t(s); return rise(sum(a*np.sin(2*np.pi*f*r*x)*np.exp(-x*d)*(1+.15*np.sin(2*np.pi*b*x)) for r, a, d, b in ((1, 1, 1.8, 3.1), (1.003, .6, 1.8, 2.3), (2.71, .22, 3, 4.2), (5.1, .04, 5, 5))), .03)
def mix(*parts):
    y = np.zeros(max(int(R*o)+p.size for o, p in parts))
    for o, p in parts: y[int(R*o):int(R*o)+p.size] += p
    return y
x = t(.4); save("jump", noise(.4, 250, 900)*np.sin(np.pi*x/.4)**2, .16)
x = t(.3); save("land", room(rise(np.sin(2*np.pi*(150*x-60*x*x))*np.exp(-x*22)+.25*norm(noise(.3, 200, 1100))*np.exp(-x*50), .005), .5, .12), .34)
for i, f in enumerate((261.63, 293.66, 329.63, 392.0, 440.0)): save(f"point{i+1}", room(kalimba(f)), .26)
x = t(1.3); save("bomb", room(rise(np.sin(2*np.pi*(98*x-16*x*x))*np.exp(-x*4.5)+.35*norm(noise(1.3, 120, 600))*np.exp(-x*3.5), .02), 1.0, .15), .42)
save("teleport", room(mix(*[(.07*i, kalimba(f, .8)*(.5+.1*i)) for i, f in enumerate((392, 523.25, 587.33, 783.99))]), 1.3, .4), .22)
save("level", room(mix((0, bowl(261.63)), (.18, .7*bowl(392.0)), (.36, .5*bowl(523.25))), 1.4, .25), .34)
x = t(1.6); save("fall", room(mix((0, .6*norm(noise(1.6, 120, 500)*np.sin(np.pi*(x/1.6)**.6)**2)), (.25, .8*bowl(130.81, 1.8))), 1.2, .2), .32)
x = t(.12); save("click", room(rise(np.sin(2*np.pi*420*x)*np.exp(-x*60), .003), .3, .1), .16)
x = t(.18); save("no", room(rise(np.sin(2*np.pi*170*x)*np.exp(-x*35), .006), .3, .1), .2)
