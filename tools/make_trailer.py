"""Cuts the Merry Sling: The Long Night trailer from silent Movie Maker recordings.

1. Record the shots:  bash _rec/record.sh vista_village play:1-3:3 ...
2. Run:               python tools/make_trailer.py
Output: build/MerrySling_TheLongNight_Trailer.mp4 (1920x1080, 30 fps, H.264 + AAC)

Structure follows a classic cinematic launch trailer: studio logo, slow letterboxed
world-building with short narrative cards, a silent beat and a bold tagline, a
fast gameplay montage cut to the music, a sunrise, then the title and an end card.
"""
import os, re, subprocess, sys, shutil
from PIL import Image, ImageDraw, ImageFont, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
REC = os.path.join(ROOT, "_rec")
WORK = os.path.join(REC, "work")
FF = os.environ.get("FFMPEG", "ffmpeg")
FPS = 30
W, H = 1920, 1080
ASSETS = os.path.join(ROOT, "tools", "trailer_assets")
FLOW = os.environ.get("FLOW_DIR", ASSETS)
LOGO_MP4 = os.environ.get("STUDIO_LOGO", os.path.join(ASSETS, "studio_logo.mp4"))
FONT_DIR = os.environ.get("FONT_DIR", ASSETS)
MUSIC = os.path.join(ROOT, "assets", "audio", "music")
SFX = os.path.join(ROOT, "assets", "audio", "sfx")

GOLD = (255, 201, 60); BROWN = (91, 42, 0); ICE = (191, 233, 255); NAVY = (15, 33, 72)
RED = (214, 41, 58); WHITE = (236, 242, 250)

GRADE = "eq=contrast=1.12:brightness=-0.035:saturation=1.18:gamma=0.93,vignette=PI/4.5"
LETTERBOX = "drawbox=x=0:y=0:w=iw:h=132:color=black:t=fill,drawbox=x=0:y=ih-132:w=iw:h=132:color=black:t=fill"


def run(args):
    r = subprocess.run([FF, "-v", "error", "-y"] + args)
    if r.returncode != 0:
        sys.exit("ffmpeg failed: " + " ".join(args))


def marks(name):
    out = {}
    with open(os.path.join(REC, name + ".marks"), encoding="utf-8") as f:
        for line in f:
            m = re.match(r"MARK (\S+) (\d+)", line.strip())
            if m: out[m.group(1)] = int(m.group(2))
    return out


def font(name, size):
    return ImageFont.truetype(os.path.join(FONT_DIR, name), size)


def text_card(path, lines, bg=None):
    """lines: [(text, font_file, size, fill, stroke_fill, stroke_w, tracking, glow)]"""
    img = Image.new("RGBA", (W, H), (0, 0, 0, 0) if bg is None else bg)
    layers = []
    total = 0
    for (t, ff, sz, fill, sf, sw, tr, glow) in lines:
        f = font(ff, sz)
        widths = [f.getlength(c) for c in t]
        tw = sum(widths) + tr * (len(t) - 1)
        asc, desc = f.getmetrics()
        layers.append((t, f, widths, tw, asc + desc, fill, sf, sw, tr, glow))
        total += asc + desc + int(sz * 0.25)
    y = (H - total) // 2
    for (t, f, widths, tw, lh, fill, sf, sw, tr, glow) in layers:
        x = (W - tw) / 2
        if glow:
            g = Image.new("RGBA", (W, H), (0, 0, 0, 0))
            gd = ImageDraw.Draw(g)
            xx = x
            for c, cw in zip(t, widths):
                gd.text((xx, y), c, font=f, fill=glow + (200,), stroke_width=sw + 6, stroke_fill=glow + (200,))
                xx += cw + tr
            img = Image.alpha_composite(img, g.filter(ImageFilter.GaussianBlur(28)))
        d = ImageDraw.Draw(img)
        xx = x
        for c, cw in zip(t, widths):
            d.text((xx, y), c, font=f, fill=fill, stroke_width=sw, stroke_fill=sf)
            xx += cw + tr
        y += lh + int(f.size * 0.25)
    img.save(path)


class Edit:
    def __init__(self):
        self.segs = []   # (file, dur)
        self.t = 0.0
        self.audio = []  # (file, at, offset, dur, volume, fade_in, fade_out)

    def _out(self):
        return os.path.join(WORK, "s%03d.mp4" % len(self.segs))

    def _add(self, path, dur):
        self.segs.append((path, dur))
        self.t += dur

    def video(self, src, start, dur, cine=True, grade=True, fade_in=0.0, fade_out=0.0, speed=1.0, zoom=1.0, sfx_vol=0.0):
        """A piece of a recording or clip. start in seconds. speed<1 = slow motion."""
        vf = []
        if speed != 1.0:
            vf.append("setpts=%f*PTS" % (1.0 / speed))
        vf.append("scale=%d:%d:flags=lanczos,fps=%d" % (W, H, FPS))
        if zoom != 1.0:
            # a slow push-in, the way a camera operator would add life to a locked shot
            vf.append("scale=%d:%d,zoompan=z='1+(%f-1)*on/(%d)':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s=%dx%d:fps=%d" % (W * 2, H * 2, zoom, int(dur * FPS), W, H, FPS))
        if grade: vf.append(GRADE)
        if cine: vf.append(LETTERBOX)
        if fade_in: vf.append("fade=t=in:st=0:d=%f" % fade_in)
        if fade_out: vf.append("fade=t=out:st=%f:d=%f" % (dur - fade_out, fade_out))
        out = self._out()
        src_dur = dur * speed
        run(["-ss", "%.3f" % start, "-t", "%.3f" % src_dur, "-i", src, "-an", "-vf", ",".join(vf),
             "-t", "%.3f" % dur, "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-pix_fmt", "yuv420p", out])
        if sfx_vol > 0:
            self.audio.append((src, self.t, start, src_dur, sfx_vol, 0.05, 0.15, speed))
        self._add(out, dur)

    def rec(self, name, mark="in", offset=0.0, dur=3.0, **kw):
        m = marks(name)
        start = m[mark] / FPS + offset
        self.video(os.path.join(REC, name.replace(":", "_") + ".avi"), start, dur, **kw)

    def card(self, png, dur, fade=0.5, bg_clip=None, bg_start=0.0, scale_to=1.04):
        out = self._out()
        n = int(dur * FPS)
        zoom = "scale=%d:%d,zoompan=z='1+(%f-1)*on/%d':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=1:s=%dx%d:fps=%d" % (W * 2, H * 2, scale_to, n, W, H, FPS)
        if bg_clip:
            inputs = ["-ss", str(bg_start), "-t", str(dur), "-i", bg_clip]
            base = "[0:v]scale=%d:%d,fps=%d,%s,boxblur=6,eq=brightness=-0.18:saturation=0.8,%s[bg]" % (W, H, FPS, GRADE, LETTERBOX)
        else:
            inputs = ["-f", "lavfi", "-t", str(dur), "-i", "color=c=0x03060c:s=%dx%d:r=%d" % (W, H, FPS)]
            base = "[0:v]noise=alls=7:allf=t,format=yuv420p[bg]"
        fc = base + ";[1:v]format=rgba,%s,format=rgba[tx];[bg][tx]overlay=0:0:format=auto,fade=t=in:st=0:d=%f,fade=t=out:st=%f:d=%f[v]" % (zoom, fade, dur - fade, fade)
        run(inputs + ["-loop", "1", "-t", str(dur), "-i", png, "-filter_complex", fc, "-map", "[v]",
                      "-t", "%.3f" % dur, "-c:v", "libx264", "-preset", "medium", "-crf", "16", "-pix_fmt", "yuv420p", out])
        self._add(out, dur)

    def black(self, dur):
        out = self._out()
        run(["-f", "lavfi", "-t", str(dur), "-i", "color=c=black:s=%dx%d:r=%d" % (W, H, FPS), "-c:v", "libx264", "-pix_fmt", "yuv420p", out])
        self._add(out, dur)

    def music(self, file, at, offset, dur, vol=1.0, fade_in=0.5, fade_out=1.0):
        self.audio.append((file, at, offset, dur, vol, fade_in, fade_out, 1.0))

    def render(self, out_path):
        lst = os.path.join(WORK, "list.txt")
        with open(lst, "w") as f:
            for p, _ in self.segs: f.write("file '%s'\n" % p.replace("\\", "/"))
        silent = os.path.join(WORK, "video.mp4")
        run(["-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", silent])
        # mix every audio piece at its place on the timeline
        args = ["-i", silent]
        parts = []
        for i, (f, at, off, dur, vol, fi, fo, speed) in enumerate(self.audio):
            args += ["-ss", "%.3f" % off, "-t", "%.3f" % dur, "-i", f]
            chain = "[%d:a]aresample=48000,aformat=channel_layouts=stereo" % (i + 1)
            if speed != 1.0:
                chain += ",asetrate=48000*%f,aresample=48000" % speed  # slowed sfx drop in pitch, like a slow-motion shot
            real = dur / speed
            chain += ",volume=%f,afade=t=in:st=0:d=%f,afade=t=out:st=%f:d=%f,adelay=%d|%d[a%d]" % (vol, fi, max(real - fo, 0), fo, int(at * 1000), int(at * 1000), i)
            parts.append(chain)
        mix = ";".join(parts) + ";" + "".join("[a%d]" % i for i in range(len(self.audio))) + \
            "amix=inputs=%d:normalize=0:dropout_transition=0,alimiter=limit=0.89,loudnorm=I=-14:TP=-1.0:LRA=11[aout]" % len(self.audio)
        run(args + ["-filter_complex", mix, "-map", "0:v", "-map", "[aout]", "-c:v", "copy",
                    "-c:a", "aac", "-b:a", "256k", "-t", "%.3f" % self.t, "-movflags", "+faststart", out_path])
        print("wrote", out_path, "%.1fs" % self.t)


if __name__ == "__main__":
    import trailer_edit
    trailer_edit.build(sys.modules[__name__])
