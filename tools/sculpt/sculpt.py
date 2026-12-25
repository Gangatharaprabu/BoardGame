"""Tiny signed-distance-field sculpting kit: blend soft shapes into organic bodies, add skin detail,
mesh with marching cubes, paint vertex colours from position, and export GLB files for Godot.

Run the generators with the venv python (needs numpy, scipy, scikit-image, trimesh, fast-simplification):
    python tools/sculpt/make_all.py
Models are written to assets/models/*.glb. Units are metres, +Y up, the creature faces +Z, feet at y = 0.
"""
import numpy as np
from scipy import ndimage
from skimage import measure
import trimesh


class Grid:
    def __init__(self, lo, hi, voxel):
        self.lo = np.array(lo, dtype=np.float32)
        self.hi = np.array(hi, dtype=np.float32)
        self.voxel = voxel
        n = np.ceil((self.hi - self.lo) / voxel).astype(int) + 1
        self.n = tuple(int(v) for v in n)
        xs = [self.lo[i] + np.arange(self.n[i], dtype=np.float32) * voxel for i in range(3)]
        self.X, self.Y, self.Z = np.meshgrid(xs[0], xs[1], xs[2], indexing="ij")
        self._noise = {}

    # ---- primitives (each returns a signed distance volume, negative inside)
    def sph(self, c, r):
        return np.sqrt((self.X - c[0]) ** 2 + (self.Y - c[1]) ** 2 + (self.Z - c[2]) ** 2) - r

    def ell(self, c, radii, rot=(0, 0, 0)):
        x, y, z = self._xform(c, rot)
        rx, ry, rz = radii
        k0 = np.sqrt((x / rx) ** 2 + (y / ry) ** 2 + (z / rz) ** 2)
        k1 = np.sqrt((x / (rx * rx)) ** 2 + (y / (ry * ry)) ** 2 + (z / (rz * rz)) ** 2)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-6)

    def cap(self, a, b, ra, rb=None):
        rb = ra if rb is None else rb
        a = np.array(a, dtype=np.float32)
        b = np.array(b, dtype=np.float32)
        ba = b - a
        px, py, pz = self.X - a[0], self.Y - a[1], self.Z - a[2]
        t = np.clip((px * ba[0] + py * ba[1] + pz * ba[2]) / float(ba @ ba), 0.0, 1.0)
        dx, dy, dz = px - t * ba[0], py - t * ba[1], pz - t * ba[2]
        return np.sqrt(dx * dx + dy * dy + dz * dz) - (ra + (rb - ra) * t)

    def box(self, c, half, rad=0.0, rot=(0, 0, 0)):
        x, y, z = self._xform(c, rot)
        qx, qy, qz = np.abs(x) - half[0] + rad, np.abs(y) - half[1] + rad, np.abs(z) - half[2] + rad
        out = np.sqrt(np.maximum(qx, 0) ** 2 + np.maximum(qy, 0) ** 2 + np.maximum(qz, 0) ** 2)
        return out + np.minimum(np.maximum(qx, np.maximum(qy, qz)), 0) - rad

    def torus(self, c, R, r, rot=(0, 0, 0)):
        x, y, z = self._xform(c, rot)
        q = np.sqrt(x * x + z * z) - R
        return np.sqrt(q * q + y * y) - r

    def plane_y(self, y0):
        return y0 - self.Y  # inside below y0 (use with smax to cut)

    def _xform(self, c, rot):
        x, y, z = self.X - c[0], self.Y - c[1], self.Z - c[2]
        ax, ay, az = [np.radians(v) for v in rot]
        if az:
            x, y = x * np.cos(az) + y * np.sin(az), -x * np.sin(az) + y * np.cos(az)
        if ax:
            y, z = y * np.cos(ax) + z * np.sin(ax), -y * np.sin(ax) + z * np.cos(ax)
        if ay:
            x, z = x * np.cos(ay) - z * np.sin(ay), x * np.sin(ay) + z * np.cos(ay)
        return x, y, z

    # ---- noise: smooth random volumes
    def noise(self, size, seed=1):
        """Smooth noise in about -1..1 whose features are `size` metres across."""
        key = (round(size, 4), seed)
        if key not in self._noise:
            rng = np.random.default_rng(seed)
            v = rng.standard_normal(self.n).astype(np.float32)
            v = ndimage.gaussian_filter(v, sigma=max(size / self.voxel / 2.0, 0.3), mode="wrap")
            v /= max(float(np.abs(v).max()), 1e-6)
            self._noise[key] = v * 1.6
        return np.clip(self._noise[key], -1.0, 1.0)

    def sample(self, vol, pts):
        """Trilinear sample of a volume at world points (N,3)."""
        idx = (pts - self.lo) / self.voxel
        return ndimage.map_coordinates(vol, idx.T, order=1, mode="nearest")


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


def smax(a, b, k):
    return -smin(-a, -b, k)


def union(vols, k):
    out = vols[0]
    for v in vols[1:]:
        out = smin(out, v, k)
    return out


def mesh_of(g, vol, faces=18000, colour=None, smooth_iter=0):
    """Marching cubes then decimate. colour(points)->(N,4) uint8 paints the vertices."""
    verts, faces_, _, _ = measure.marching_cubes(vol, level=0.0, spacing=(g.voxel,) * 3, allow_degenerate=False)
    verts = verts + g.lo
    m = trimesh.Trimesh(verts, faces_, process=True)
    if smooth_iter:
        trimesh.smoothing.filter_taubin(m, iterations=smooth_iter)
    if len(m.faces) > faces:
        m = m.simplify_quadric_decimation(face_count=faces)
    if colour is not None:
        m.visual.vertex_colors = colour(np.asarray(m.vertices, dtype=np.float32))
    _ = m.vertex_normals  # cache them so the GLB export includes NORMAL
    return m


def rgba(r, g, b, a=255):
    return np.array([r, g, b, a], dtype=np.float32)


def export(path, parts):
    scene = trimesh.Scene()
    for name, m in parts.items():
        scene.add_geometry(m, node_name=name, geom_name=name)
    scene.export(path)
    print("wrote", path, {k: len(v.faces) for k, v in parts.items()})
