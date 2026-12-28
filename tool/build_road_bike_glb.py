#!/usr/bin/env python3
"""Build Kadansas' brand-neutral, editable road-bike GLB.

Requires: Python 3, numpy, trimesh.
The exported model is self-contained and keeps stable node names used by Flutter.
"""
from __future__ import annotations

import math
import os
from typing import Iterable

import numpy as np
import trimesh
from trimesh.visual.material import PBRMaterial

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "assets", "garaj", "models", "road_race_v2.glb")
scene = trimesh.Scene()


def material(name: str, rgb: tuple[int, int, int], metallic: float = 0.0,
             roughness: float = 0.5, alpha: int = 255) -> PBRMaterial:
    return PBRMaterial(
        name=name,
        baseColorFactor=[rgb[0], rgb[1], rgb[2], alpha],
        metallicFactor=metallic,
        roughnessFactor=roughness,
        alphaMode="BLEND" if alpha < 255 else "OPAQUE",
    )


M = {
    "frame": material("Frame_PearlBlue", (57, 112, 178), 0.66, 0.24),
    "frame_accent": material("Frame_Accent", (42, 50, 63), 0.72, 0.27),
    "fork": material("Fork_Carbon", (35, 42, 52), 0.52, 0.31),
    "metal": material("Machined_Aluminium", (177, 187, 198), 0.88, 0.22),
    "darkmetal": material("Anodized_Graphite", (42, 49, 59), 0.82, 0.28),
    "rubber": material("Road_Rubber", (22, 25, 29), 0.0, 0.91),
    "saddle": material("Saddle_Microfibre", (31, 36, 44), 0.04, 0.68),
    "tape": material("Bar_Tape", (221, 219, 209), 0.0, 0.78),
    "red": material("Reflector_Red", (205, 62, 55), 0.12, 0.36),
    "bottle": material("Bottle_Satin", (224, 235, 239), 0.12, 0.31),
    "rubber_trim": material("Rubber_Trim", (11, 13, 16), 0.0, 0.96),
}


def add(name: str, mesh: trimesh.Trimesh, mat: PBRMaterial) -> None:
    mesh.visual.material = mat
    mesh.metadata["kadansas_part"] = name
    scene.add_geometry(mesh, geom_name=name, node_name=name)


def transform_between(a: Iterable[float], b: Iterable[float]) -> tuple[np.ndarray, float]:
    a = np.asarray(a, dtype=float)
    b = np.asarray(b, dtype=float)
    direction = b - a
    length = float(np.linalg.norm(direction))
    if length < 1e-8:
        return np.eye(4), length
    rotation = trimesh.geometry.align_vectors([0.0, 0.0, 1.0], direction / length)
    transform = np.eye(4)
    transform[:3, 3] = (a + b) / 2.0
    return transform @ rotation, length


def tube(name: str, a: Iterable[float], b: Iterable[float], radius: float,
         mat: PBRMaterial, sections: int = 24) -> None:
    transform, length = transform_between(a, b)
    if length < 1e-7:
        return
    mesh = trimesh.creation.cylinder(radius=radius, height=length,
                                     sections=max(8, sections))
    mesh.apply_transform(transform)
    add(name, mesh, mat)


def torus(name: str, center: Iterable[float], major: float, minor: float,
          mat: PBRMaterial, sections: int = 72, minor_sections: int = 12) -> None:
    mesh = trimesh.creation.torus(
        major_radius=major,
        minor_radius=minor,
        major_sections=sections,
        minor_sections=minor_sections,
    )
    mesh.apply_translation(center)
    add(name, mesh, mat)


def sphere(name: str, center: Iterable[float], radius: float,
           mat: PBRMaterial, subdivisions: int = 2) -> None:
    mesh = trimesh.creation.icosphere(subdivisions=subdivisions, radius=radius)
    mesh.apply_translation(center)
    add(name, mesh, mat)


def box(name: str, center: Iterable[float], extents: Iterable[float],
        mat: PBRMaterial) -> None:
    mesh = trimesh.creation.box(extents=extents)
    mesh.apply_translation(center)
    add(name, mesh, mat)


def rounded_path(name: str, points: list[tuple[float, float, float]], radius: float,
                 mat: PBRMaterial, sections: int = 12) -> None:
    """Join a smooth, segmented cable/handlebar path using short cylinders + joints."""
    for i in range(len(points) - 1):
        tube(f"{name}_{i}", points[i], points[i + 1], radius, mat, sections)
    for i in range(1, len(points) - 1):
        sphere(f"{name}_Joint_{i}", points[i], radius * 0.98, mat, 1)


def combine(meshes: list[trimesh.Trimesh]) -> trimesh.Trimesh:
    return trimesh.util.concatenate(meshes)


# -------------------------- Wheel assemblies --------------------------
# Bike lies in the XY plane; Z is the axle / left-right direction.
REAR = (-0.56, 0.365, 0.0)
FRONT = (0.56, 0.365, 0.0)
WHEEL_RADIUS = 0.346
RIM_RADIUS = 0.328


def make_spokes(
    label: str,
    center: tuple[float, float, float],
    *,
    prefix: str = "Spokes",
    hub_offset: float = 0.035,
    rim_offset: float = 0.013,
) -> None:
    """Create a paired, crossed spoke set on both sides of one wheel."""
    cx, cy, cz = center
    meshes: list[trimesh.Trimesh] = []
    # 28 spokes total: 14 on each flange, alternating cross direction.
    count_per_side = 14
    for side_index, sign in enumerate((-1.0, 1.0)):
        hub_z = sign * hub_offset
        rim_z = sign * rim_offset
        for i in range(count_per_side):
            rim_angle = (2.0 * math.pi * (i + 0.5 * side_index) / count_per_side)
            cross = 0.26 if i % 2 == 0 else -0.26
            hub_angle = rim_angle + cross
            hub = (cx + 0.043 * math.cos(hub_angle),
                   cy + 0.043 * math.sin(hub_angle), cz + hub_z)
            rim = (cx + RIM_RADIUS * math.cos(rim_angle),
                   cy + RIM_RADIUS * math.sin(rim_angle), cz + rim_z)
            transform, length = transform_between(hub, rim)
            spoke = trimesh.creation.cylinder(radius=0.0021, height=length, sections=6)
            spoke.apply_transform(transform)
            meshes.append(spoke)
    add(f"{prefix}_{label}", combine(meshes), M["metal"])


for label, center in (("Rear", REAR), ("Front", FRONT)):
    # A road tyre should be narrow; the previous prototype used a 94 mm section.
    torus(f"Tire_{label}", center, WHEEL_RADIUS, 0.0145, M["rubber"], 88, 14)
    # Two clean rim lips and a shallow rim bed give the wheel visible depth.
    torus(f"Rim_{label}", center, RIM_RADIUS, 0.008, M["metal"], 88, 12)
    torus(f"Rim_Lip_{label}", (center[0], center[1], 0.015), 0.319, 0.0028,
          M["darkmetal"], 80, 8)
    torus(f"Rim_Lip_Inner_{label}", (center[0], center[1], -0.015), 0.319, 0.0028,
          M["darkmetal"], 80, 8)
    torus(f"Hub_{label}", center, 0.027, 0.012, M["darkmetal"], 36, 10)
    for sign, side in ((-1, "L"), (1, "R")):
        tube(f"Axle_{label}_{side}",
             (center[0], center[1], sign * 0.025),
             (center[0], center[1], sign * 0.053), 0.009, M["metal"], 16)
    make_spokes(label, center)
    # Deep-section wheels keep spokes too; the wider flange offset is separate
    # so the standard and deep wheel choices never share hidden geometry.
    make_spokes(label, center, prefix="Spokes_Deep", hub_offset=0.043, rim_offset=0.025)
    # Small valve stem: no logos/brand marks.
    angle = -math.pi / 2.0
    valve_start = (center[0] + RIM_RADIUS * math.cos(angle),
                   center[1] + RIM_RADIUS * math.sin(angle), 0.014)
    valve_end = (valve_start[0], valve_start[1] + 0.034, valve_start[2])
    tube(f"Valve_{label}", valve_start, valve_end, 0.0028, M["darkmetal"], 8)


# -------------------------- Main frame --------------------------
rear_drop = REAR
front_drop = FRONT
bb = (-0.085, 0.385, 0.0)
seat = (-0.265, 0.905, 0.0)
head = (0.305, 0.865, 0.0)

# Hydroformed-looking frame tubes, kept as independent named parts for paint changes.
tube("Frame_Main_TopTube", seat, head, 0.016, M["frame"], 32)
tube("Frame_Main_DownTube", head, bb, 0.022, M["frame"], 32)
tube("Frame_Main_SeatTube", bb, seat, 0.019, M["frame"], 32)
tube("Frame_Main_ChainStay", bb, rear_drop, 0.010, M["frame"], 24)
tube("Frame_Main_SeatStay", seat, rear_drop, 0.009, M["frame"], 24)
# Welded junctions and collars soften the appearance at tube intersections.
sphere("Frame_Joint_BottomBracket", bb, 0.036, M["frame_accent"], 2)
sphere("Frame_Joint_Seat", seat, 0.025, M["frame_accent"], 2)
sphere("Frame_Joint_Head", head, 0.030, M["frame_accent"], 2)
tube("Frame_Accent_HeadTube", (0.285, 0.80, 0), (0.335, 0.95, 0), 0.034, M["frame"], 32)
tube("Frame_Accent_BottomBracket", (bb[0], bb[1], -0.072),
     (bb[0], bb[1], 0.072), 0.046, M["darkmetal"], 24)
tube("Frame_Accent_SeatCollar", (seat[0], seat[1] - 0.018, -0.042),
     (seat[0], seat[1] - 0.018, 0.042), 0.033, M["metal"], 20)
tube("SeatClamp_Bolt", (seat[0], seat[1] - 0.018, 0.042),
     (seat[0], seat[1] - 0.018, 0.061), 0.006, M["darkmetal"], 10)

# Headset spacers and top cap.
tube("Headset_Upper", (0.31, 0.93, -0.052), (0.31, 0.93, 0.052), 0.035, M["darkmetal"], 24)
tube("Headset_Lower", (0.29, 0.81, -0.052), (0.29, 0.81, 0.052), 0.037, M["darkmetal"], 24)
sphere("Headset_TopCap", (0.31, 0.965, 0), 0.016, M["metal"], 2)

# -------------------------- Fork and cockpit --------------------------
for z, side in ((-0.064, "L"), (0.064, "R")):
    tube(f"Fork_Blade_{side}", (0.56, 0.365, z), (0.315, 0.82, z), 0.010,
         M["fork"], 24)
    sphere(f"Fork_Dropout_{side}", (0.56, 0.365, z), 0.018, M["metal"], 2)
tube("Fork_Crown", (0.29, 0.80, -0.073), (0.29, 0.80, 0.073), 0.030,
     M["darkmetal"], 24)
tube("Fork_Steerer", (0.31, 0.91, 0), (0.37, 1.065, 0), 0.021,
     M["metal"], 20)
tube("Stem", (0.34, 1.02, 0), (0.49, 1.035, 0), 0.018,
     M["darkmetal"], 20)

# A continuous, softened drop-bar shape with distinct tape sections.
bar_left = [
    (0.48, 1.035, -0.23), (0.55, 1.035, -0.23),
    (0.61, 0.995, -0.23), (0.625, 0.925, -0.23),
    (0.59, 0.875, -0.23), (0.52, 0.875, -0.23),
]
bar_right = [(x, y, -z) for x, y, z in bar_left]
rounded_path("Handlebar_Drop_L", bar_left, 0.010, M["metal"], 14)
rounded_path("Handlebar_Drop_R", bar_right, 0.010, M["metal"], 14)
tube("Handlebar_Drop_Crossbar", (0.48, 1.035, -0.23), (0.48, 1.035, 0.23),
     0.011, M["metal"], 18)
tube("Handlebar_Tape_L", (0.49, 1.038, -0.23), (0.55, 1.038, -0.23),
     0.015, M["tape"], 14)
tube("Handlebar_Tape_R", (0.49, 1.038, 0.23), (0.55, 1.038, 0.23),
     0.015, M["tape"], 14)
tube("Handlebar_TapeDrop_L", (0.616, 0.945, -0.23), (0.57, 0.885, -0.23),
     0.014, M["tape"], 14)
tube("Handlebar_TapeDrop_R", (0.616, 0.945, 0.23), (0.57, 0.885, 0.23),
     0.014, M["tape"], 14)

# Brake levers and compact hoods.
for z, side in ((-0.23, "L"), (0.23, "R")):
    box(f"Brake_Hood_{side}", (0.545, 1.045, z), (0.055, 0.036, 0.042), M["darkmetal"])
    tube(f"Brake_Lever_{side}", (0.56, 1.025, z), (0.595, 0.955, z), 0.006, M["metal"], 10)

# -------------------------- Seat and seatpost --------------------------
tube("SeatPost", (seat[0], seat[1] - 0.05, 0), (seat[0] - 0.015, 1.00, 0),
     0.016, M["metal"], 18)
seat_shell = trimesh.creation.icosphere(subdivisions=3, radius=1)
seat_shell.apply_scale([0.155, 0.021, 0.059])
seat_shell.apply_translation((seat[0] - 0.015, 1.015, 0))
add("Saddle_Main", seat_shell, M["saddle"])
tube("Saddle_Rails", (seat[0] - 0.13, 0.982, -0.039),
     (seat[0] + 0.045, 0.982, -0.039), 0.0038, M["metal"], 10)
tube("Saddle_Rails_R", (seat[0] - 0.13, 0.982, 0.039),
     (seat[0] + 0.045, 0.982, 0.039), 0.0038, M["metal"], 10)

# -------------------------- Disc brake hardware --------------------------
for label, center in (("Rear", REAR), ("Front", FRONT)):
    # A bicycle uses one rotor per wheel, on the same side as the caliper.
    z, side = 0.082, "R"
    torus(f"Brake_Rotor_{label}_{side}", (center[0], center[1], z),
          0.112, 0.0045, M["metal"], 56, 8)
    for k in range(6):
        angle = 2.0 * math.pi * k / 6.0
        p1 = (center[0] + 0.035 * math.cos(angle),
              center[1] + 0.035 * math.sin(angle), z)
        p2 = (center[0] + 0.108 * math.cos(angle),
              center[1] + 0.108 * math.sin(angle), z)
        tube(f"Rotor_Arm_{label}_{side}_{k}", p1, p2,
             0.0032, M["metal"], 6)
    # Caliper body is visible on the right side; the brake hose remains separate.
    box(f"Brake_Caliper_{label}", (center[0] - 0.018, center[1] + 0.105, 0.087),
        (0.075, 0.043, 0.036), M["darkmetal"])
    if label == "Front":
        hose_points = [
            (center[0] - 0.02, center[1] + 0.11, 0.10),
            (0.535, 0.57, 0.105),
            (0.445, 0.73, 0.11),
            (0.335, 0.86, 0.11),
            (0.405, 0.985, 0.105),
            (0.49, 1.02, 0.10),
        ]
    else:
        hose_points = [
            (center[0] - 0.02, center[1] + 0.11, 0.10),
            (-0.535, 0.56, 0.105),
            (-0.425, 0.73, 0.11),
            (-0.265, 0.875, 0.105),
            (0.045, 0.86, 0.105),
            (0.31, 0.89, 0.10),
            (0.43, 0.99, 0.10),
        ]
    rounded_path(f"Brake_Hose_{label}", hose_points, 0.0026, M["rubber_trim"], 8)

# -------------------------- Drivetrain --------------------------
# Chainring, crank arms and pedals.
torus("Crankset_Chainring", (bb[0], bb[1], 0.105), 0.112, 0.0065, M["darkmetal"], 64, 8)
torus("Chainring_Inner", (bb[0], bb[1], 0.112), 0.066, 0.0035, M["metal"], 48, 8)
tube("Crank_Axle", (bb[0], bb[1], -0.14), (bb[0], bb[1], 0.14), 0.018, M["metal"], 20)
tube("Crank_Arm_Right", (bb[0], bb[1], 0.145), (bb[0] + 0.14, bb[1] - 0.11, 0.145),
     0.010, M["darkmetal"], 14)
tube("Crank_Arm_Left", (bb[0], bb[1], -0.145), (bb[0] - 0.14, bb[1] + 0.11, -0.145),
     0.010, M["darkmetal"], 14)
box("Pedal_Right", (bb[0] + 0.17, bb[1] - 0.11, 0.145), (0.105, 0.018, 0.052), M["darkmetal"])
box("Pedal_Left", (bb[0] - 0.17, bb[1] + 0.11, -0.145), (0.105, 0.018, 0.052), M["darkmetal"])

# Cassette rings on rear hub, increasing detail without external textures.
for index, radius in enumerate((0.104, 0.094, 0.084, 0.074, 0.064, 0.055, 0.047)):
    torus(f"Cassette_Sprocket_{index + 1}", (REAR[0], REAR[1], 0.112 + index * 0.004),
          radius, 0.0035, M["metal"], 48, 6)
torus("Cassette", (REAR[0], REAR[1], 0.15), 0.046, 0.007, M["darkmetal"], 40, 8)
# Chain top and bottom runs plus small links near rear cassette.
tube("Chain_Top", (bb[0], bb[1] + 0.13, 0.132), (REAR[0], REAR[1] + 0.09, 0.132),
     0.0042, M["darkmetal"], 8)
tube("Chain_Bottom", (bb[0], bb[1] - 0.13, 0.132), (REAR[0], REAR[1] - 0.09, 0.132),
     0.0042, M["darkmetal"], 8)
tube("Derailleur_Cage", (REAR[0], REAR[1] - 0.02, 0.16),
     (REAR[0] + 0.065, REAR[1] - 0.17, 0.16), 0.008, M["darkmetal"], 12)
torus("Derailleur_Pulley_Upper", (REAR[0] + 0.025, REAR[1] - 0.055, 0.16),
      0.022, 0.004, M["metal"], 32, 6)
torus("Derailleur_Pulley_Lower", (REAR[0] + 0.065, REAR[1] - 0.15, 0.16),
      0.022, 0.004, M["metal"], 32, 6)

# -------------------------- Accessories / finishing --------------------------
# Bottle and cage, deliberately generic and unbranded.
rounded_path("BottleCage_Lower", [(0.045, 0.55, 0.098), (0.095, 0.595, 0.098),
                                 (0.145, 0.655, 0.098)], 0.0032, M["metal"], 8)
rounded_path("BottleCage_Upper", [(0.145, 0.655, 0.098), (0.105, 0.70, 0.098),
                                 (0.065, 0.745, 0.098)], 0.0032, M["metal"], 8)
bottle_start = (0.035, 0.535, 0.075)
bottle_end = (0.18, 0.71, 0.075)
bottle = trimesh.creation.cylinder(radius=0.029, height=0.205, sections=40)
transform, _ = transform_between(bottle_start, bottle_end)
bottle.apply_transform(transform)
add("Bottle", bottle, M["bottle"])
sphere("Bottle_Base_Round", bottle_start, 0.027, M["bottle"], 2)
tube("Bottle_Neck", bottle_end, (0.19, 0.722, 0.075), 0.014, M["bottle"], 18)
tube("Bottle_Cap", (0.19, 0.722, 0.075), (0.197, 0.737, 0.075), 0.012, M["darkmetal"], 16)

# Tiny neutral reflector details.
for label, center in (("Rear", REAR), ("Front", FRONT)):
    box(f"Reflector_{label}", (center[0], center[1] + 0.16, 0.047),
        (0.023, 0.012, 0.008), M["red"])

# -------------------------- Alternative parts --------------------------
# Alternatives remain separate entities and are hidden via alpha=0 until selected.
# Flat handlebar.
tube("Handlebar_Flat_Bar", (0.49, 1.035, -0.27), (0.49, 1.035, 0.27),
     0.013, M["metal"], 20)
tube("Handlebar_Flat_Grip_L", (0.49, 1.035, -0.29), (0.49, 1.035, -0.26),
     0.018, M["tape"], 14)
tube("Handlebar_Flat_Grip_R", (0.49, 1.035, 0.26), (0.49, 1.035, 0.29),
     0.018, M["tape"], 14)
# Riser handlebar: short centre, rising sections, then horizontal grips.
tube("Handlebar_Riser_Center", (0.49, 1.035, -0.10), (0.49, 1.035, 0.10),
     0.013, M["metal"], 20)
for sign, side in ((-1.0, "L"), (1.0, "R")):
    tube(f"Handlebar_Riser_Up_{side}", (0.49, 1.035, 0.10 * sign),
         (0.47, 1.075, 0.235 * sign), 0.013, M["metal"], 14)
    tube(f"Handlebar_Riser_Grip_{side}", (0.47, 1.075, 0.235 * sign),
         (0.47, 1.075, 0.30 * sign), 0.018, M["tape"], 14)

# Comfort and sprung saddles, each with their own rails.
comfort = trimesh.creation.icosphere(subdivisions=3, radius=1)
comfort.apply_scale([0.18, 0.034, 0.086])
comfort.apply_translation((seat[0] - 0.015, 1.015, 0))
add("Saddle_Comfort_Main", comfort, M["saddle"])
for z, side in ((-0.052, "L"), (0.052, "R")):
    tube(f"Saddle_Comfort_Rail_{side}", (seat[0] - 0.15, 0.973, z),
         (seat[0] + 0.05, 0.973, z), 0.0042, M["metal"], 10)
spring = trimesh.creation.icosphere(subdivisions=3, radius=1)
spring.apply_scale([0.18, 0.037, 0.092])
spring.apply_translation((seat[0] - 0.015, 1.015, 0))
add("Saddle_Spring_Main", spring, M["saddle"])
for z, side in ((-0.05, "L"), (0.05, "R")):
    tube(f"Saddle_Spring_{side}", (seat[0] - 0.015, 0.985, z),
         (seat[0] - 0.015, 0.925, z), 0.007, M["metal"], 12)

# Deep-section rims and tri-spoke wheel inserts.
for label, center in (("Rear", REAR), ("Front", FRONT)):
    torus(f"Rim_Deep_{label}", center, 0.328, 0.021, M["metal"], 80, 14)
    blade_meshes = []
    for sign in (-1.0, 1.0):
        for index in range(3):
            angle = (2.0 * math.pi * index / 3.0) + math.pi / 2.0
            p1 = (center[0] + 0.035 * math.cos(angle),
                  center[1] + 0.035 * math.sin(angle), sign * 0.050)
            p2 = (center[0] + 0.316 * math.cos(angle),
                  center[1] + 0.316 * math.sin(angle), sign * 0.063)
            _, length = transform_between(p1, p2)
            blade = trimesh.creation.box(extents=[length, 0.026, 0.010])
            align = trimesh.geometry.align_vectors([1, 0, 0], np.asarray(p2) - np.asarray(p1))
            translate = np.eye(4)
            translate[:3, 3] = (np.asarray(p1) + np.asarray(p2)) / 2.0
            blade.apply_transform(translate @ align)
            blade_meshes.append(blade)
    add(f"TriSpokes_{label}", combine(blade_meshes), M["darkmetal"])

# Suspension-look alternative; not presented as a different frame family.
for z, side in ((-0.064, "L"), (0.064, "R")):
    tube(f"Fork_Suspension_Lower_{side}", (0.56, 0.365, z), (0.34, 0.78, z),
         0.023, M["darkmetal"], 18)
    tube(f"Fork_Suspension_Stanchion_{side}", (0.34, 0.78, z), (0.315, 0.88, z),
         0.012, M["metal"], 14)

# Rim-brake alternative, rotated around the hub onto the fork and seat stay.
for label, center, degrees in (("Rear", REAR, -34.0), ("Front", FRONT, 31.8)):
    co, si = math.cos(math.radians(degrees)), math.sin(math.radians(degrees))

    def turned(dx, dy, z, center=center, co=co, si=si):
        return (center[0] + co * dx - si * dy, center[1] + si * dx + co * dy, z)

    tube(f"Brake_Road_Caliper_ArmA_{label}", turned(-0.052, 0.30, -0.045),
         turned(0.0, 0.36, -0.045), 0.010, M["darkmetal"], 14)
    tube(f"Brake_Road_Caliper_ArmB_{label}", turned(0.052, 0.30, 0.045),
         turned(0.0, 0.36, 0.045), 0.010, M["darkmetal"], 14)
    tube(f"Brake_Road_Caliper_Bridge_{label}", turned(-0.038, 0.36, 0),
         turned(0.038, 0.36, 0), 0.015, M["metal"], 14)

# Clipless pedal variants.
box("Pedal_Clipless_Right", (bb[0] + 0.17, bb[1] - 0.11, 0.145),
    (0.09, 0.013, 0.035), M["metal"])
box("Pedal_Clipless_Left", (bb[0] - 0.17, bb[1] + 0.11, -0.145),
    (0.09, 0.013, 0.035), M["metal"])

# All non-default groups are alpha-zero in the file so the first frame is clean.
HIDDEN_PREFIXES = (
    "Handlebar_Flat_", "Handlebar_Riser_",
    "Saddle_Comfort_", "Saddle_Spring_",
    "Spokes_Deep_", "Rim_Deep_", "TriSpokes_",
    "Fork_Suspension_", "Brake_Road_Caliper_", "Pedal_Clipless_",
)
hidden_material = material("Hidden_Alternate_Part", (150, 160, 170), 0.25, 0.65, 0)
for geometry_name, geometry in list(scene.geometry.items()):
    if geometry_name.startswith(HIDDEN_PREFIXES):
        geometry.visual.material = hidden_material

os.makedirs(os.path.dirname(OUT), exist_ok=True)
scene.export(OUT, file_type="glb")

# Re-open the exact exported bytes and perform deterministic QA checks.
loaded = trimesh.load(OUT, force="scene")
node_names = set(loaded.geometry.keys())
required = {
    "Frame_Main_TopTube", "Frame_Main_DownTube", "Frame_Main_SeatTube",
    "Spokes_Front", "Spokes_Rear", "Spokes_Deep_Front", "Spokes_Deep_Rear",
    "Tire_Front", "Tire_Rear",
    "Brake_Rotor_Front_R", "Brake_Caliper_Front", "Saddle_Main",
    "Handlebar_Flat_Bar", "Saddle_Comfort_Main", "Rim_Deep_Front",
    "TriSpokes_Rear", "Spokes_Deep_Front", "Fork_Suspension_Lower_L",
    "Brake_Road_Caliper_ArmA_Front",
    "Pedal_Clipless_Right",
}
missing = sorted(required - node_names)
if missing:
    raise RuntimeError(f"Missing required GLB nodes: {missing}")
if len(node_names) != len(loaded.geometry):
    raise RuntimeError("GLB contains duplicate geometry names")
if not np.isfinite(loaded.bounds).all():
    raise RuntimeError("GLB contains invalid bounds")

print(f"GLB: {OUT}")
print(f"bytes={os.path.getsize(OUT)} geometries={len(node_names)}")
print(f"bounds={loaded.bounds.tolist()}")
print(f"hidden_alternates={sum(n.startswith(HIDDEN_PREFIXES) for n in node_names)}")
