"""Small helpers for turns (3x3 matrices and quaternions x, y, z, w) and for smoothing over time."""
import numpy as np


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def quat(m):
    """Matrix to quaternion, with neighbours in time on the same side."""
    k = np.stack([1 + m[..., 0, 0] - m[..., 1, 1] - m[..., 2, 2], 1 - m[..., 0, 0] + m[..., 1, 1] - m[..., 2, 2],
                  1 - m[..., 0, 0] - m[..., 1, 1] + m[..., 2, 2], 1 + m[..., 0, 0] + m[..., 1, 1] + m[..., 2, 2]], -1)
    a, b, c = m[..., 2, 1] - m[..., 1, 2], m[..., 0, 2] - m[..., 2, 0], m[..., 1, 0] - m[..., 0, 1]
    d, e, f = m[..., 0, 1] + m[..., 1, 0], m[..., 0, 2] + m[..., 2, 0], m[..., 1, 2] + m[..., 2, 1]
    all_ = np.stack([np.stack([k[..., 0], d, e, a], -1), np.stack([d, k[..., 1], f, b], -1),
                     np.stack([e, f, k[..., 2], c], -1), np.stack([a, b, c, k[..., 3]], -1)], -2)
    best = np.argmax(k, -1)
    return same_side(unit(np.take_along_axis(all_, best[..., None, None], -2)[..., 0, :]))


def same_side(q):
    q = q.copy()
    if q.ndim == 2 and len(q) > 1:
        flip = np.cumprod(np.where(np.sum(q[1:] * q[:-1], -1) < 0, -1.0, 1.0))
        q[1:] *= flip[:, None]
    return q


def mat(q):
    x, y, z, w = np.moveaxis(unit(q), -1, 0)
    return np.stack([1 - 2 * (y * y + z * z), 2 * (x * y - z * w), 2 * (x * z + y * w),
                     2 * (x * y + z * w), 1 - 2 * (x * x + z * z), 2 * (y * z - x * w),
                     2 * (x * z - y * w), 2 * (y * z + x * w), 1 - 2 * (x * x + y * y)], -1).reshape(q.shape[:-1] + (3, 3))


def yaw_turn(a):
    a = np.asarray(a, float)
    c, s, o, z = np.cos(a), np.sin(a), np.ones_like(a), np.zeros_like(a)
    return np.stack([c, z, s, z, o, z, -s, z, c], -1).reshape(a.shape + (3, 3))


def part(m, k):
    """A share k of each turn."""
    q = quat(m).reshape(-1, 4)
    q = np.where(q[:, 3:] < 0, -q, q)
    a = np.arccos(np.clip(q[:, 3], -1, 1)) * np.broadcast_to(k, len(q))
    return mat(np.concatenate([unit(q[:, :3]) * np.sin(a)[:, None], np.cos(a)[:, None]], 1)).reshape(m.shape)


def between(a, b, k):
    return a @ part(np.swapaxes(a, -1, -2) @ b, k)


def soft(x, sigma):
    """Gaussian smoothing along time. sigma in frames."""
    if sigma < 0.3 or len(x) < 3:
        return x
    r = int(np.ceil(sigma * 3))
    k = np.exp(-0.5 * (np.arange(-r, r + 1) / sigma) ** 2)
    k /= k.sum()
    flat = x.reshape(len(x), -1)
    pad = np.concatenate([np.repeat(flat[:1], r, 0), flat, np.repeat(flat[-1:], r, 0)])
    return np.stack([np.convolve(pad[:, c], k, "valid") for c in range(flat.shape[1])], 1).reshape(x.shape)


def soft_turn(m, sigma):
    return mat(soft(quat(m), sigma))
