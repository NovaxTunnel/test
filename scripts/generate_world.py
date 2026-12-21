import bpy
import math
import random


def clear_scene():
    bpy.ops.object.select_all(action='SELECT')
    bpy.ops.object.delete(use_global=False)
    for collection in (bpy.data.meshes, bpy.data.materials, bpy.data.textures,
                       bpy.data.images, bpy.data.worlds, bpy.data.lights):
        for item in list(collection):
            collection.remove(item)


def create_pbr_material(name, color, roughness, metallic=0.0, noise_scale=10.0,
                        pattern='NOISE'):
    mat = bpy.data.materials.new(name=name)
    mat.diffuse_color = color
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    output = nodes.new('ShaderNodeOutputMaterial')
    bsdf = nodes.new('ShaderNodeBsdfPrincipled')
    bsdf.inputs['Base Color'].default_value = color
    bsdf.inputs['Roughness'].default_value = roughness
    bsdf.inputs['Metallic'].default_value = metallic

    if pattern == 'NOISE':
        tex_coord = nodes.new('ShaderNodeTexCoord')
        noise = nodes.new('ShaderNodeTexNoise')
        noise.inputs['Scale'].default_value = noise_scale
        bump = nodes.new('ShaderNodeBump')
        bump.inputs['Strength'].default_value = 0.1
        links.new(tex_coord.outputs['Generated'], noise.inputs['Vector'])
        links.new(noise.outputs['Fac'], bump.inputs['Height'])
        links.new(bump.outputs['Normal'], bsdf.inputs['Normal'])

        # Blender's correct shader node identifier is ShaderNodeValToRGB.
        color_ramp = nodes.new('ShaderNodeValToRGB')
        color_ramp.color_ramp.elements[0].color = tuple(c * 0.5 for c in color[:3]) + (1.0,)
        color_ramp.color_ramp.elements[1].color = tuple(min(1.0, c * 1.1) for c in color[:3]) + (1.0,)
        links.new(noise.outputs['Fac'], color_ramp.inputs['Fac'])
        links.new(color_ramp.outputs['Color'], bsdf.inputs['Base Color'])

    links.new(bsdf.outputs['BSDF'], output.inputs['Surface'])
    return mat


def create_terrain(size=60, subdivisions=64):
    bpy.ops.mesh.primitive_grid_add(size=size, x_subdivisions=subdivisions,
                                    y_subdivisions=subdivisions)
    terrain = bpy.context.object
    terrain.name = 'Terrain'
    for vert in terrain.data.vertices:
        vert.co.z += math.sin(vert.co.x * 0.2) * math.cos(vert.co.y * 0.2) * 2.0
    terrain.data.materials.append(
        create_pbr_material('GrassMat', (0.05, 0.2, 0.05, 1), 0.9, noise_scale=5.0)
    )
    return terrain


def create_structure(location, scale, color):
    bpy.ops.mesh.primitive_cube_add(size=1, location=location)
    obj = bpy.context.object
    obj.name = 'Structure'
    obj.dimensions = tuple(component * 2 for component in scale)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.data.materials.append(create_pbr_material('StructMat', color, 0.5, 0.2))
    return obj


def build_world():
    clear_scene()
    create_terrain()
    random.seed(42)
    for _ in range(15):
        x, y = random.uniform(-25, 25), random.uniform(-25, 25)
        sx, sy, sz = random.uniform(1, 3), random.uniform(1, 3), random.uniform(2, 5)
        create_structure((x, y, sz), (sx, sy, sz),
                         (random.random(), random.random(), random.random(), 1))

    bpy.ops.object.light_add(type='SUN', location=(10, 10, 20))
    sun = bpy.context.object
    sun.data.energy = 4.0
    sun.rotation_euler = (math.radians(45), 0, math.radians(45))

    bpy.ops.object.light_add(type='AREA', location=(0, 0, 10))
    area = bpy.context.object
    area.data.energy = 50.0
    area.scale = (20, 20, 20)

    bpy.ops.wm.save_as_mainfile(filepath='world.blend')
    bpy.ops.export_scene.gltf(filepath='world.glb', export_format='GLB')
    print('Procedural world generated: world.blend and world.glb')


if __name__ == '__main__':
    build_world()
