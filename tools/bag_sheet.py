"""Contact sheet of check_bag.py renders: python bag_sheet.py <dir> -> <dir>.jpg (rows = courier x view, cols = pose)."""
import sys, os
from PIL import Image, ImageDraw
d = sys.argv[1]
fs = [f[:-4] for f in os.listdir(d) if f.endswith(".png")]
who = sorted({f[:9] for f in fs})
anims = [a for a in ("idle", "walk", "run", "ride_bike", "ride_scooter", "climb_stairs", "phone_check", "sit", "celebrate", "carry", "fall_tumble", "lying")
         if any(f[10:].startswith(a + "_") for f in fs)]
W, H = 300, 343
s = Image.new("RGB", (W * len(anims), H * 3 * len(who)), "white")
dr = ImageDraw.Draw(s)
for i, w in enumerate(who):
    for j, v in enumerate(("side", "front", "back")):
        for k, a in enumerate(anims):
            p = os.path.join(d, "%s_%s_%s.png" % (w, a, v))
            if os.path.exists(p):
                s.paste(Image.open(p).convert("RGB").resize((W, H)), (k * W, (i * 3 + j) * H))
                dr.text((k * W + 6, (i * 3 + j) * H + 6), "%s %s" % (w, a), fill="black")
s.save(d.rstrip("/\\") + ".jpg", quality=88)
