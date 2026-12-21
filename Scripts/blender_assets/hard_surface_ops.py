"""Senior hard-surface bmesh utilities for Starfall spacecraft in Blender 5.3.

Every builder works in **RealityKit coordinates** (X=starboard, Y=up, -Z=forward)
and automatically converts each vertex to Blender Z-up/-Y-forward space via `rk()`:
  rk(x, y, z) -> (x, z, y)
so exporting with `convert_orientation=True, export_global_forward_selection='NEGATIVE_Z',
export_global_up_selection='Y'` yields exact RealityKit coordinates & anchors!
"""

import math
from typing import List, Optional, Sequence, Tuple
import bpy
import bmesh
from mathutils import Vector, Matrix


def rk(x: float, y: float, z: float) -> Vector:
    """Convert RealityKit (x right, y up, -z fwd) -> Blender (x right, +y fwd, z up).

    Verified against Blender 5.3 usd_export (upAxis=Y, root rotateXYZ=(-90,0,0)):
      (x, -z, y) -> (x, y, +z) in RealityKit! Right-handed (det = +1).
    """
    return Vector((x, -z, y))


def ensure_collection(name: str) -> bpy.types.Collection:
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def apply_box_uv(bm: bmesh.types.BMesh, scale: float = 0.35) -> None:
    """Triplanar box-projected UVs with zero stretching on hard-surface armor plates."""
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_mesh(
    name: str,
    bm: bmesh.types.BMesh,
    material: bpy.types.Material,
    collection: bpy.types.Collection,
    bevel_width: float = 0.0,
    bevel_segments: int = 1,
    sharp_angle_deg: float = 34.0,
    uv_scale: float = 0.45,
) -> bpy.types.Object:
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0 and len(bm.edges) > 0:
        thresh = math.radians(24.0)
        sharp_edges = [
            e for e in bm.edges
            if len(e.link_faces) == 2 and e.calc_face_angle(0.0) > thresh
        ]
        if sharp_edges:
            bmesh.ops.bevel(
                bm,
                geom=sharp_edges,
                offset=bevel_width,
                segments=bevel_segments,
                profile=0.5,
                affect="EDGES",
                clamp_overlap=True,
            )
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    apply_box_uv(bm, scale=uv_scale)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    # Smooth shading paired with EdgeSplit modifier keeps curved nozzles sleek and armor razor-crisp
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()

    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(material)
    collection.objects.link(obj)

    es = obj.modifiers.new("EdgeSplit", type="EDGE_SPLIT")
    es.use_edge_angle = True
    es.split_angle = math.radians(sharp_angle_deg)
    return obj


# --- Cross-section ring generators (returned in RealityKit coordinates) ---

def oct_ring(
    z: float,
    y: float,
    rx: float,
    ry_top: float,
    ry_bot: float,
    top_flat: float = 0.58,
    bot_flat: float = 0.64,
    x_offset: float = 0.0,
) -> List[Tuple[float, float, float]]:
    """Chamfered 8-point aerospace fuselage cross-section."""
    return [
        (x_offset - rx * top_flat, y + ry_top, z),
        (x_offset + rx * top_flat, y + ry_top, z),
        (x_offset + rx, y + ry_top * 0.25, z),
        (x_offset + rx, y - ry_bot * 0.25, z),
        (x_offset + rx * bot_flat, y - ry_bot, z),
        (x_offset - rx * bot_flat, y - ry_bot, z),
        (x_offset - rx, y - ry_bot * 0.25, z),
        (x_offset - rx, y + ry_top * 0.25, z),
    ]


def chine_ring(
    z: float,
    y: float,
    rx: float,
    ry_top: float,
    ry_bot: float,
    shoulder_x: float = 0.62,
    chine_y: float = 0.0,
    x_offset: float = 0.0,
) -> List[Tuple[float, float, float]]:
    """10-point angular stealth/naval cross-section with crisp side chines."""
    return [
        (x_offset - rx * shoulder_x * 0.68, y + ry_top, z),
        (x_offset + rx * shoulder_x * 0.68, y + ry_top, z),
        (x_offset + rx * shoulder_x, y + ry_top * 0.62, z),
        (x_offset + rx, y + chine_y + 0.03, z),
        (x_offset + rx * 0.94, y + chine_y - ry_bot * 0.40, z),
        (x_offset + rx * 0.62, y - ry_bot, z),
        (x_offset - rx * 0.62, y - ry_bot, z),
        (x_offset - rx * 0.94, y + chine_y - ry_bot * 0.40, z),
        (x_offset - rx, y + chine_y + 0.03, z),
        (x_offset - rx * shoulder_x, y + ry_top * 0.62, z),
    ]


def hex_wing_ring(
    x: float,
    y: float,
    z_front: float,
    z_back: float,
    thick: float,
) -> List[Tuple[float, float, float]]:
    """Sharp supersonic airfoil-wedge cross-section at station X."""
    z_mid_f = z_front + (z_back - z_front) * 0.24
    z_mid_b = z_front + (z_back - z_front) * 0.78
    return [
        (x, y, z_front),
        (x, y + thick, z_mid_f),
        (x, y + thick * 0.85, z_mid_b),
        (x, y, z_back),
        (x, y - thick * 0.65, z_mid_b),
        (x, y - thick * 0.72, z_mid_f),
    ]


def rect_ring_z(cx: float, cy: float, z: float, sx: float, sy: float) -> List[Tuple[float, float, float]]:
    hx, hy = sx * 0.5, sy * 0.5
    return [
        (cx - hx, cy + hy, z),
        (cx + hx, cy + hy, z),
        (cx + hx, cy - hy, z),
        (cx - hx, cy - hy, z),
    ]


# --- BMesh Geometry Primitives ---

def add_loft(bm: bmesh.types.BMesh, rings: Sequence[Sequence[Tuple[float, float, float]]], cap: bool = True) -> None:
    if len(rings) < 2:
        return
    n = len(rings[0])
    vrings = [[bm.verts.new(rk(*p)) for p in ring] for ring in rings]
    for r in range(len(vrings) - 1):
        a, b = vrings[r], vrings[r + 1]
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
    if cap:
        bm.faces.new(list(reversed(vrings[0])))
        bm.faces.new(vrings[-1])


def add_mirrored_loft(bm: bmesh.types.BMesh, rings: Sequence[Sequence[Tuple[float, float, float]]], cap: bool = True) -> None:
    add_loft(bm, rings, cap=cap)
    mirrored = [[(-p[0], p[1], p[2]) for p in ring] for ring in rings]
    # Keep reversed winding so recalc_face_normals stays crisp
    add_loft(bm, list(reversed(mirrored)), cap=cap)


def add_box(
    bm: bmesh.types.BMesh,
    center: Tuple[float, float, float],
    size: Tuple[float, float, float],
    rot_euler_rk: Tuple[float, float, float] = (0.0, 0.0, 0.0),
) -> None:
    """Add an oriented box in RealityKit space (rotation in radians: pitch X, yaw Y, roll Z)."""
    sx, sy, sz = size
    cx, cy, cz = center
    mat_scale = Matrix.Diagonal((sx, sz, sy, 1.0))  # swap Y/Z for Blender mapping
    # Build rotation in RK frame and transform basis
    rx, ry, rz = rot_euler_rk
    rot_m = (
        Matrix.Rotation(ry, 4, "Z")   # RK yaw Y -> Blender +Z
        @ Matrix.Rotation(rx, 4, "X")  # RK pitch X -> Blender +X
        @ Matrix.Rotation(-rz, 4, "Y") # RK roll Z -> Blender -Y
    )
    mat_t = Matrix.Translation(rk(cx, cy, cz))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat_t @ rot_m @ mat_scale)


def add_tube(
    bm: bmesh.types.BMesh,
    p0: Tuple[float, float, float],
    p1: Tuple[float, float, float],
    r0: float,
    r1: float,
    sides: int = 16,
    cap: bool = True,
) -> None:
    v0 = rk(*p0)
    v1 = rk(*p1)
    axis = v1 - v0
    length = axis.length
    if length < 1e-5:
        return
    z_dir = axis.normalized()
    up = Vector((0, 0, 1)) if abs(z_dir.z) < 0.9 else Vector((1, 0, 0))
    x_dir = up.cross(z_dir).normalized()
    y_dir = z_dir.cross(x_dir).normalized()

    r_start, r_end = [], []
    for i in range(sides):
        ang = 2.0 * math.pi * i / sides
        ca, sa = math.cos(ang), math.sin(ang)
        dir_v = x_dir * ca + y_dir * sa
        r_start.append(bm.verts.new(v0 + dir_v * r0))
        r_end.append(bm.verts.new(v1 + dir_v * r1))

    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new((r_start[i], r_start[j], r_end[j], r_end[i]))
    if cap:
        bm.faces.new(list(reversed(r_start)))
        bm.faces.new(r_end)


def add_detailed_thruster(
    armor_bm: bmesh.types.BMesh,
    frame_bm: bmesh.types.BMesh,
    ceramic_bm: bmesh.types.BMesh,
    glow_bm: bmesh.types.BMesh,
    x: float,
    y: float,
    z_start: float,
    z_exit: float,
    shroud_r: float,
    bell_r: float,
    sides: int = 18,
    cooling_vanes: int = 6,
) -> None:
    """Multi-part armored fusion drive nacelle: shroud, ribbed collar, flared ceramic bell, cooling vanes & plasma core."""
    # Outer armored nacelle housing
    add_tube(armor_bm, (x, y, z_start), (x, y, z_exit - 0.56), shroud_r * 1.04, shroud_r, sides=10)
    # Recessed intake / cooling collar ring
    add_tube(frame_bm, (x, y, z_exit - 0.62), (x, y, z_exit - 0.42), shroud_r * 1.09, shroud_r * 1.07, sides=12)
    # Outer ceramic reaction nozzle bell (OPEN bore so plasma core shines brightly from inside!)
    add_tube(ceramic_bm, (x, y, z_exit - 0.50), (x, y, z_exit - 0.14), bell_r * 0.78, bell_r * 0.96, sides=sides, cap=False)
    add_tube(ceramic_bm, (x, y, z_exit - 0.14), (x, y, z_exit), bell_r * 0.96, bell_r * 1.05, sides=sides, cap=False)
    # Inner nozzle wall lip returning cleanly to plasma throat
    add_tube(ceramic_bm, (x, y, z_exit), (x, y, z_exit - 0.36), bell_r * 0.88, bell_r * 0.66, sides=sides, cap=False)
    # Radial gimbal cooling vanes around nozzle collar
    for i in range(cooling_vanes):
        ang = 2.0 * math.pi * i / cooling_vanes
        vx = x + math.cos(ang) * (bell_r * 1.04)
        vy = y + math.sin(ang) * (bell_r * 1.04)
        add_box(frame_bm, (vx, vy, z_exit - 0.30), (0.055, 0.12, 0.40), rot_euler_rk=(0.0, 0.0, ang))
    # Bright glowing fusion plasma throat & inner exhaust ring clearly visible inside bell opening
    add_tube(glow_bm, (x, y, z_exit - 0.38), (x, y, z_exit - 0.18), bell_r * 0.64, bell_r * 0.70, sides=18, cap=True)


def add_rcs_pod(frame_bm: bmesh.types.BMesh, glow_bm: bmesh.types.BMesh, pos: Tuple[float, float, float], scale: float = 1.0) -> None:
    """Compact vernier RCS quad block (signature Expanse hard-sci-fi detail)."""
    x, y, z = pos
    add_box(frame_bm, (x, y, z), (0.20 * scale, 0.14 * scale, 0.24 * scale))
    add_box(glow_bm, (x, y + 0.075 * scale, z), (0.06 * scale, 0.02 * scale, 0.06 * scale))


def add_truss_beam(
    frame_bm: bmesh.types.BMesh,
    p0: Tuple[float, float, float],
    p1: Tuple[float, float, float],
    radius: float = 0.055,
    sides: int = 6,
) -> None:
    add_tube(frame_bm, p0, p1, radius, radius, sides=sides)
