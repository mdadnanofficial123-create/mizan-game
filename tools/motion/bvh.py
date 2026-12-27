"""Reads BVH files into numpy arrays: where every joint is and how it is turned, for every frame."""
import numpy as np


def axis_turn(axis, deg):
    a = np.radians(deg)
    c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a)
    rows = {"X": [o, z, z, z, c, -s, z, s, c], "Y": [c, z, s, z, o, z, -s, z, c], "Z": [c, -s, z, s, c, z, z, z, o]}[axis]
    return np.stack(rows, -1).reshape(a.shape + (3, 3))


class Motion:
    """names, parent, offset [J,3], fps, at [F,J,3], turn [F,J,3,3]. The rest pose has no turns."""

    def rest_at(self):
        out = np.zeros_like(self.offset)
        for j, p in enumerate(self.parent):
            out[j] = self.offset[j] + (out[p] if p >= 0 else 0)
        return out


def read(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        words = f.read().split()
    m = Motion()
    names, parent, offset, channels = [], [], [], []
    i, stack, now = 1, [], -1
    while words[i] != "MOTION":
        w = words[i]
        if w in ("ROOT", "JOINT", "End"):
            names.append(words[i + 1] if w != "End" else names[now] + "_end")
            parent.append(now)
            offset.append([0, 0, 0])
            channels.append([])
            now = len(names) - 1
            i += 2
        elif w == "{":
            stack.append(now)
            i += 1
        elif w == "}":
            stack.pop()
            now = stack[-1] if stack else -1
            i += 1
        elif w == "OFFSET":
            offset[now] = [float(x) for x in words[i + 1:i + 4]]
            i += 4
        elif w == "CHANNELS":
            n = int(words[i + 1])
            channels[now] = words[i + 2:i + 2 + n]
            i += 2 + n
        else:
            raise ValueError("%s: unexpected word %r" % (path, w))
    frames = int(words[i + 2])
    m.fps = 1.0 / float(words[i + 5])
    wide = sum(len(c) for c in channels)
    data = np.array(words[i + 6:], dtype=float)
    frames = min(frames, len(data) // wide)  # Some files promise more frames than they hold.
    data = data[:frames * wide].reshape(frames, wide)
    m.names, m.parent, m.offset = names, parent, np.array(offset, float)
    m.at = np.zeros((frames, len(names), 3))
    m.turn = np.zeros((frames, len(names), 3, 3))
    col = 0
    for j, p in enumerate(parent):
        place = np.tile(m.offset[j], (frames, 1))
        local = np.tile(np.eye(3), (frames, 1, 1))
        for c in channels[j]:
            v = data[:, col]
            col += 1
            if c.endswith("position"):
                # A position channel stands in place of the offset.
                place[:, "XYZ".index(c[0])] = v
            else:
                local = local @ axis_turn(c[0], v)
        if p < 0:
            m.at[:, j], m.turn[:, j] = place, local
        else:
            m.at[:, j] = m.at[:, p] + np.einsum("fab,fb->fa", m.turn[:, p], place)
            m.turn[:, j] = m.turn[:, p] @ local
    return m
