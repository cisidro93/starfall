"""Starfall Hero Planetary USDZ Builder (Blender 5.3 -> RealityKit USDZ + Terminator Renders).

Builds 4 cinematic hard-sci-fi planetary models normalized to radius = 1.0 m:
  1. planet_terran.usdz      (Continents, ocean specular, night city lights, wispy cloud shell)
  2. planet_gas_ringed.usdz  (Banded gas giant + tilted double-sided Cassini annular ring mesh)
  3. planet_volcanic.usdz    (Charred basalt crust + glowing molten magma tectonic rifts)
  4. planet_moon.usdz        (Maria basins + multi-scale impact craters)
"""

import json
import math
import sys
from pathlib import Path
from typing import Dict, List

import bpy
import bmesh
from mathutils import Vector, Matrix

SCRIPT_DIR = Path(__file__).resolve().parent
if str(SCRIPT_DIR) not in sys.path:
    sys.path.insert(0, str(SCRIPT_DIR))

from world_textures import generate_world_textures
from starfall_materials import _load_image
from hard_surface_ops import rk, ensure_collection

REPO_ROOT = SCRIPT_DIR.parent.parent
MODELS_DIR = REPO_ROOT / "StarfallApp" / "Models"
TEX_CACHE_DIR = SCRIPT_DIR / "_tex_cache"


def _make_uv_sphere(name: str, radius: float, segs: int, rings: int, mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=segs, v_segments=rings, radius=radius)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        # Handle seam wrap cleanly so longitude 0/1 doesn't stretch across the sphere
        us = []
        for loop in face.loops:
            co = loop.vert.co.normalized()
            u = (math.atan2(co.y, co.x) / (2.0 * math.pi)) + 0.5
            v = 0.5 + math.asin(max(-1.0, min(1.0, co.z))) / math.pi
            us.append(u)
            loop[uv_layer].uv = (u, v)
        if max(us) - min(us) > 0.5:
            for loop in face.loops:
                u, v = loop[uv_layer].uv
                if u < 0.5:
                    loop[uv_layer].uv = (u + 1.0, v)
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def _make_annular_ring(name: str, inner_r: float, outer_r: float, segs: int, mat: bpy.types.Material, col: bpy.types.Collection) -> bpy.types.Object:
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    tilt = Matrix.Rotation(math.radians(22.0), 4, "X") @ Matrix.Rotation(math.radians(12.0), 4, "Y")
    inner_v, outer_v = [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        inner_v.append(bm.verts.new(tilt @ Vector((ca * inner_r, sa * inner_r, 0.0))))
        outer_v.append(bm.verts.new(tilt @ Vector((ca * outer_r, sa * outer_r, 0.0))))
    for i in range(segs):
        j = (i + 1) % segs
        v0 = i / segs
        v1 = (i + 1) / segs
        f = bm.faces.new((inner_v[i], outer_v[i], outer_v[j], inner_v[j]))
        uvs = [(0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1)]
        for loop, uv in zip(f.loops, uvs):
            loop[uv_layer].uv = uv
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    col.objects.link(obj)
    return obj


def _planet_mat(name: str, alb: str, rgh: str = None, nrm: str = None, em: str = None, em_str: float = 0.0, alpha_from_alb: bool = False, rgh_val: float = 0.85, met_val: float = 0.02, nrm_str: float = 0.9) -> bpy.types.Material:
    mat = bpy.data.materials.new(name)
    if mat.node_tree is None:
        mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    i_a = nt.nodes.new("ShaderNodeTexImage")
    i_a.image = _load_image(alb, "sRGB")
    nt.links.new(i_a.outputs["Color"], bsdf.inputs["Base Color"])
    if alpha_from_alb:
        nt.links.new(i_a.outputs["Alpha"], bsdf.inputs["Alpha"])

    bsdf.inputs["Metallic"].default_value = met_val
    if rgh:
        i_r = nt.nodes.new("ShaderNodeTexImage")
        i_r.image = _load_image(rgh, "Non-Color")
        nt.links.new(i_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = rgh_val

    if nrm:
        i_n = nt.nodes.new("ShaderNodeTexImage")
        i_n.image = _load_image(nrm, "Non-Color")
        nm = nt.nodes.new("ShaderNodeNormalMap")
        nm.inputs["Strength"].default_value = nrm_str
        nt.links.new(i_n.outputs["Color"], nm.inputs["Color"])
        nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])

    if em and em_str > 0.0:
        i_e = nt.nodes.new("ShaderNodeTexImage")
        i_e.image = _load_image(em, "sRGB")
        nt.links.new(i_e.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = em_str
    return mat


def _build_planet(name: str, wtex: Dict[str, str], col: bpy.types.Collection) -> List[bpy.types.Object]:
    objs: List[bpy.types.Object] = []
    if name == "planet_terran":
        m = _planet_mat("TerranSurface", wtex["terran_albedo"], rgh=wtex["terran_roughness"], nrm=wtex["terran_normal"], em=wtex["terran_emissive"], em_str=2.2, nrm_str=0.85)
        objs.append(_make_uv_sphere("TerranGlobe", 1.0, 64, 32, m, col))
        cm = _planet_mat("TerranClouds", wtex["terran_clouds"], alpha_from_alb=True, rgh_val=0.92, met_val=0.0)
        objs.append(_make_uv_sphere("TerranClouds", 1.018, 56, 28, cm, col))
    elif name == "planet_gas_ringed":
        m = _planet_mat("GasGiantSurface", wtex["gas_albedo"], rgh_val=0.78, met_val=0.0)
        objs.append(_make_uv_sphere("GasGiantGlobe", 1.0, 64, 32, m, col))
        rm = _planet_mat("PlanetaryRings", wtex["ring_rgba"], alpha_from_alb=True, rgh_val=0.68, met_val=0.04)
        objs.append(_make_annular_ring("PlanetaryRings", 1.32, 2.38, 96, rm, col))
    elif name == "planet_volcanic":
        m = _planet_mat("VolcanicSurface", wtex["volcanic_albedo"], rgh=wtex["volcanic_roughness"], nrm=wtex["volcanic_normal"], em=wtex["volcanic_emissive"], em_str=5.5, nrm_str=1.0)
        objs.append(_make_uv_sphere("VolcanicGlobe", 1.0, 64, 32, m, col))
    elif name == "planet_moon":
        m = _planet_mat("MoonSurface", wtex["moon_albedo"], nrm=wtex["moon_normal"], rgh_val=0.95, met_val=0.0, nrm_str=1.05)
        objs.append(_make_uv_sphere("MoonGlobe", 1.0, 64, 32, m, col))
    return objs


def _render_planet(name: str, render_dir: Path) -> str:
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 48
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.025
    try:
        scene.cycles.use_denoising = False
    except Exception:
        pass
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.exposure = 0.15

    world = bpy.data.worlds.new("SpaceVoid")
    scene.world = world
    if world.node_tree is None:
        world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    bg.inputs["Color"].default_value = (0.004, 0.006, 0.012, 1.0)
    bg.inputs["Strength"].default_value = 0.6

    # Dramatic hard-space sun key light carving a razor terminator + tiny cool rim
    sun_d = bpy.data.lights.new("Sun", type="SUN")
    sun_d.energy = 6.2
    sun_d.angle = math.radians(0.6)
    sun_d.color = (1.0, 0.96, 0.89)
    sun_o = bpy.data.objects.new("Sun", sun_d)
    sun_o.location = rk(8.0, 2.5, 4.2)
    sun_o.rotation_euler = (Vector((0, 0, 0)) - sun_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(sun_o)

    rim_d = bpy.data.lights.new("Rim", type="AREA")
    rim_d.energy = 12.0
    rim_d.size = 4.0
    rim_d.color = (0.45, 0.68, 1.0)
    rim_o = bpy.data.objects.new("Rim", rim_d)
    rim_o.location = rk(-5.0, 1.5, -4.5)
    rim_o.rotation_euler = (Vector((0, 0, 0)) - rim_o.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(rim_o)

    cam_d = bpy.data.cameras.new("Cam")
    cam_d.lens = 50.0
    cam = bpy.data.objects.new("Cam", cam_d)
    if name == "planet_gas_ringed":
        cam.location = rk(2.4, 2.05, 8.2)
    else:
        cam.location = rk(0.0, 0.25, 4.35)
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam)
    scene.camera = cam

    out = render_dir / f"{name}_hero.png"
    scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)
    return str(out)


def _count_tris(objs: List[bpy.types.Object]) -> int:
    deps = bpy.context.evaluated_depsgraph_get()
    total = 0
    for o in objs:
        ev = o.evaluated_get(deps)
        m = ev.to_mesh()
        m.calc_loop_triangles()
        total += len(m.loop_triangles)
        ev.to_mesh_clear()
    return total


def main() -> int:
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    render_dir = Path(argv[0]) if argv else (REPO_ROOT / "Scripts" / "blender_assets" / "_renders")
    planets = argv[1:] if len(argv) > 1 else ["planet_terran", "planet_gas_ringed", "planet_volcanic", "planet_moon"]
    render_dir.mkdir(parents=True, exist_ok=True)
    MODELS_DIR.mkdir(parents=True, exist_ok=True)

    bpy.ops.wm.read_factory_settings(use_empty=True)
    wtex = generate_world_textures(str(TEX_CACHE_DIR))

    report_path = SCRIPT_DIR / "build_report.json"
    report = json.loads(report_path.read_text(encoding="utf-8")) if report_path.is_file() else {}

    for name in planets:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        col = ensure_collection(name)
        objs = _build_planet(name, wtex, col)
        tris = _count_tris(objs)

        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        usdz_path = MODELS_DIR / f"{name}.usdz"
        bpy.ops.wm.usd_export(
            filepath=str(usdz_path),
            selected_objects_only=True,
            convert_orientation=True,
            export_global_forward_selection="NEGATIVE_Z",
            export_global_up_selection="Y",
            meters_per_unit=1.0,
            export_materials=True,
            generate_preview_surface=True,
            export_textures_mode="NEW",
            triangulate_meshes=True,
            usdz_downscale_size="512",
            export_uvmaps=True,
            export_normals=True,
        )

        render_path = _render_planet(name, render_dir)
        size_b = usdz_path.stat().st_size
        report[name] = {"tris": tris, "size_bytes": size_b, "renders": [render_path]}
        print(f"[BUILT] {name}: {tris} tris, {size_b / 1024.0:.1f} KB -> {usdz_path.name}")

    report_path.write_text(json.dumps(report, indent=2), encoding="utf-8")
    return 0


if __name__ == "__main__":
    sys.exit(main())
