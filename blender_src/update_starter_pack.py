import bpy
import bmesh
import os

os.chdir(r"C:\MyVibeGame")
blend_path = os.path.abspath("blender_src/starter_pack.blend")
print(f"Opening {blend_path}")
bpy.ops.wm.open_mainfile(filepath=blend_path)

# Clear existing mesh objects
for o in list(bpy.data.objects):
    if o.type == 'MESH':
        bpy.data.objects.remove(o, do_unlink=True)

def hex_to_linear(hex_str, alpha=1.0):
    hex_str = hex_str.lstrip('#')
    r = int(hex_str[0:2], 16) / 255.0
    g = int(hex_str[2:4], 16) / 255.0
    b = int(hex_str[4:6], 16) / 255.0
    def s2l(c):
        return c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4
    return (s2l(r), s2l(g), s2l(b), alpha)

colors = {
    "Mat_Sandstone": "#D2B48C",
    "Mat_KidTunic": "#2A9D8F",
    "Mat_BinGreen": "#4A7C59",
    "Mat_BenchWood": "#6B4226",
    "Mat_TrimAccent": "#E76F51"
}

def get_material(mat_name):
    mat = bpy.data.materials.get(mat_name)
    if not mat:
        mat = bpy.data.materials.new(name=mat_name)
def create_bench():
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.45))
    obj = bpy.context.active_object
    obj.name = "prop_bench"
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=bm.verts[:], context='VERTS')
    
    # 3 seat slats
    for y in [-0.18, 0.0, 0.18]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((0.0, y, 0.46)) @ bpy.mathutils.Matrix.Scale(1.8, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.16, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.05, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
        
    # 2 backrest slats
    for z in [0.65, 0.80]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((0.0, -0.26, z)) @ bpy.mathutils.Matrix.Scale(1.8, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.06, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.10, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
        
    # 4 legs
    for x in [-0.8, 0.8]:
        for y in [-0.2, 0.2]:
            bmesh.ops.create_cube(bm, size=1.0)
            tr = bpy.mathutils.Matrix.Translation((x, y, 0.225)) @ bpy.mathutils.Matrix.Scale(0.08, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.08, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.45, 4, (0,0,1))
            bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
            
    # End braces
    for x in [-0.8, 0.8]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((x, 0.0, 0.45)) @ bpy.mathutils.Matrix.Scale(0.06, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.5, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.06, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])

    bm.to_mesh(mesh)
    bm.free()
    
    obj.data.materials.clear()
    obj.data.materials.append(get_material("Mat_BenchWood"))
    obj.data.materials.append(get_material("Mat_TrimAccent"))
    return obj

    mat.use_nodes = True
    nodes = mat.node_tree.nodes
def create_trash_bin():
    bpy.ops.mesh.primitive_cylinder_add(radius1=0.28, radius2=0.22, depth=0.85, location=(0,0,0.425))
    obj = bpy.context.active_object
    obj.name = "prop_trash_bin"
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.create_torus(bm, major_radius=0.26, minor_radius=0.03, major_segments=16, minor_segments=8)
    tr = bpy.mathutils.Matrix.Translation((0,0,0.85))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-128:])
    bm.to_mesh(mesh)
    bm.free()
    
    obj.data.materials.clear()
    obj.data.materials.append(get_material("Mat_BinGreen"))
    obj.data.materials.append(get_material("Mat_TrimAccent"))
    return obj

def create_courtyard_ground():
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0,0,0.1))
    obj = bpy.context.active_object
    obj.name = "env_courtyard_ground"
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=bm.verts[:], context='VERTS')
    
    # Slab
    bmesh.ops.create_cube(bm, size=1.0)
    tr = bpy.mathutils.Matrix.Translation((0,0,0.1)) @ bpy.mathutils.Matrix.Scale(20.0, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(20.0, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.2, 4, (0,0,1))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
    
    # Inset paving border
    bmesh.ops.create_cube(bm, size=1.0)
    tr = bpy.mathutils.Matrix.Translation((0,0,0.21)) @ bpy.mathutils.Matrix.Scale(18.0, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(18.0, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.02, 4, (0,0,1))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
    
    # Walls
    for y_pos in [-9.75, 9.75]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((0, y_pos, 0.4)) @ bpy.mathutils.Matrix.Scale(20.0, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.5, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.8, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
    for x_pos in [-9.75, 9.75]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((x_pos, 0, 0.4)) @ bpy.mathutils.Matrix.Scale(0.5, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(19.0, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.8, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
        
    # Pillars
    for cx in [-9.6, 9.6]:
        for cy in [-9.6, 9.6]:
            bmesh.ops.create_cube(bm, size=1.0)
            tr = bpy.mathutils.Matrix.Translation((cx, cy, 0.5)) @ bpy.mathutils.Matrix.Scale(0.8, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.8, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(1.0, 4, (0,0,1))
            bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])

    bm.to_mesh(mesh)
    bm.free()
    
    obj.data.materials.clear()
    obj.data.materials.append(get_material("Mat_Sandstone"))
    obj.data.materials.append(get_material("Mat_TrimAccent"))
    return obj

def create_kid_proxy():
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0,0,0.775))
    obj = bpy.context.active_object
    obj.name = "char_kid_proxy"
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=bm.verts[:], context='VERTS')
    
    # Torso
    bmesh.ops.create_cube(bm, size=1.0)
    tr = bpy.mathutils.Matrix.Translation((0, 0, 0.65)) @ bpy.mathutils.Matrix.Scale(0.45, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.3, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.6, 4, (0,0,1))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])
    
    # Head & Cap
    bmesh.ops.create_uv_sphere(u_segments=16, ring_segments=12, radius=0.18)
    tr = bpy.mathutils.Matrix.Translation((0, 0, 1.35))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-226:])
    
    bmesh.ops.create_uv_sphere(u_segments=12, ring_segments=8, radius=0.19)
    tr = bpy.mathutils.Matrix.Translation((0, 0, 1.40)) @ bpy.mathutils.Matrix.Scale(1.0, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(1.0, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.7, 4, (0,0,1))
    bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-106:])
    
    # Arms
    for sign in [-1, 1]:
        bmesh.ops.create_cylinder(radius=0.07, depth=0.5, cap_tris=False, segments=12)
        tr = bpy.mathutils.Matrix.Translation((sign * 0.32, 0, 0.75)) @ bpy.mathutils.Matrix.Rotation(1.5708, 4, (0,1,0))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-26:])
        
    # Legs
    for sign in [-1, 1]:
        bmesh.ops.create_cube(bm, size=1.0)
        tr = bpy.mathutils.Matrix.Translation((sign * 0.12, 0, 0.225)) @ bpy.mathutils.Matrix.Scale(0.14, 4, (1,0,0)) @ bpy.mathutils.Matrix.Scale(0.16, 4, (0,1,0)) @ bpy.mathutils.Matrix.Scale(0.45, 4, (0,0,1))
        bmesh.ops.transform(bm, matrix=tr, verts=bm.verts[-8:])

    bm.to_mesh(mesh)
    bm.free()
    
    obj.data.materials.clear()
    obj.data.materials.append(get_material("Mat_KidTunic"))
    obj.data.materials.append(get_material("Mat_TrimAccent"))
    return obj

# Create all
b = create_bench()
t = create_trash_bin()
g = create_courtyard_ground()
k = create_kid_proxy()

blend_path = os.path.abspath("blender_src/starter_pack.blend")
bpy.ops.wm.save_mainfile(filepath=blend_path)
print(f"Saved blend to {blend_path}")

export_dir = os.path.abspath("godot_project/assets/ready")
os.makedirs(export_dir, exist_ok=True)

for obj in [b, t, g, k]:
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    glb_path = os.path.join(export_dir, f"{obj.name}.glb")
    print(f"Exporting {obj.name} -> {glb_path}")
    bpy.ops.export_scene.gltf(
        filepath=glb_path,
        export_format='GLB',
        use_selection=True,
        export_materials='EXPORT',
        export_apply=True
    )
print("Done!")

    p = next((n for n in nodes if n.type == 'BSDF_PRINCIPLED'), None)
    if not p:
        p = nodes.new(type='ShaderNodeBsdfPrincipled')
    p.inputs['Base Color'].default_value = hex_to_linear(colors.get(mat_name, "#FFFFFF"))
    if 'Roughness' in p.inputs:
        p.inputs['Roughness'].default_value = 0.75
    return mat

print("Materials initialized.")
