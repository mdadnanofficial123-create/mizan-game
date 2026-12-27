"""Turns .fbx recordings into .glb, which gltf.py reads. Skips what is already done.
blender -b --factory-startup -P tools/motion/from_fbx.py -- <folder>"""
import glob, os, sys
import bpy
folder = sys.argv[sys.argv.index("--") + 1]
log = open(os.path.join(folder, "made.txt"), "w")
for path in sorted(glob.glob(os.path.join(folder, "*.fbx"))):
    out = path[:-4] + ".glb"
    if os.path.exists(out):
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.fbx(filepath=path)
    arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    a = arm.animation_data.action
    a.name = "motion"
    bpy.context.scene.frame_start, bpy.context.scene.frame_end = int(a.frame_range[0]), int(a.frame_range[1])
    # A skin is what names the joints in a .glb: one tiny triangle carries it.
    me = bpy.data.meshes.new("m"); me.from_pydata([(0, 0, 0), (.01, 0, 0), (0, .01, 0)], [], [(0, 1, 2)])
    ob = bpy.data.objects.new("m", me); bpy.context.collection.objects.link(ob); ob.parent = arm
    for b in arm.data.bones:
        ob.vertex_groups.new(name=b.name).add([0, 1, 2], 1.0 / len(arm.data.bones), "REPLACE")
    ob.modifiers.new("Armature", "ARMATURE").object = arm
    bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True, export_force_sampling=True, export_animation_mode="ACTIVE_ACTIONS", export_def_bones=False)
    print(os.path.basename(path), a.frame_range[:], bpy.context.scene.render.fps, len(arm.data.bones), [b.name for b in arm.data.bones][:8], arm.scale[:], file=log, flush=True)
print("DONE", file=log, flush=True)
