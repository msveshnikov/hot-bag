"""Contact renders of the delivery bag on the exported couriers, in the main poses.
blender -b --factory-startup -P check_bag.py -- <out dir> [courier_m,courier_f] [anim,anim]"""
import bpy, sys, os, math
sys.path.insert(0, os.path.dirname(__file__))
from lib_geo import ASSETS, reset
import lib_render as R
A = sys.argv[sys.argv.index("--") + 1:]
OUT = A[0]
WHO = A[1].split(",") if len(A) > 1 else ["courier_m", "courier_f"]
ANIMS = A[2].split(",") if len(A) > 2 else ["idle", "walk", "run", "ride_bike", "ride_scooter", "climb_stairs"]
os.makedirs(OUT, exist_ok=True)
for who in WHO:
    reset()
    R.setup_render((420, 480))
    R.world("#d9dde2")
    R.sun(energy=3.0)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ASSETS, "characters", who + ".gltf"))
    rig = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.hide_render = o.name.startswith(("ACC_", "HELD_")) and not o.name.startswith("ACC_bag")
            if o.name.startswith("Icosphere"):
                o.hide_render = True
    for t in list(rig.animation_data.nla_tracks):
        rig.animation_data.nla_tracks.remove(t)
    for an in ANIMS:
        act = next(a for a in bpy.data.actions if a.name == an or a.name.startswith(an + "_" + who) or a.name.split(".")[0] == an)
        rig.animation_data.action = act
        if hasattr(rig.animation_data, "action_slot") and act.slots:
            rig.animation_data.action_slot = act.slots[0]
        f0, f1 = act.frame_range
        bpy.context.scene.frame_set(int(f0 + (f1 - f0) * 0.3))
        bpy.context.view_layer.update()
        c = rig.matrix_world @ rig.pose.bones["chest"].head
        for vn, d in (("side", (-2.0, 0.0, 0.1)), ("front", (-0.9, -1.8, 0.35)), ("back", (-1.3, 1.5, 0.7))):
            R.camera(loc=(c.x + d[0], c.y + d[1], c.z + d[2]), target=(c.x, c.y, c.z), lens=52)
            R.render(os.path.join(OUT, "%s_%s_%s.png" % (who, an, vn)))
print("CHECK DONE")
