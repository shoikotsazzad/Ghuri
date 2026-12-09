"""Writes assets/textures/noise_rgb.png: tileable fractal noise, a different
pattern in each channel. Used by the surface shader for large-scale colour
variation, dry patches, rain streaks and chipped edges. Original work (CC0)."""
import numpy as np
from PIL import Image

SIZE = 256


def tile_noise(rng, cells):
    """Tileable value noise: random grid, smooth (cosine) interpolation, wraps."""
    grid = rng.random((cells, cells))
    t = np.arange(SIZE) / SIZE * cells
    i0 = np.floor(t).astype(int) % cells
    i1 = (i0 + 1) % cells
    f = t - np.floor(t)
    f = (1 - np.cos(f * np.pi)) * 0.5
    a = grid[i0][:, i0] * (1 - f)[None, :] + grid[i0][:, i1] * f[None, :]
    b = grid[i1][:, i0] * (1 - f)[None, :] + grid[i1][:, i1] * f[None, :]
    return a * (1 - f)[:, None] + b * f[:, None]


def fbm(rng, base, octaves):
    total = np.zeros((SIZE, SIZE))
    amp, norm = 1.0, 0.0
    for o in range(octaves):
        total += tile_noise(rng, base * 2 ** o) * amp
        norm += amp
        amp *= 0.5
    total /= norm
    total = (total - total.min()) / (total.max() - total.min())
    return total


rng = np.random.default_rng(7)
channels = [fbm(rng, 4, 5), fbm(rng, 8, 4), fbm(rng, 16, 3)]
img = np.stack(channels, -1)
Image.fromarray((img * 255).astype(np.uint8)).save("assets/textures/noise_rgb.png")
print("wrote assets/textures/noise_rgb.png")
