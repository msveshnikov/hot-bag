"""Run 4: Tripo AI characters on the shared 20-bone skeleton + the procedural animation library.
blender -b --factory-startup -P build_tripo_chars.py -- [--only mentor,guard] [--no-render] [--anims idle,walk]

Input: blender/tripo_src/<name>.glb  (Tripo text-to-model, auto-rigged with a Mixamo skeleton, see tripo_characters.md)
Output: assets/characters/<name>.gltf (+ textures chr_<name>*.jpg in assets/textures), renders/characters/*.png

Per character:
 1. import the Tripo model, turn it to face -Y, scale to its height, feet on the ground;
 2. pose the Tripo skeleton into our rest pose (arms down at ~25 deg, legs straight) and bake that pose into the mesh;
 3. build our skeleton (same 20 bone names/parents as lib_char.SK) on the Tripo joint positions, merge the Tripo skin
    weights into our bones (fingers -> hand, spine1 -> spine, ...);
 4. bake the 40 procedural animations (build_characters.LIB) for that skeleton - IK poses (bike, scooter, stairs)
    adapt to the new limb lengths;
 5. couriers: the old ACC_cap / ACC_helmet_* / ACC_bag / HELD_box / HELD_phone are rebuilt and fitted to the new
    head and back; the jacket gets its own material "jacket" (grey texture) so the game can recolour it.
"""
import bpy
import sys
import os
import math
import json

sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
from mathutils import Vector, Matrix
import build_characters as BC
from lib_geo import reset, std_mats, collection, ASSETS, RENDERS, BLEND, mat, box  # noqa
from lib_char import SK, ORDER, Body, held_box, held_phone, helmet_bike, helmet_half, helmet_retro
from lib_hero import courier_human, hero_cap, hero_bag
import lib_render as R

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
NO_RENDER = "--no-render" in ARGS
ONLY = ARGS[ARGS.index("--only") + 1].split(",") if "--only" in ARGS else None
ANIMS = ARGS[ARGS.index("--anims") + 1].split(",") if "--anims" in ARGS else None
SRC = os.path.join(BLEND, "tripo_src")
P = "mixamorig:"

# height (m, top of the head/hat) and rest angle of the upper arm from vertical (deg, wider for round bellies)
CHARS = {
    "courier_m": dict(h=1.74, arm=25),
    "courier_f": dict(h=1.68, arm=25),
    "mentor": dict(h=1.72, arm=33),
    "guard": dict(h=1.86, arm=27),
    "police": dict(h=1.84, arm=27),
    "cook": dict(h=1.76, arm=34),
    "thief": dict(h=1.70, arm=25),
    "oldman": dict(h=1.64, arm=27),
    "office": dict(h=1.78, arm=25),
    "student": dict(h=1.74, arm=25),
    "mom": dict(h=1.68, arm=25),
    "grandma": dict(h=1.52, arm=32),
    "tourist": dict(h=1.76, arm=29),
}
COURIERS = ("courier_m", "courier_f")


def vdir(a):
    return Vector(a).normalized()


def target_dirs(arm_deg):
    """Our rest directions (armature space, left side; right = mirrored x)."""
    a = math.radians(arm_deg)
    return {
        "Arm": Vector((math.sin(a), 0, -math.cos(a))),
        "ForeArm": Vector((math.sin(a * 0.82), 0, -math.cos(a * 0.82))),
        "Hand": Vector((math.sin(a * 0.65), 0, -math.cos(a * 0.65))),
        "UpLeg": Vector((0, 0, -1)),
        "Leg": Vector((0, 0, -1)),
    }


def import_tripo(name):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, name + ".glb"))
    new = [o for o in bpy.data.objects if o not in before]
    arm = next(o for o in new if o.type == "ARMATURE")
    meshes = [o for o in new if o.type == "MESH"]
    body = max(meshes, key=lambda o: len(o.data.vertices))
    for pb in arm.pose.bones:
        pb.custom_shape = None
    for o in meshes:
        if o is not body:
            bpy.data.objects.remove(o, do_unlink=True)
    return arm, body


def world_joint(arm, bn):
    return arm.matrix_world @ arm.pose.bones[P + bn].head


def normalize(arm, body, height):
    """Rotate to face -Y (left = +X), scale to height, feet at z=0, hips over the origin; apply transforms."""
    bpy.context.view_layer.update()
    lft = world_joint(arm, "LeftUpLeg") - world_joint(arm, "RightUpLeg")
    up = Vector((0, 0, 1))
    lft = (lft - lft.dot(up) * up).normalized()
    fwd = up.cross(lft)  # left=+X, up=+Z -> fwd=+Y ... we want the face at -Y
    toe = (world_joint(arm, "LeftToeBase") + world_joint(arm, "RightToeBase")) / 2 - \
        (world_joint(arm, "LeftFoot") + world_joint(arm, "RightFoot")) / 2
    toe.z = 0
    # facing direction: toes point forward. Our convention: forward = -Y.
    face = toe.normalized() if toe.length > 1e-4 else -fwd
    # build rotation: face -> -Y, left -> +X, up -> +Z
    lft = (lft - lft.dot(face) * face).normalized()
    rot = Matrix((lft, -face, up))  # rows: new x = left, new y = -face, new z = up
    rot = rot.to_4x4()
    # mesh world bbox after rotation
    dg = bpy.context.evaluated_depsgraph_get()
    ev = body.evaluated_get(dg)
    me = ev.to_mesh()
    pts = [rot @ (body.matrix_world @ v.co) for v in me.vertices]
    ev.to_mesh_clear()
    zmin = min(p.z for p in pts)
    zmax = max(p.z for p in pts)
    s = height / (zmax - zmin)
    hips = rot @ world_joint(arm, "Hips")
    T = Matrix.Scale(s, 4) @ Matrix.Translation(Vector((-hips.x, -hips.y, -zmin))) @ rot
    # detach mesh from any parent, transform both, apply
    for ob in (body, arm):
        mw = ob.matrix_world.copy()
        ob.parent = None
        ob.matrix_world = T @ mw
    for o in list(bpy.data.objects):
        if o.type == "EMPTY":
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.context.view_layer.update()
    for ob in (arm, body):
        bpy.ops.object.select_all(action="DESELECT")
        ob.select_set(True)
        bpy.context.view_layer.objects.active = ob
        bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    for m in body.modifiers:
        if m.type == "ARMATURE":
            m.object = arm
    bpy.context.view_layer.update()


def pose_to_rest(arm, arm_deg):
    """Rotate Tripo limbs so their directions match our rest pose, then bake the pose into the mesh."""
    td = target_dirs(arm_deg)
    chains = [("Arm", "ForeArm"), ("ForeArm", "Hand"), ("Hand", "HandMiddle1"), ("UpLeg", "Leg"), ("Leg", "Foot")]
    for side, sx in (("Left", 1), ("Right", -1)):
        for bn, child in chains:
            pb = arm.pose.bones.get(P + side + bn)
            cb = arm.pose.bones.get(P + side + child)
            if pb is None or cb is None:
                continue
            h = pb.head.copy()
            cur = (cb.head - h)
            if cur.length < 1e-5:
                continue
            t = td[bn].copy()
            t.x *= sx
            q = cur.normalized().rotation_difference(t)
            pb.matrix = Matrix.Translation(h) @ q.to_matrix().to_4x4() @ Matrix.Translation(-h) @ pb.matrix
            bpy.context.view_layer.update()


def bake_pose(body):
    bpy.ops.object.select_all(action="DESELECT")
    body.select_set(True)
    bpy.context.view_layer.objects.active = body
    for m in list(body.modifiers):
        if m.type == "ARMATURE":
            bpy.ops.object.modifier_apply(modifier=m.name)


def joints(arm):
    return dict((pb.name[len(P):], pb.head.copy()) for pb in arm.pose.bones if pb.name.startswith(P))


def our_layout(J, top):
    """Head/tail of our 20 bones from the Tripo joints (symmetrised)."""
    def mir(v):
        return Vector((-v.x, v.y, v.z))

    def sym(b):
        return (J["Left" + b] + mir(J["Right" + b])) / 2

    def c(v):
        return Vector((0, v.y, v.z))

    upz = (J["LeftUpLeg"].z + J["RightUpLeg"].z) / 2
    hips = Vector((0, J["Hips"].y, upz))
    sp = c(J["Spine"])
    if sp.z < upz + 0.05:
        sp.z = upz + 0.08
    ch = c(J["Spine2"])
    nk = c(J["Neck"])
    hd = c(J["Head"])
    out = {
        "root": (Vector((0, 0, 0)), Vector((0, 0, 0.12))),
        "hips": (hips, sp),
        "spine": (sp, ch),
        "chest": (ch, nk),
        "neck": (nk, hd),
        "head": (hd, Vector((0, hd.y, top))),
    }
    hand_end = "HandMiddle4" if "LeftHandMiddle4" in J else ("HandMiddle3" if "LeftHandMiddle3" in J else None)
    L = {}
    L["clavicle"] = (sym("Shoulder"), sym("Arm"))
    L["upper_arm"] = (sym("Arm"), sym("ForeArm"))
    L["forearm"] = (sym("ForeArm"), sym("Hand"))
    he = sym(hand_end) if hand_end else sym("Hand") + (sym("Hand") - sym("ForeArm")).normalized() * 0.12
    L["hand"] = (sym("Hand"), he)
    L["thigh"] = (sym("UpLeg"), sym("Leg"))
    L["shin"] = (sym("Leg"), sym("Foot"))
    toe = sym("Toe_End") if "LeftToe_End" in J else sym("ToeBase")
    L["foot"] = (sym("Foot"), toe)
    for b, (h, t) in L.items():
        out[b + "_L"] = (h, t)
        out[b + "_R"] = (mir(h), mir(t))
    return out


def build_rig(name, coll, lay):
    a = bpy.data.armatures.new(name + "_rig")
    ob = bpy.data.objects.new(name + "_rig", a)
    coll.objects.link(ob)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.context.view_layer.objects.active = ob
    bpy.ops.object.mode_set(mode="EDIT")
    for bn in ORDER:
        h, t = lay[bn]
        eb = a.edit_bones.new(bn)
        eb.head, eb.tail = h, t
        eb.roll = 0
        p = SK[bn][2]
        if p:
            eb.parent = a.edit_bones[p]
            eb.use_connect = False
    bpy.ops.object.mode_set(mode="OBJECT")
    for pb in ob.pose.bones:
        pb.rotation_mode = "QUATERNION"
    return ob


def our_bone(group):
    n = group[len(P):] if group.startswith(P) else group
    side = ""
    if n.startswith("Left"):
        side, n = "_L", n[4:]
    elif n.startswith("Right"):
        side, n = "_R", n[5:]
    if n.startswith("Hand"):
        return "hand" + side
    m = {"Hips": "hips", "Spine": "spine", "Spine1": "spine", "Spine2": "chest", "Neck": "neck", "Head": "head",
         "HeadTop_End": "head", "Shoulder": "clavicle", "Arm": "upper_arm", "ForeArm": "forearm", "UpLeg": "thigh",
         "Leg": "shin", "Foot": "foot", "ToeBase": "foot", "Toe_End": "foot"}
    b = m.get(n)
    if b is None:
        return "hips"
    return b + side if side else b


def remap_weights(body):
    """Merge Tripo groups into our bone groups; keep 4 strongest, normalised. Returns dominant bone per vertex."""
    names = [vg.name for vg in body.vertex_groups]
    tgt = [our_bone(n) for n in names]
    W = []
    for v in body.data.vertices:
        acc = {}
        for g in v.groups:
            if g.weight <= 0:
                continue
            b = tgt[g.group]
            acc[b] = acc.get(b, 0.0) + g.weight
        W.append(acc)
    body.vertex_groups.clear()
    vgs = dict((bn, body.vertex_groups.new(name=bn)) for bn in ORDER if bn != "root")
    dom = []
    for i, acc in enumerate(W):
        if not acc:
            acc = {"hips": 1.0}
        top = sorted(acc.items(), key=lambda kv: -kv[1])[:4]
        s = sum(w for _, w in top)
        for b, w in top:
            vgs[b].add([i], w / s, "REPLACE")
        dom.append(top[0][0])
    return dom


def bind(ob, rig):
    ob.parent = rig
    ob.matrix_parent_inverse = Matrix()
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = rig


def body_image(body):
    for m in body.data.materials:
        if m and m.use_nodes:
            for n in m.node_tree.nodes:
                if n.type == "TEX_IMAGE" and n.image:
                    return m, n.image
    return None, None


def tidy_material(name, body):
    m, img = body_image(body)
    if m is None:
        return
    m.name = "chr_" + name
    img.name = "chr_" + name
    bsdf = next((n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED"), None)
    if bsdf:
        for k, v in (("Metallic", 0.0), ("Roughness", 0.75)):
            inp = bsdf.inputs.get(k)
            if inp is not None:
                for l in list(inp.links):
                    m.node_tree.links.remove(l)
                inp.default_value = v
    # Tripo exports metal/rough as an extra texture: drop it (cartoon look, smaller download)
    for n in list(m.node_tree.nodes):
        if n.type == "TEX_IMAGE" and n.image is not img:
            m.node_tree.nodes.remove(n)


def rgb_to_hsv(c):
    r, g, b = c[..., 0], c[..., 1], c[..., 2]
    mx = np.max(c[..., :3], axis=-1)
    mn = np.min(c[..., :3], axis=-1)
    d = mx - mn + 1e-9
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    s = np.where(mx > 0, (mx - mn) / (mx + 1e-9), 0)
    return h, s, mx


def jacket_mask(name, body, dom):
    """Texture-space jacket mask for the in-game recolour (scripts/chars.gd, shaders/jacket.gdshader).
    Writes assets/characters/chr_<name>_mask.png: R = jacket (orange pixels on torso/arm faces), G = the pixel's
    brightness relative to the jacket's median (x0.8), so the shader keeps folds and shading under any colour."""
    m, img = body_image(body)
    if img is None:
        return
    w, h = img.size
    px = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)
    me = body.data
    me.calc_loop_triangles()
    ok_b = {"hips", "spine", "chest", "clavicle_L", "clavicle_R", "upper_arm_L", "upper_arm_R",
            "forearm_L", "forearm_R", "thigh_L", "thigh_R"}  # thighs: the jacket hem; trousers fail the hue test
    uvl = me.uv_layers.active.data
    region = np.zeros((h, w), dtype=bool)
    for tri in me.loop_triangles:
        bones = [dom[i] for i in tri.vertices]
        if sum(b in ok_b for b in bones) < 2:
            continue
        pts = np.array([uvl[li].uv[:] for li in tri.loops]) * np.array([w - 1, h - 1])
        x0, y0 = np.floor(pts.min(axis=0)).astype(int) - 2
        x1, y1 = np.ceil(pts.max(axis=0)).astype(int) + 2
        x0, y0 = max(x0, 0), max(y0, 0)
        x1, y1 = min(x1, w - 1), min(y1, h - 1)
        if x1 < x0 or y1 < y0:
            continue
        xs, ys = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a, b, c = pts
        d = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(d) < 1e-9:
            continue
        l1 = ((b[1] - c[1]) * (xs - c[0]) + (c[0] - b[0]) * (ys - c[1])) / d
        l2 = ((c[1] - a[1]) * (xs - c[0]) + (a[0] - c[0]) * (ys - c[1])) / d
        l3 = 1 - l1 - l2
        e = -0.08  # a little outside the triangle: covers the island padding
        inside = (l1 >= e) & (l2 >= e) & (l3 >= e)
        region[ys[inside], xs[inside]] = True
    hh, ss, vv = rgb_to_hsv(px)
    # jacket orange: saturation 0.6-0.8; skin of the same hue stays below ~0.5
    orange = (hh >= 0.0) & (hh <= 0.12) & (ss >= 0.53) & (vv >= 0.25)
    mask = region & orange

    def shift_or(a, r, op):  # square dilation (op=np.logical_or) / erosion (np.logical_and), radius r
        out = a.copy()
        for dy in range(-r, r + 1):
            for dx in range(-r, r + 1):
                out = op(out, np.roll(np.roll(a, dy, 0), dx, 1))
        return out
    # close small holes (highlights, stitches, shadowed folds) inside the jacket, never outside the body region
    mask = shift_or(shift_or(mask, 3, np.logical_or), 3, np.logical_and) & region
    if mask.sum() < 50:
        print("jacket: no pixels found", name)
        return
    lum = px[..., 0] * 0.299 + px[..., 1] * 0.587 + px[..., 2] * 0.114
    l0 = float(np.median(lum[mask]))
    out = np.zeros((h, w, 4), dtype=np.float32)
    out[..., 0] = mask
    out[..., 1] = np.clip(lum / max(l0, 1e-3) * 0.8, 0, 1)
    out[..., 3] = 1
    mi = bpy.data.images.new("chr_%s_mask" % name, w, h)
    mi.pixels.foreach_set(out.ravel())
    mi.filepath_raw = os.path.join(ASSETS, "characters", "chr_%s_mask.png" % name)
    mi.file_format = "PNG"
    mi.save()
    bpy.data.images.remove(mi)
    print("jacket mask px", int(mask.sum()), "median lum", l0)


def bbox(pts):
    a = np.array(pts)
    return a.min(axis=0), a.max(axis=0)


def verts_of(ob, groups):
    idx = set(ob.vertex_groups[g].index for g in groups if g in ob.vertex_groups)
    out = []
    for v in ob.data.vertices:
        if any(g.group in idx and g.weight > 0.5 for g in v.groups):
            out.append(tuple(ob.matrix_world @ v.co))
    return out


HATS = ("ACC_cap", "ACC_helmet_bike", "ACC_helmet_half", "ACC_helmet_retro")


def hat_shape_keys(body, hats, nh_min, nh_max):
    """Shape key 'fit_<hat>' per hat: head vertices (hair) poking out of the hat are pulled inside it.
    The game turns the key on while that hat is worn (Chars.fit_hats)."""
    from mathutils.bvhtree import BVHTree
    if body.data.shape_keys is None:
        body.shape_key_add(name="Basis", from_mix=False)
    hi = body.vertex_groups["head"].index
    nk = body.vertex_groups["neck"].index
    c0 = Vector(((nh_min[0] + nh_max[0]) / 2, (nh_min[1] + nh_max[1]) / 2,
                 nh_min[2] + 0.5 * (nh_max[2] - nh_min[2])))
    vids = [v.index for v in body.data.vertices
            if any(g.group in (hi, nk) and g.weight > 0.3 for g in v.groups)]
    for hat in hats:
        me = hat.data
        bvh = BVHTree.FromPolygons([v.co.copy() for v in me.vertices], [tuple(p.vertices) for p in me.polygons])
        zmin = min(v.co.z for v in me.vertices)
        sk = body.shape_key_add(name="fit_" + hat.name, from_mix=False)
        moved = 0
        for i in vids:
            p = body.data.vertices[i].co
            if p.z < zmin + 0.01:
                continue
            d = p - c0
            dist = d.length
            if dist < 1e-4:
                continue
            u = d / dist
            # the hat's outer shell = first face the ray leaves through (normal along the ray);
            # faces it enters through (the brim's underside, a closed bottom) are skipped
            o, travelled, shell = c0.copy(), 0.0, None
            for _ in range(8):
                hit = bvh.ray_cast(o, u, 1.0)
                if hit[0] is None:
                    break
                travelled += hit[3]
                if hit[1].dot(u) > 0:
                    shell = travelled
                    break
                o = hit[0] + u * 1e-4
                travelled += 1e-4
            if shell is not None and shell < dist + 0.012:
                sk.data[i].co = c0 + u * max(0.0, shell - 0.012)
                moved += 1
        print("fit", hat.name, "moved", moved)


def strap_verts(bag):
    """Indices of the vertices that belong to the bag's strap faces (material bag_strap)."""
    si = [i for i, m in enumerate(bag.data.materials) if m and m.name.startswith("bag_strap")]
    return set(v for p in bag.data.polygons if p.material_index in si for v in p.vertices)


def fit_straps(bag, body, rig):
    """Replace the bag's straps with flat bands lying on this body's jacket: out of the box, over the shoulder, down the
    chest, under the arm and back into the box, plus a chest strap. Their bone weights are copied from the jacket
    under them, so they stay on the shoulders in every pose (the box itself follows the chest bone)."""
    import bmesh
    from mathutils.bvhtree import BVHTree
    from mathutils.interpolate import poly_3d_calc
    drop = strap_verts(bag)
    bm = bmesh.new()
    bm.from_mesh(bag.data)
    bm.verts.ensure_lookup_table()
    bmesh.ops.delete(bm, geom=[bm.verts[i] for i in drop], context="VERTS")
    bm.to_mesh(bag.data)
    bm.free()
    mi = next(i for i, m in enumerate(bag.data.materials) if m and m.name.startswith("bag_strap"))
    bx0, bx1 = bbox([v.co for v in bag.data.vertices])
    # torso surface: no head, no pure sleeve faces except on the shoulders
    names = [vg.name for vg in body.vertex_groups]
    me = body.data
    vw = [dict((names[g.group], g.weight) for g in v.groups) for v in me.vertices]
    dom = [max(w, key=w.get) if w else "hips" for w in vw]
    sh = rig.data.bones["upper_arm_L"].head_local
    torso = {"hips", "spine", "chest", "clavicle_L", "clavicle_R", "thigh_L", "thigh_R"}  # thighs: the jacket hem
    faces = [tuple(p.vertices) for p in me.polygons
             if not any(dom[i] in ("head", "neck") for i in p.vertices)
             and (any(dom[i] in torso for i in p.vertices)
                  or all(abs(me.vertices[i].co.x) < sh.x and me.vertices[i].co.z > sh.z - 0.08 for i in p.vertices))]
    cos = [v.co.copy() for v in me.vertices]
    bvh = BVHTree.FromPolygons(cos, faces)

    def outer(o, d):  # the outermost surface point along the ray
        d = d.normalized()
        hit = bvh.ray_cast(o + d * 0.8, -d, 0.8)
        return hit[0]

    def skin(o, d):  # from inside: the first surface the ray leaves through (sleeves sunk into the side are skipped)
        d = d.normalized()
        o = o.copy()
        for _ in range(8):
            h, n, fi, dist = bvh.ray_cast(o, d, 0.6)
            if h is None or n.dot(d) > 0.1:
                return h
            o = h + d * 1e-4
        return None

    X = max(0.62 * sh.x, 0.112)  # clear of the collar
    zc = sh.z - 0.10
    front = outer(Vector((X, 0, zc)), Vector((0, -1, 0)))
    back = outer(Vector((X, 0, zc)), Vector((0, 1, 0)))
    yc = (front.y + back.y) / 2
    z_low = bx0[2] + 0.13
    print("straps", bag.name, "shoulder", tuple(sh), "X", X, "box", bx0, bx1, "front", front.y, "back", back.y)

    def smooth(pts, n):
        for _ in range(n):
            pts = [pts[0]] + [(pts[i - 1] + pts[i] * 2 + pts[i + 1]) / 4 for i in range(1, len(pts) - 1)] + [pts[-1]]
        return pts

    def resample(pts, step):
        out, acc = [pts[0].copy()], 0.0
        for a, b in zip(pts, pts[1:]):
            seg = (b - a).length
            t = step - acc
            while t <= seg:
                out.append(a.lerp(b, t / seg))
                t += step
            acc = (acc + seg) % step
        if (out[-1] - pts[-1]).length > step * 0.3:
            out.append(pts[-1].copy())
        return out

    def weights_at(p):
        q, n, fi, _ = bvh.find_nearest(p)
        vs = faces[fi]
        ws = poly_3d_calc([cos[i] for i in vs], q)
        acc = {}
        for i, k in zip(vs, ws):
            for b, w in vw[i].items():
                acc[b] = acc.get(b, 0.0) + w * k
        return acc

    def band(path, half_w, thick, lift):
        """path: points near the surface; both ends may leave it (into the box). Returns verts, faces, weights."""
        path = resample(smooth(path, 2), 0.025)
        nn, pp = [], []
        for p in path:
            q, n, fi, d = bvh.find_nearest(p)
            on = d < 0.03 and p.y < bx0[1] + 0.005
            pp.append(q + n * lift if on else p.copy())
            nn.append(n.copy())
        for _ in range(8):
            nn = [nn[0]] + [(nn[i - 1] + nn[i] * 2 + nn[i + 1]).normalized() for i in range(1, len(nn) - 1)] + [nn[-1]]
        pp = smooth(pp, 2)
        for i, p in enumerate(pp):  # smoothing must not sink the band into the jacket
            q, n, fi, d = bvh.find_nearest(p)
            depth = (p - q).dot(n)
            if d < 0.03 and depth < lift and p.y < bx0[1]:
                pp[i] = p + n * (lift - depth)
        V, F, W = [], [], []
        for i, p in enumerate(pp):
            t = (pp[min(i + 1, len(pp) - 1)] - pp[max(i - 1, 0)]).normalized()
            n = (nn[i] - t * nn[i].dot(t)).normalized()
            s = t.cross(n)
            w = weights_at(p)
            k = max(0.0, min(1.0, (p.y - (bx0[1] - 0.03)) / 0.03))  # rigid with the box where it enters it
            w = dict((b, x * (1 - k)) for b, x in w.items())
            w["chest"] = w.get("chest", 0.0) + k
            for a, b in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                V.append(p + s * (a * half_w) + n * (b * thick))
                W.append(w)
        for i in range(len(pp) - 1):
            a, b = i * 4, i * 4 + 4
            for j in range(4):
                F.append((a + j, a + (j + 1) % 4, b + (j + 1) % 4, b + j))
        e = len(V) - 4
        F += [(3, 2, 1, 0), (e, e + 1, e + 2, e + 3)]
        return V, F, W

    parts = []
    for sx in (1, -1):
        # over the shoulder: fan of rays in the slice x = X
        pts = [Vector((sx * X, bx0[1] + 0.05, sh.z - 0.05))]
        for k in range(0, 15):
            a = math.radians(35 + k * 10)
            h = outer(Vector((sx * X, yc, zc)), Vector((0, math.cos(a), math.sin(a))))
            if h is not None and h.y < bx0[1]:
                pts.append(h)
        z_top = pts[-1].z
        # down the chest and round the side, under the arm
        n = 14
        for k in range(1, n + 1):
            t = k / n
            z = z_top + (z_low - z_top) * min(1.0, t * 1.25)
            f = max(0.0, (t - 0.35) / 0.65)
            az = math.radians(-90 + 150 * f)  # -90 = forward, 0 = side, 60 = towards the box
            o = Vector((sx * X * (1 - f), yc, z))
            h = skin(o, Vector((sx * math.cos(az), math.sin(az), 0)))
            if h is None:
                print("straps: no jacket at", sx, round(z, 3), round(math.degrees(az)))
            elif h.y < bx0[1]:
                pts.append(h)
        pts.append(Vector((sx * min(abs(pts[-1].x), bx1[0] - 0.05), bx0[1] + 0.05, z_low)))
        parts.append(band(pts, 0.024, 0.007, 0.008))
    zs = zc - 0.03
    cp = [outer(Vector((X * (1 - k / 5), yc, zs)), Vector((0, -1, 0))) for k in range(0, 11)]
    parts.append(band([p for p in cp if p is not None], 0.012, 0.005, 0.006))
    # append to the bag mesh
    m0 = bag.data
    base = len(m0.vertices)
    bm = bmesh.new()
    bm.from_mesh(m0)
    dl = bm.verts.layers.deform.verify()
    for b in ORDER:
        if b != "root" and b not in bag.vertex_groups:
            bag.vertex_groups.new(name=b)
    gi = dict((vg.name, vg.index) for vg in bag.vertex_groups)
    for v, f, w in parts:
        bv = []
        for p, ww in zip(v, w):
            x = bm.verts.new(p)
            top = sorted(ww.items(), key=lambda kv: -kv[1])[:4]
            s = sum(k for _, k in top) or 1.0
            for b, k in top:
                if k > 1e-4:
                    x[dl][gi[b]] = k / s
            bv.append(x)
        for q in f:
            face = bm.faces.new([bv[i] for i in q])
            face.material_index = mi
            face.smooth = False
        bmesh.ops.recalc_face_normals(bm, faces=[fc for fc in bm.faces if fc.verts[0] in set(bv)])
    bm.to_mesh(m0)
    bm.free()
    print("straps verts", len(m0.vertices) - base)


def courier_gear(name, coll, rig, body):
    """Rebuild the old courier's cap, helmets, bag and held items and fit them to the new body."""
    spec = dict(BC.ROSTER[name])
    spec["extras"] = []
    old_rig, old_parts = courier_human(name + "_old", coll, dict(spec, top_m=mat("jacket_old", "turq")))
    old_body = old_parts[0]
    # old measurements
    oh = verts_of(old_body, ["head"])
    oh_min, oh_max = bbox(oh)
    B = Body(name + "_gear", coll)
    B.add(box("dummy", (0.01, 0.01, 0.01), (0, 0, 0.5), "black"), "hips")
    for f in (hero_cap("#22b8b0"), helmet_bike(), helmet_half(), helmet_retro(), hero_bag(), held_box(), held_phone()):
        f(B)
    gear = B.finish(old_rig)
    ob_back = verts_of(old_body, ["chest", "spine"])
    # new measurements
    nh = verts_of(body, ["head"])
    nh_min, nh_max = bbox(nh)
    nb = verts_of(body, ["chest", "spine"])
    # cranium (upper 35 % of the head, ears excluded): the hats are sized and centred on it
    def cranium(pts, lo, hi, q):  # new head: 2..98 % percentiles, so a ponytail does not inflate the skull
        z0 = lo[2] + 0.65 * (hi[2] - lo[2])
        a = np.array([tuple(p) for p in pts if p[2] >= z0])
        return Vector(np.percentile(a, q, axis=0)), Vector(np.percentile(a, 100 - q, axis=0))
    oc_min, oc_max = cranium(oh, oh_min, oh_max, 0)
    nc_min, nc_max = cranium(nh, nh_min, nh_max, 2)
    s_head = float((nc_max[0] - nc_min[0]) / (oc_max[0] - oc_min[0]))
    s_head = max(0.55, min(1.35, s_head)) * 1.14
    print("head old", oh_min, oh_max, "new", nh_min, nh_max, "s_head", s_head)
    oc = (oc_min + oc_max) / 2
    nc = (nc_min + nc_max) / 2
    hat_bottom = nh_min[2] + 0.565 * (nh_max[2] - nh_min[2])  # just above the eyebrows
    obd = old_rig.data.bones
    nbd = rig.data.bones
    new_clav = nbd["clavicle_L"].head_local.z
    old_clav = obd["clavicle_L"].head_local.z
    out = []
    for g in gear:
        if g.name.startswith(name + "_gear"):
            bpy.data.objects.remove(g, do_unlink=True)
            continue
        me = g.data
        bone = g.vertex_groups[0].name
        mw = g.matrix_world.copy()
        co = [mw @ v.co for v in me.vertices]
        if bone == "head":
            zb = min(p.z for p in co)
            new = [Vector((nc[0] + s_head * (p.x - oc[0]), nc[1] + s_head * (p.y - oc[1]),
                           hat_bottom + s_head * (p.z - zb))) for p in co]
        elif g.name == "ACC_bag":
            # the box only: the old straps were shaped for the old body, new ones are laid on the jacket below
            dz = new_clav - old_clav
            strap_v = strap_verts(g)
            boxv = [p for i, p in enumerate(co) if i not in strap_v]
            zlo = min(p.z for p in boxv) + dz
            zhi = max(p.z for p in boxv) + dz
            back_new = max([p[1] for p in nb if zlo <= p[2] <= zhi and abs(p[0]) < 0.2] or [0.15])
            dy = back_new - min(p.y for p in boxv) - 0.02  # pressed 2 cm into the soft jacket
            new = [Vector((p.x, p.y + dy, p.z + dz)) for p in co]
        else:
            Mo = obd[bone].matrix_local
            Mn = nbd[bone].matrix_local
            new = [Mn @ (Mo.inverted() @ p) for p in co]
        g.parent = None
        g.matrix_world = Matrix()
        for v, p in zip(me.vertices, new):
            v.co = p
        g.modifiers.clear()
        if g.name == "ACC_bag":
            fit_straps(g, body, rig)
        bind(g, rig)
        out.append(g)
    hat_shape_keys(body, [g for g in out if g.name in HATS], nh_min, nh_max)
    bpy.data.objects.remove(old_body, do_unlink=True)
    for o in old_parts[1:]:
        if o.name in bpy.data.objects:
            bpy.data.objects.remove(o, do_unlink=True)
    bpy.data.objects.remove(old_rig, do_unlink=True)
    return out


def build_one(name, cfg):
    reset()
    std_mats()
    R.setup_render((360, 420))
    R.world("#d9dde2")
    R.sun(energy=3.0)
    R.ground_plane(color="#c9ccd1")
    coll = collection(name)
    arm, body = import_tripo(name)
    normalize(arm, body, cfg["h"])
    pose_to_rest(arm, cfg["arm"])
    bake_pose(body)
    J = joints(arm)
    top = max((v.co.z for v in body.data.vertices))
    lay = our_layout(J, top)
    bpy.data.objects.remove(arm, do_unlink=True)
    for c in list(body.users_collection):
        c.objects.unlink(body)
    coll.objects.link(body)
    body.name = name + "_body"
    rig = build_rig(name, coll, lay)
    dom = remap_weights(body)
    bind(body, rig)
    tidy_material(name, body)
    meshes = [body]
    if name in COURIERS:
        jacket_mask(name, body, dom)
        meshes += courier_gear(name, coll, rig, body)
    lib = [x for x in BC.LIB if (ANIMS is None or x[0] in ANIMS)]
    for an, frames, fn, loop in lib:
        BC.make_action(rig, an, frames, fn, loop)
    return rig, meshes


def main():
    speeds = {}
    for name, cfg in CHARS.items():
        if ONLY and name not in ONLY:
            continue
        if not os.path.exists(os.path.join(SRC, name + ".glb")):
            print("skip (no source)", name)
            continue
        rig, meshes = build_one(name, cfg)
        if name == "courier_m":
            for an, fr in BC.SPEED_ANIMS.items():
                if ANIMS is None or an in ANIMS:
                    speeds[an] = BC.measure_speed(rig, an, fr)
        body_sk = next((m.data.shape_keys for m in meshes if m.data.shape_keys), None)

        def fit_key(acc):  # Godot turns the matching key on (Chars.fit_hats); exported weights stay 0
            if body_sk:
                for k in body_sk.key_blocks[1:]:
                    k.value = 1.0 if k.name == "fit_" + acc else 0.0
        fit_key("")
        BC.export_char(rig, os.path.join(ASSETS, "characters", name + ".gltf"))
        print("built", name, "tris", sum(len(m.data.loop_triangles) or 0 for m in meshes))
        if not NO_RENDER:
            fit_key("ACC_cap")
            BC.render_char(rig, meshes, name)
            if name in COURIERS:  # close-ups of the fitted cap and helmet
                for acc in ("ACC_cap", "ACC_helmet_bike"):
                    for m in meshes:
                        m.hide_render = m.name.startswith(("ACC_", "HELD_")) and m.name != acc
                    fit_key(acc)
                    for vn, loc in (("front", (0, -1.6, 1.5)), ("side", (-1.6, 0, 1.5))):
                        R.camera(loc=loc, target=(0, 0, 1.45), lens=60)
                        R.render(os.path.join(RENDERS, "characters", "%s_%s_%s.png" % (name, acc, vn)))
        if name == "courier_m":
            bpy.ops.wm.save_as_mainfile(filepath=os.path.join(BLEND, "characters_tripo_courier_m.blend"))
    if speeds:
        p = os.path.join(ASSETS, "characters", "anim_speeds.json")
        d = json.load(open(p))
        d["speeds_mps"].update(speeds)
        json.dump(d, open(p, "w"), indent=1)
        print("speeds", speeds)
    print("DONE")


if __name__ == "__main__":
    main()
