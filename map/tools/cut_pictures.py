"""Finds which pieces of the large pictures of a map can ever be seen, for cut_picture.gd.

Run it after changing a map or its pictures, from the folder of the project:

    python map/tools/cut_pictures.py

It needs numpy, scipy and pillow. It turns the nodes named in MAPS into CutPictures the first time, and
only replaces their pieces after that.
"""

import re

import numpy as np
from PIL import Image
from scipy import ndimage

GRAIN = 4  # map pixels to a cell of the masks
STEP = 16  # map pixels between the places the view is tried from
EDGE = 4  # map pixels that smaller versions of a picture may blur its edges by
CELL = 24  # pixels of the picture in a cell of the cut

# seen_from is where the middle of the view can be, half is the most it shows to each side.
# "cut" are the nodes to cut, with how far a shader moves their paint in map pixels.
MAPS = {
    "map/bell_gate/bell_gate.tscn": {
        "seen_from": (-560, -480, 560, -50),
        "half": (980, 560),
        "look": (0, -150),
        "cut": {
            "Backdrop/Sky/Air": 0, "Backdrop/RangeFar/Picture": 0, "Backdrop/RangeNear/Picture": 0,
            "Backdrop/Valley/Picture": 0, "Backdrop/Valley/Trees": 5, "Backdrop/Cliffs/Picture": 0,
            "Ground/Crag": 0,
        },
        "hides": ["Ground/Terrace", "Towers/TowerLeft", "Towers/TowerRight"],
    },
    "map/wyrms_rest/wyrms_rest.tscn": {
        "seen_from": (-1100, -600, 1100, 80),
        "half": (1100, 810),
        "look": (0, -150),
        "cut": {
            "Backdrop/Sky/Air": 0, "Backdrop/Peaks/Picture": 0, "Backdrop/Woods/Picture": 0,
            "Cliffs/West": 0, "Cliffs/East": 0, "Scenery/Ribs": 0, "Scenery/Skull": 0,
            "Ground/RockWest": 0, "Ground/RockMid": 0, "Ground/RockEast": 0,
        },
        "hides": [],
    },
}

# Pictures whose size has to be a multiple of a number. The sway belongs to valley_trees, at half its size.
PADDED = {
    "map/bell_gate/textures/cliffs.png": 4,
    "map/bell_gate/textures/valley.png": 4,
    "map/bell_gate/textures/valley_trees.png": 4,
    "map/bell_gate/textures/valley_sway.png": 2,
    "map/wyrms_rest/textures/ground_east.png": 4,
    "map/wyrms_rest/textures/ground_mid.png": 4,
    "map/wyrms_rest/textures/ground_west.png": 4,
    "map/wyrms_rest/textures/rock_east.png": 4,
    "map/wyrms_rest/textures/rock_west.png": 4,
}


class Layer:
    """One picture of a map: where it is painted and where it is solid, in cells of the masks."""


def numbers(text):
    return [float(part) for part in re.findall(r"-?\d+(?:\.\d+)?(?:e-?\d+)?", text)]


def read_scene(path):
    text = open(path, encoding="utf-8").read()
    files = dict(re.findall(r'\[ext_resource type="Texture2D"[^\]]*path="res://([^"]+)" id="([^"]+)"', text))
    files = {name: file for file, name in files.items()}
    nodes = []
    for found in re.finditer(r'\[node name="([^"]+)"[^\]]*?parent="([^"]*)"[^\]]*\]\n(?:(?!\[)[^\n]*\n?)*', text):
        block = found[0]
        values = dict(re.findall(r"^([\w/]+) = (.*)$", block, re.M))
        name = found[1] if found[2] == "." else found[2] + "/" + found[1]
        nodes.append((name, block, values))
    return text, files, nodes


def vector(values, key, default):
    return np.array(numbers(values[key].split("(", 1)[1])) if key in values else np.array(default, float)


def build(name, values, layers_by_name, files, origin, shape, sway):
    layer = Layer()
    layer.name = name
    parent = layers_by_name.get(name.rsplit("/", 1)[0], {})
    layer.distance = float(parent.get("distance", 0.5)) if "script" in parent else 0.0
    layer.place = vector(values, "position", (0, 0))
    layer.scale = vector(values, "scale", (1, 1))
    offset = vector(values, "offset", (0, 0))
    layer.texture = None
    if "texture" in values:
        layer.texture = values["texture"]
        picture = Image.open(files[re.search(r'"(.+)"', values["texture"])[1]]).convert("RGBA")
        corner = numbers(values["whole"].split("(", 1)[1])[:2] if "whole" in values else offset
        layer.whole = (*corner, *picture.size)
        alpha = np.asarray(picture)[..., 3]
    elif "whole" in values:
        layer.whole = tuple(numbers(values["whole"].split("(", 1)[1]))
        alpha = None
    else:
        corners = np.array(numbers(values["polygon"].split("(", 1)[1])).reshape(-1, 2)
        layer.whole = (*corners.min(0), *(corners.max(0) - corners.min(0)))
        alpha = None
    # Each cell of the masks looks at all the pixels in it.
    start = layer.place + np.array(layer.whole[:2]) * layer.scale
    size = np.array(layer.whole[2:]) * layer.scale
    layer.painted = np.zeros(shape, bool)
    layer.solid = np.zeros(shape, bool)
    if alpha is None:
        a = np.ceil((start - origin) / GRAIN).astype(int).clip(0)
        b = np.floor((start + size - origin) / GRAIN).astype(int)
        layer.painted[a[1]:b[1], a[0]:b[0]] = True
        layer.solid = layer.painted.copy()
        return layer
    ys, xs = np.arange(alpha.shape[0]), np.arange(alpha.shape[1])
    ys = ((start[1] + (ys + 0.5) * layer.scale[1] - origin[1]) / GRAIN).astype(int)
    xs = ((start[0] + (xs + 0.5) * layer.scale[0] - origin[0]) / GRAIN).astype(int)
    most = np.zeros(shape, np.uint8)
    least = np.full(shape, 255, np.uint8)
    index = np.ix_(ys, xs)
    np.maximum.at(most, index, alpha)
    np.minimum.at(least, index, alpha)
    layer.painted = most > 0
    inside = np.zeros(shape, bool)
    inside[ys.min() + 1:ys.max(), xs.min() + 1:xs.max()] = True
    layer.solid = (least == 255) & inside & (sway == 0)
    return layer


def square(width):
    return np.ones((width * 2 + 1,) * 2, bool)


def cut(layer, nearer, plan, origin, sway):
    """Returns the pieces of the layer that are seen from anywhere."""
    grow = int(np.ceil((EDGE + sway) / GRAIN))
    painted = ndimage.binary_dilation(layer.painted, square(grow))
    seen = np.zeros_like(painted)
    shrink = int(np.ceil((EDGE + STEP / 2) / GRAIN))
    solids = [(other.distance, ndimage.binary_erosion(other.solid, square(shrink))) for other in nearer]
    solids = [(distance, solid) for distance, solid in solids if solid.any()]
    look, half = np.array(plan["look"]), np.array(plan["half"])
    x0, y0, x1, y1 = plan["seen_from"]
    fixed = np.zeros_like(painted)
    moving = []
    for distance, solid in solids:
        if distance == layer.distance:
            fixed |= solid
        else:
            moving.append((distance, solid))
    painted &= ~fixed
    height, width = painted.shape
    for y in np.arange(y0, y1 + STEP, STEP):
        for x in np.arange(x0, x1 + STEP, STEP):
            away = np.array((x, y)) - look
            # The part of the layer in view, with room for half a step.
            middle = np.array((x, y)) - away * layer.distance
            a = np.floor((middle - half - STEP - origin) / GRAIN).astype(int).clip(0)
            b = np.ceil((middle + half + STEP - origin) / GRAIN).astype(int)
            b = np.minimum(b, (width, height))
            view = np.s_[a[1]:b[1], a[0]:b[0]]
            left = painted[view] & ~seen[view]
            if not left.any():
                continue
            for distance, solid in moving:
                shift = np.round(away * (layer.distance - distance) / GRAIN).astype(int)
                c, d = a + shift, b + shift
                e, f = np.maximum(c, 0), np.minimum(d, (width, height))
                if (e >= f).any():
                    continue
                left[e[1] - c[1]:f[1] - c[1], e[0] - c[0]:f[0] - c[0]] &= ~solid[e[1]:f[1], e[0]:f[0]]
            seen[view] |= left
    # From cells of the masks to cells of the picture.
    left, top, wide, high = layer.whole
    columns, rows = int(np.ceil(wide / CELL)), int(np.ceil(high / CELL))
    kept = np.zeros((rows, columns), bool)
    for row in range(rows):
        for column in range(columns):
            corner = np.array((left + column * CELL, top + row * CELL))
            a = (layer.place + corner * layer.scale - origin) / GRAIN
            b = (layer.place + (corner + CELL) * layer.scale - origin) / GRAIN
            a, b = np.floor(a).astype(int).clip(0), np.ceil(b).astype(int)
            kept[row, column] = seen[a[1]:b[1], a[0]:b[0]].any()
    return pieces_of(kept, layer.whole), kept.mean()


def pieces_of(kept, whole):
    """Covers the kept cells with few boxes."""
    left, top, wide, high = (int(round(value)) for value in whole)
    todo, boxes = kept.copy(), []
    for row in range(kept.shape[0]):
        column = 0
        while column < kept.shape[1]:
            if not todo[row, column]:
                column += 1
                continue
            end = column
            while end < kept.shape[1] and todo[row, end]:
                end += 1
            bottom = row
            while bottom < kept.shape[0] and todo[bottom, column:end].all():
                bottom += 1
            todo[row:bottom, column:end] = False
            x, y = column * CELL, row * CELL
            boxes += [left + x, top + y, min(end * CELL, wide) - x, min(bottom * CELL, high) - y]
            column = end
    return boxes


def write_node(layer, block, pieces, plan):
    x0, y0, x1, y1 = plan["seen_from"]
    lines = block.rstrip("\n").split("\n")
    head = re.sub(r' type="\w+"', ' type="Node2D"', lines[0])
    dropped = ("script", "texture ", "centered", "offset", "polygon", "whole", "pieces", "seen_from", "most_view")
    kept = [line for line in lines[1:] if line and not line.startswith(dropped)]
    kept.append('script = ExtResource("cut_picture")')
    if layer.texture:
        kept.append("texture = " + layer.texture)
    kept.append("whole = Rect2(%s)" % ", ".join("%g" % value for value in layer.whole))
    kept.append("pieces = PackedInt32Array(%s)" % ", ".join(map(str, pieces)))
    kept.append("seen_from = Rect2(%d, %d, %d, %d)" % (x0, y0, x1 - x0, y1 - y0))
    kept.append("most_view = Vector2(%d, %d)" % tuple(plan["half"]))
    return "\n".join([head] + kept) + "\n\n"


def pad(file, size):
    """Adds empty rows and columns at the right and at the bottom, up to a multiple of size.

    Graphics cards keep compressed pictures in blocks of 4 by 4, so Godot would stretch any others.
    """
    picture = Image.open(file)
    wide, high = (-(-side // size) * size for side in picture.size)
    if (wide, high) != picture.size:
        larger = Image.new(picture.mode, (wide, high))
        larger.paste(picture)
        larger.save(file)


def main():
    for file, size in PADDED.items():
        pad(file, size)
    for path, plan in MAPS.items():
        text, files, nodes = read_scene(path)
        by_name = {name: values for name, _, values in nodes}
        origin, shape = np.array((-2800, -2400)), (4400 // GRAIN, 5600 // GRAIN)
        wanted = [name for name, _, _ in nodes if name in plan["cut"] or name in plan["hides"]]
        layers = [build(name, by_name[name], by_name, files, origin, shape, plan["cut"].get(name, 0)) for name in wanted]
        blocks = {name: block for name, block, _ in nodes}
        for index, layer in enumerate(layers):
            if layer.name not in plan["cut"]:
                continue
            pieces, share = cut(layer, layers[index + 1:], plan, origin, plan["cut"][layer.name])
            print("%-28s %3d%% left, %3d pieces" % (layer.name, share * 100, len(pieces) // 4))
            text = text.replace(blocks[layer.name], write_node(layer, blocks[layer.name], pieces, plan))
        if 'id="cut_picture"' not in text:
            line = '[ext_resource type="Script" path="res://map/cut_picture.gd" id="cut_picture"]\n'
            text = text.replace("[ext_resource", line + "[ext_resource", 1)
        open(path, "w", encoding="utf-8", newline="\n").write(text)


if __name__ == "__main__":
    main()
