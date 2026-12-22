#!/usr/bin/env python3
"""Turns a head scan (.glb) into the two files the app's 3D head loads.

    python3 scripts/build_head_assets.py <scan.glb> Recrown/Resources [--cache <file>] [--cell 0.0068]

Writes:
  Head.usdz        the whole scan (head, neck and shoulders), simplified, with its own texture
  HeadScalp.json   the density-map dots on the scalp and the outline of the head at each height
  HeadRegrowth.png the hair that fills in the thin top of the head, as a layer to lay over
                   the mesh's texture, for showing the same head at a later scan

Both use one frame, the "head frame": the head (chin to crown) is one unit tall and centered
on the origin, facing +Z with +Y up, so the neck and shoulders hang below -0.5. Needs only
Python 3 and the macOS tools sips, usdcat and usdzip. --cache keeps the simplified mesh, so re-runs while tuning take seconds.

The mesh is simplified by vertex clustering: vertices that fall in the same small cell of a
grid are merged into one. Vertices from different texture islands keep separate texture
coordinates but share one position, so the texture stays intact and no cracks open at seams.

The numbers below describe one particular scan (a bust, shoulders included) and the scalp
map drawn on it. A different scan needs them measured again.
"""
import json
import math
import os
import pickle
import shutil
import struct
import subprocess
import sys
import tempfile
import zlib
from array import array

# ---------------------------------------------------------------- this scan
# Measured on the scan after it is scaled to one unit tall and centered (y from -0.5 to 0.5).

# The face points along +X in the file.
# Height of the crown and of the chin.
HEAD_TOP, HEAD_CHIN = 0.50, 0.03
# Middle of the skull: along the face axis, and sideways.
HEAD_DEPTH_CENTER, HEAD_SIDE_CENTER = 0.055, 0.003

# ---------------------------------------------------------------- head frame tuning

# Lowest height that still counts as scalp, by how far forward a point is (z).
HAIRLINE = [(-0.46, -0.30), (-0.34, -0.26), (-0.22, -0.06), (-0.10, 0.10), (0.04, 0.18),
            (0.18, 0.24), (0.32, 0.28), (0.46, 0.30)]
# Rays that find the scalp start here, roughly the middle of the skull.
SKULL = (0.0, 0.12, -0.02)
# The whorl of dots spreads out from this direction: the crown, up and a little back.
POLE = (0.0, 0.92, -0.39)
DOT_CANDIDATES = 2300
DOT_MAX_POLAR = math.radians(128)
# A ray that travels further than this from the skull has left the head.
DOT_MAX_REACH = 0.8

# The regrowth layer fills the thin top with hair copied from the back of the head, where
# this scan is dense. The patch that is copied, seen from behind: its x range and y range.
DONOR_X, DONOR_Y = (-0.26, 0.26), (-0.10, 0.24)
DONOR_PIXELS_PER_UNIT = 600
# How much of the skin the new hair hides where it is thickest (1 would look painted on).
REGROWTH_COVER = 0.92
# Texels the layer reaches past the edge of each piece of scalp in the texture, so that
# no seam shows where the pieces meet on the head once the texture is drawn small.
REGROWTH_SPREAD = 3.0


def smooth(low, high, value):
    t = min(1.0, max(0.0, (value - low) / (high - low)))
    return t * t * (3 - 2 * t)


def thinning_at(x, y, z, seed):
    """0 where the map shows dense hair, 1 where it shows thinning. On this scan the top
    of the head is the sparse part and the sides and back are full, so the map says so."""
    top = smooth(0.34, 0.44, y)
    front = smooth(0.24, 0.34, y) * smooth(0.10, 0.28, z)
    jitter = (math.sin(seed * 12.9898) * 43758.5453) % 1.0 - 0.5
    return min(1.0, max(0.0, max(top, front) + jitter * 0.3))


def log(*parts):
    print(*parts, flush=True)


def read_glb(path):
    with open(path, "rb") as f:
        magic, _, _ = struct.unpack("<4sII", f.read(12))
        if magic != b"glTF":
            raise SystemExit("not a .glb file")
        length, _ = struct.unpack("<I4s", f.read(8))
        gltf = json.loads(f.read(length))
        length, _ = struct.unpack("<I4s", f.read(8))
        blob = f.read(length)
    return gltf, blob


def accessor(gltf, blob, index, code, width):
    acc = gltf["accessors"][index]
    view = gltf["bufferViews"][acc["bufferView"]]
    if view.get("byteStride", width * 4) != width * 4:
        raise SystemExit("interleaved buffers are not supported")
    start = view.get("byteOffset", 0) + acc.get("byteOffset", 0)
    values = array(code)
    values.frombytes(blob[start:start + acc["count"] * width * values.itemsize])
    return values


def lerp_keys(keys, t):
    if t <= keys[0][0]:
        return keys[0][1]
    for (a, va), (b, vb) in zip(keys, keys[1:]):
        if t <= b:
            return va + (vb - va) * (t - a) / (b - a)
    return keys[-1][1]


def normalized(v):
    length = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2]) or 1.0
    return (v[0] / length, v[1] / length, v[2] / length)


def cross(a, b):
    return (a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0])


# ---------------------------------------------------------------- simplify

def simplify(gltf, blob, cell):
    prim = gltf["meshes"][0]["primitives"][0]
    pos = accessor(gltf, blob, prim["attributes"]["POSITION"], "f", 3)
    nrm = accessor(gltf, blob, prim["attributes"]["NORMAL"], "f", 3)
    uvs = accessor(gltf, blob, prim["attributes"]["TEXCOORD_0"], "f", 2)
    index_type = gltf["accessors"][prim["indices"]]["componentType"]
    idx = accessor(gltf, blob, prim["indices"], "I" if index_type == 5125 else "H", 1)
    count = len(pos) // 3
    log("source: vertices", count, "triangles", len(idx) // 3)

    xs, ys, zs = pos[0::3], pos[1::3], pos[2::3]
    low = (min(xs), min(ys), min(zs))
    high = (max(xs), max(ys), max(zs))
    center = tuple((a + b) / 2 for a, b in zip(low, high))
    scale = 1.0 / (high[1] - low[1])
    cx, cy, cz = center

    # Texture islands: vertices connected through triangles share an island.
    parent = list(range(count))
    for t in range(0, len(idx), 3):
        a = idx[t]
        while parent[a] != a:
            parent[a] = parent[parent[a]]
            a = parent[a]
        for other in (idx[t + 1], idx[t + 2]):
            b = other
            while parent[b] != b:
                parent[b] = parent[parent[b]]
                b = parent[b]
            if a != b:
                parent[b] = a
    log("islands found")

    inv = 1.0 / cell
    cells = {}      # cell key -> [sum x, sum y, sum z, count]
    out_index = {}  # (cell key, island) -> output vertex
    out_cell, out_nrm, out_uv = [], [], []
    remap = [0] * count
    for v in range(count):
        x = (pos[3 * v] - cx) * scale
        y = (pos[3 * v + 1] - cy) * scale
        z = (pos[3 * v + 2] - cz) * scale
        key = (int((x + 2.0) * inv) << 40) | (int((y + 2.0) * inv) << 20) | int((z + 2.0) * inv)
        acc = cells.get(key)
        if acc is None:
            cells[key] = [x, y, z, 1]
        else:
            acc[0] += x
            acc[1] += y
            acc[2] += z
            acc[3] += 1

        root = v
        while parent[root] != root:
            root = parent[root]
        pair = (key, root)
        out = out_index.get(pair)
        if out is None:
            out = len(out_cell)
            out_index[pair] = out
            out_cell.append(key)
            out_nrm.append([0.0, 0.0, 0.0])
            out_uv.append([0.0, 0.0, 0])
        n = out_nrm[out]
        n[0] += nrm[3 * v]
        n[1] += nrm[3 * v + 1]
        n[2] += nrm[3 * v + 2]
        uv = out_uv[out]
        uv[0] += uvs[2 * v]
        uv[1] += uvs[2 * v + 1]
        uv[2] += 1
        remap[v] = out
    log("clustered into", len(out_cell), "vertices in", len(cells), "cells")

    triangles = set()
    for t in range(0, len(idx), 3):
        a, b, c = remap[idx[t]], remap[idx[t + 1]], remap[idx[t + 2]]
        ka, kb, kc = out_cell[a], out_cell[b], out_cell[c]
        if ka == kb or kb == kc or ka == kc:
            continue
        if b < a and b < c:
            a, b, c = b, c, a
        elif c < a and c < b:
            a, b, c = c, a, b
        triangles.add((a, b, c))

    # Drop vertices no triangle uses any more.
    used = sorted({i for tri in triangles for i in tri})
    compact = {old: new for new, old in enumerate(used)}
    points, normals, coords = [], [], []
    for old in used:
        acc = cells[out_cell[old]]
        points.append((acc[0] / acc[3], acc[1] / acc[3], acc[2] / acc[3]))
        normals.append(normalized(out_nrm[old]))
        uv = out_uv[old]
        # glTF puts the texture origin at the top left, USD at the bottom left.
        coords.append((uv[0] / uv[2], 1.0 - uv[1] / uv[2]))
    faces = [(compact[a], compact[b], compact[c]) for a, b, c in triangles]
    log("mesh: vertices", len(points), "triangles", len(faces))
    return points, normals, coords, faces


# ---------------------------------------------------------------- head frame

def reframe(points, normals):
    """Moves the scan into the head frame: head one unit tall, centered, facing +Z."""
    scale = 1.0 / (HEAD_TOP - HEAD_CHIN)
    middle = (HEAD_TOP + HEAD_CHIN) / 2
    moved = [(-(z - HEAD_SIDE_CENTER) * scale, (y - middle) * scale, (x - HEAD_DEPTH_CENTER) * scale)
             for x, y, z in points]
    turned = [(-nz, ny, nx) for nx, ny, nz in normals]
    return moved, turned


# ---------------------------------------------------------------- USD

def number_list(rows, fmt):
    return ", ".join("(" + ", ".join(fmt % c for c in row) + ")" for row in rows)


def mesh_block(name, points, normals, coords, faces, material):
    lines = [
        '    def Mesh "%s" (prepend apiSchemas = ["MaterialBindingAPI"])' % name,
        "    {",
        "        uniform bool doubleSided = 0",
        "        int[] faceVertexCounts = [%s]" % ", ".join(["3"] * len(faces)),
        "        int[] faceVertexIndices = [%s]" % ", ".join("%d, %d, %d" % f for f in faces),
        "        rel material:binding = </Head/Materials/%s>" % material,
        "        point3f[] points = [%s]" % number_list(points, "%.5f"),
        "        uniform token subdivisionScheme = \"none\"",
    ]
    if normals:
        lines += [
            "        normal3f[] normals = [%s] (" % number_list(normals, "%.3f"),
            '            interpolation = "vertex"',
            "        )",
        ]
    if coords:
        lines += [
            "        texCoord2f[] primvars:st = [%s] (" % number_list(coords, "%.5f"),
            '            interpolation = "vertex"',
            "        )",
        ]
    lines.append("    }")
    return "\n".join(lines)


SKIN_MATERIAL = """        def Material "Skin"
        {
            token outputs:surface.connect = </Head/Materials/Skin/Surface.outputs:surface>

            def Shader "Surface"
            {
                uniform token info:id = "UsdPreviewSurface"
                color3f inputs:diffuseColor.connect = </Head/Materials/Skin/Texture.outputs:rgb>
                float inputs:metallic = 0
                float inputs:roughness = 0.75
                token outputs:surface
            }

            def Shader "Reader"
            {
                uniform token info:id = "UsdPrimvarReader_float2"
                string inputs:varname = "st"
                float2 outputs:result
            }

            def Shader "Texture"
            {
                uniform token info:id = "UsdUVTexture"
                asset inputs:file = @textures/head.jpg@
                float2 inputs:st.connect = </Head/Materials/Skin/Reader.outputs:result>
                token inputs:sourceColorSpace = "sRGB"
                float3 outputs:rgb
            }
        }
"""


def write_usdz(path, meshes, materials, texture):
    """meshes: list of mesh_block strings. Packages them with the texture into a .usdz."""
    work = tempfile.mkdtemp(prefix="head-usd-")
    try:
        os.makedirs(os.path.join(work, "textures"))
        shutil.copy(texture, os.path.join(work, "textures", "head.jpg"))
        with open(os.path.join(work, "Head.usda"), "w") as f:
            f.write('#usda 1.0\n(\n    defaultPrim = "Head"\n    metersPerUnit = 1\n    upAxis = "Y"\n)\n\n')
            f.write('def Xform "Head" (\n    kind = "component"\n)\n{\n')
            f.write("\n\n".join(meshes))
            f.write('\n\n    def Scope "Materials"\n    {\n')
            f.write("\n".join(materials))
            f.write("    }\n}\n")
        subprocess.run(["usdcat", "-o", "Head.usdc", "Head.usda"], cwd=work, check=True)
        if os.path.exists(path):
            os.remove(path)
        subprocess.run(["usdzip", os.path.abspath(path), "Head.usdc", "textures/head.jpg"], cwd=work, check=True)
    finally:
        shutil.rmtree(work, ignore_errors=True)


# ---------------------------------------------------------------- scalp map

def build_sections(points):
    """The outline of the head at each height: center and half size in x and z."""
    steps = 40
    bands = [[] for _ in range(steps + 1)]
    for x, y, z in points:
        i = int(round((y + 0.5) * steps))
        if 0 <= i <= steps:
            bands[i].append((x, z))
    sections = []
    for i, band in enumerate(bands):
        if len(band) < 8:
            continue
        xs = [p[0] for p in band]
        zs = [p[1] for p in band]
        sections.append([
            round(-0.5 + i / steps, 4),
            round((min(xs) + max(xs)) / 2, 4), round((min(zs) + max(zs)) / 2, 4),
            round((max(xs) - min(xs)) / 2, 4), round((max(zs) - min(zs)) / 2, 4),
        ])
    return sections


def build_dots(points, normals, faces):
    """Casts a golden-angle whorl of rays out from the skull and keeps the hits on the scalp."""
    rows, columns = 64, 128
    ox, oy, oz = SKULL

    def bin_of(p):
        d = normalized((p[0] - ox, p[1] - oy, p[2] - oz))
        polar = math.acos(max(-1.0, min(1.0, d[0])))
        around = math.atan2(d[2], d[1]) + math.pi
        return min(rows - 1, int(polar / math.pi * rows)), min(columns - 1, int(around / (2 * math.pi) * columns))

    vertex_bins = [bin_of(p) for p in points]
    grid = {}
    for face_index, face in enumerate(faces):
        cells = [vertex_bins[i] for i in face]
        row_low, row_high = min(c[0] for c in cells), max(c[0] for c in cells)
        col_low, col_high = min(c[1] for c in cells), max(c[1] for c in cells)
        if row_low <= 1 or row_high >= rows - 2:
            spans = [range(columns)]
        elif col_high - col_low > columns // 2:
            spans = [range(col_high, columns), range(0, col_low + 1)]
        else:
            spans = [range(col_low, col_high + 1)]
        for row in range(row_low, row_high + 1):
            for span in spans:
                for col in span:
                    grid.setdefault((row, col), []).append(face_index)

    pole = normalized(POLE)
    side = normalized(cross(pole, (1.0, 0.0, 0.0)))
    other = cross(pole, side)
    golden = math.pi * (3 - math.sqrt(5))
    dots = []
    for i in range(DOT_CANDIDATES):
        cos_polar = 1 - (i + 0.5) / DOT_CANDIDATES * (1 - math.cos(DOT_MAX_POLAR))
        sin_polar = math.sqrt(max(0.0, 1 - cos_polar * cos_polar))
        angle = i * golden
        d = tuple(pole[k] * cos_polar + (side[k] * math.cos(angle) + other[k] * math.sin(angle)) * sin_polar
                  for k in range(3))

        best = None
        for face_index in grid.get(bin_of((ox + d[0], oy + d[1], oz + d[2])), ()):
            a, b, c = faces[face_index]
            v0, v1, v2 = points[a], points[b], points[c]
            e1 = (v1[0] - v0[0], v1[1] - v0[1], v1[2] - v0[2])
            e2 = (v2[0] - v0[0], v2[1] - v0[1], v2[2] - v0[2])
            p = cross(d, e2)
            det = e1[0] * p[0] + e1[1] * p[1] + e1[2] * p[2]
            if abs(det) < 1e-12:
                continue
            s = (ox - v0[0], oy - v0[1], oz - v0[2])
            u = (s[0] * p[0] + s[1] * p[1] + s[2] * p[2]) / det
            if u < 0 or u > 1:
                continue
            q = cross(s, e1)
            v = (d[0] * q[0] + d[1] * q[1] + d[2] * q[2]) / det
            if v < 0 or u + v > 1:
                continue
            t = (e2[0] * q[0] + e2[1] * q[1] + e2[2] * q[2]) / det
            if 0 < t < DOT_MAX_REACH and (best is None or t > best[0]):
                best = (t, a, b, c, u, v)
        if best is None:
            continue

        t, a, b, c, u, v = best
        x, y, z = ox + d[0] * t, oy + d[1] * t, oz + d[2] * t
        if y < lerp_keys(HAIRLINE, z):
            continue
        w = 1 - u - v
        normal = normalized(tuple(normals[a][k] * w + normals[b][k] * u + normals[c][k] * v for k in range(3)))

        thinning = thinning_at(x, y, z, i)
        dots.append([round(k, 4) for k in (x, y, z) + normal] + [round(thinning, 2)])
    return dots


# ---------------------------------------------------------------- regrowth layer

class Bitmap:
    """A 24-bit .bmp held in memory, addressed with texture coordinates' v (0 at the bottom)."""

    def __init__(self, path):
        with open(path, "rb") as f:
            raw = f.read()
        self.start, = struct.unpack_from("<I", raw, 10)
        self.width, height = struct.unpack_from("<ii", raw, 18)
        depth, = struct.unpack_from("<H", raw, 28)
        if depth != 24:
            raise SystemExit("expected a 24-bit bitmap")
        self.top_down = height < 0
        self.height = abs(height)
        self.row = (self.width * 3 + 3) & ~3
        self.data = bytearray(raw)

    def index(self, x, y):
        """Byte offset of the texel in column x, row y counted from the bottom."""
        line = self.height - 1 - y if self.top_down else y
        return self.start + line * self.row + x * 3


def lattice_noise(seed, size=64):
    """Smooth 2D noise between 0 and 1 that repeats every `size` cells."""
    state = seed
    values = []
    for _ in range(size * size):
        state = (state * 1103515245 + 12345) & 0x7FFFFFFF
        values.append(state / 0x7FFFFFFF)

    def sample(x, y):
        x0, y0 = math.floor(x), math.floor(y)
        fx, fy = x - x0, y - y0
        fx, fy = fx * fx * (3 - 2 * fx), fy * fy * (3 - 2 * fy)
        a = values[(y0 % size) * size + x0 % size]
        b = values[(y0 % size) * size + (x0 + 1) % size]
        c = values[((y0 + 1) % size) * size + x0 % size]
        d = values[((y0 + 1) % size) * size + (x0 + 1) % size]
        return (a + (b - a) * fx) * (1 - fy) + (c + (d - c) * fx) * fy

    return sample


def covered_pixels(corners, tolerance):
    """Pixels whose centers lie inside a 2D triangle (or within `tolerance` pixels of it),
    each with its three barycentric weights."""
    (x0, y0), (x1, y1), (x2, y2) = corners
    area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0)
    if abs(area) < 1e-9:
        return
    lengths = (math.hypot(x2 - x1, y2 - y1), math.hypot(x0 - x2, y0 - y2), math.hypot(x1 - x0, y1 - y0))
    for py in range(math.floor(min(y0, y1, y2) - tolerance), math.ceil(max(y0, y1, y2) + tolerance) + 1):
        for px in range(math.floor(min(x0, x1, x2) - tolerance), math.ceil(max(x0, x1, x2) + tolerance) + 1):
            e0 = ((x2 - x1) * (py - y1) - (y2 - y1) * (px - x1)) / area
            e1 = ((x0 - x2) * (py - y2) - (y0 - y2) * (px - x2)) / area
            e2 = 1 - e0 - e1
            # A weight times the triangle's height over that edge is the distance to the edge.
            reach = abs(area)
            if (e0 * reach < -tolerance * lengths[0] or e1 * reach < -tolerance * lengths[1]
                    or e2 * reach < -tolerance * lengths[2]):
                continue
            yield px, py, e0, e1, e2


def donor_patch(points, normals, coords, faces, texture):
    """The dense hair on the back of the head as a flat picture, looked at from behind:
    rows of (r, g, b), with DONOR_X across and DONOR_Y up."""
    scale = DONOR_PIXELS_PER_UNIT
    width = int((DONOR_X[1] - DONOR_X[0]) * scale)
    height = int((DONOR_Y[1] - DONOR_Y[0]) * scale)
    patch = [[None] * width for _ in range(height)]
    for face in faces:
        if any(normals[i][2] > -0.25 for i in face):
            continue
        flat = [((points[i][0] - DONOR_X[0]) * scale - 0.5, (points[i][1] - DONOR_Y[0]) * scale - 0.5)
                for i in face]
        if all(not (-4 <= x < width + 4 and -4 <= y < height + 4) for x, y in flat):
            continue
        for px, py, a, b, c in covered_pixels(flat, 0.6):
            if not (0 <= px < width and 0 <= py < height) or patch[py][px] is not None:
                continue
            u = coords[face[0]][0] * a + coords[face[1]][0] * b + coords[face[2]][0] * c
            v = coords[face[0]][1] * a + coords[face[1]][1] * b + coords[face[2]][1] * c
            at = texture.index(min(texture.width - 1, max(0, int(u * texture.width))),
                               min(texture.height - 1, max(0, int(v * texture.height))))
            patch[py][px] = (texture.data[at + 2], texture.data[at + 1], texture.data[at])

    # Pixels no triangle reached take the color of a filled neighbor.
    filled = [rgb for row in patch for rgb in row if rgb is not None]
    if not filled:
        raise SystemExit("no hair found on the back of the head")
    average = tuple(sum(rgb[k] for rgb in filled) // len(filled) for k in range(3))
    for _ in range(6):
        holes = [(x, y) for y in range(height) for x in range(width) if patch[y][x] is None]
        if not holes:
            break
        fills = {}
        for x, y in holes:
            near = [patch[j][i] for i, j in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                    if 0 <= i < width and 0 <= j < height and patch[j][i] is not None]
            if near:
                fills[(x, y)] = near[0]
        for (x, y), rgb in fills.items():
            patch[y][x] = rgb
    for row in patch:
        for x, rgb in enumerate(row):
            if rgb is None:
                row[x] = average
    return patch


def mirrored(value, size):
    """Folds a coordinate back and forth across 0...size, so a tiled patch has no seams."""
    value %= 2 * size
    return 2 * size - value if value > size else value


def paint_regrowth(points, normals, coords, faces, texture):
    """The hair that fills in the thin top of the head, as a layer to lay over `texture`:
    RGBA, rows from the top down, clear wherever the head stays as it is. Returns the
    layer and how many texels it covers."""
    patch = donor_patch(points, normals, coords, faces, texture)
    rows, columns = len(patch), len(patch[0])
    coarse, fine = lattice_noise(11), lattice_noise(29)
    scale = DONOR_PIXELS_PER_UNIT
    width, height = texture.width, texture.height

    def in_texture(face):
        return [(coords[i][0] * width - 0.5, coords[i][1] * height - 0.5) for i in face]

    # Only triangles on the upper scalp can take new hair.
    scalp, rest = [], []
    for face in faces:
        corners = [points[i] for i in face]
        on_scalp = (max(p[1] for p in corners) >= 0.18
                    and max(p[1] - lerp_keys(HAIRLINE, p[2]) for p in corners) >= -0.04)
        (scalp if on_scalp else rest).append(face)

    # The texture is an atlas: pieces of the head lie in it side by side, and a piece of
    # scalp can have a piece of cheek for a neighbor. The layer spreads past the edge of
    # each piece of scalp, and must not spread onto texels another piece draws from.
    free, hair, taken = 0, 1, 2
    owner = bytearray(width * height)
    cell = 32
    near_scalp = set()
    for face in scalp:
        flat = in_texture(face)
        reach = REGROWTH_SPREAD + 2
        for cy in range(int((min(v for _, v in flat) - reach) // cell), int((max(v for _, v in flat) + reach) // cell) + 1):
            for cx in range(int((min(u for u, _ in flat) - reach) // cell), int((max(u for u, _ in flat) + reach) // cell) + 1):
                near_scalp.add((cx, cy))
    for face in rest:
        flat = in_texture(face)
        columns_hit = range(int(min(u for u, _ in flat) // cell), int(max(u for u, _ in flat) // cell) + 1)
        rows_hit = range(int(min(v for _, v in flat) // cell), int(max(v for _, v in flat) // cell) + 1)
        if not any((cx, cy) in near_scalp for cy in rows_hit for cx in columns_hit):
            continue
        for px, py, _, _, _ in covered_pixels(flat, 1.0):
            if 0 <= px < width and 0 <= py < height:
                owner[py * width + px] = taken

    layer = bytearray(width * height * 4)
    painted = 0

    def paint(face, tolerance, may_take):
        nonlocal painted
        corners = [points[i] for i in face]
        for px, py, a, b, c in covered_pixels(in_texture(face), tolerance):
            if not (0 <= px < width and 0 <= py < height) or owner[py * width + px] not in may_take:
                continue
            owner[py * width + px] = hair
            x = corners[0][0] * a + corners[1][0] * b + corners[2][0] * c
            y = corners[0][1] * a + corners[1][1] * b + corners[2][1] * c
            z = corners[0][2] * a + corners[1][2] * b + corners[2][2] * c

            # A ragged line where the new hair starts. Toward that line the hair gives out
            # strand by strand, not as an even veil: where it is half grown, half of the
            # strands are there.
            above = y - lerp_keys(HAIRLINE, z) + (coarse(x * 14, z * 14) - 0.5) * 0.07
            grown = smooth(-0.01, 0.10, above) * smooth(0.2, 0.34, y)
            strand = fine(x * 260, z * 60) - 0.5
            cover = REGROWTH_COVER * smooth(0.25, 0.75, grown + strand * 2.4 * grown * (1 - grown))
            if cover < 0.01:
                continue

            # The top of the head, seen from above, takes the back of the head seen from behind.
            dx = mirrored((x - DONOR_X[0]) * scale, columns - 1)
            dy = mirrored((z + 0.5) * scale, rows - 1)
            r, g, b2 = patch[min(rows - 1, int(dy))][min(columns - 1, int(dx))]
            at = ((height - 1 - py) * width + px) * 4
            layer[at], layer[at + 1], layer[at + 2], layer[at + 3] = r, g, b2, int(cover * 255 + 0.5)
            painted += 1

    # First every texel inside a triangle of scalp, whoever its neighbors are; then the
    # spread, onto texels nothing else draws from.
    for face in scalp:
        paint(face, 0.0, (free, taken))
    for face in scalp:
        paint(face, REGROWTH_SPREAD, (free,))
    return layer, painted


def write_png(path, width, height, rgba):
    def chunk(tag, data):
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    stride = width * 4
    raw = bytearray()
    for y in range(height):
        raw.append(0)
        raw += rgba[y * stride:(y + 1) * stride]
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n"
                + chunk(b"IHDR", struct.pack(">IIBBBBB", width, height, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(bytes(raw), 9))
                + chunk(b"IEND", b""))


def write_regrowth(points, normals, coords, faces, source_jpeg, path):
    work = tempfile.mkdtemp(prefix="head-regrowth-")
    try:
        bitmap = os.path.join(work, "head.bmp")
        subprocess.run(["sips", "-s", "format", "bmp", source_jpeg, "--out", bitmap], check=True, capture_output=True)
        texture = Bitmap(bitmap)
        layer, painted = paint_regrowth(points, normals, coords, faces, texture)
        write_png(path, texture.width, texture.height, layer)
        return painted
    finally:
        shutil.rmtree(work, ignore_errors=True)


# ---------------------------------------------------------------- main

def load_mesh(source, cell, cache):
    if cache and os.path.exists(cache):
        with open(cache, "rb") as f:
            return pickle.load(f)
    gltf, blob = read_glb(source)
    mesh = simplify(gltf, blob, cell)
    if cache:
        with open(cache, "wb") as f:
            pickle.dump(mesh, f)
    return mesh


def extract_texture(source, path):
    gltf, blob = read_glb(source)
    view = gltf["bufferViews"][gltf["images"][0]["bufferView"]]
    start = view.get("byteOffset", 0)
    with open(path, "wb") as f:
        f.write(blob[start:start + view["byteLength"]])
    size = subprocess.run(["sips", "-g", "pixelWidth", path], capture_output=True, text=True).stdout
    width = int(size.strip().split()[-1])
    log("texture width", width)
    if width > 2048:
        subprocess.run(["sips", "-Z", "2048", path], check=True, capture_output=True)


def main():
    args = sys.argv[1:]
    if len(args) < 2:
        raise SystemExit(__doc__)
    source, out_dir = args[0], args[1]
    cell = float(args[args.index("--cell") + 1]) if "--cell" in args else 0.0068
    cache = args[args.index("--cache") + 1] if "--cache" in args else None

    points, normals, coords, faces = load_mesh(source, cell, cache)
    points, normals = reframe(points, normals)
    log("mesh: vertices", len(points), "triangles", len(faces))

    work = tempfile.mkdtemp(prefix="head-tex-")
    try:
        texture = os.path.join(work, "head.jpg")
        extract_texture(source, texture)
        os.makedirs(out_dir, exist_ok=True)
        usdz = os.path.join(out_dir, "Head.usdz")
        write_usdz(usdz, [mesh_block("Mesh", points, normals, coords, faces, "Skin")], [SKIN_MATERIAL], texture)
        log("wrote", usdz, os.path.getsize(usdz), "bytes")
        regrowth = os.path.join(out_dir, "HeadRegrowth.png")
        painted = write_regrowth(points, normals, coords, faces, texture, regrowth)
        log("wrote", regrowth, os.path.getsize(regrowth), "bytes,", painted, "texels of new hair")
    finally:
        shutil.rmtree(work, ignore_errors=True)

    sections = build_sections(points)
    dots = build_dots(points, normals, faces)
    # The box around the mesh, so the app can put it back in the head frame whatever
    # units the USD loader hands it.
    bounds = [round(f(p[k] for p in points), 4) for f in (min, max) for k in range(3)]
    scalp = os.path.join(out_dir, "HeadScalp.json")
    with open(scalp, "w") as f:
        json.dump({"dots": dots, "sections": sections, "bounds": bounds}, f, separators=(",", ":"))
    log("wrote", scalp, "dots", len(dots), "sections", len(sections))


if __name__ == "__main__":
    main()
