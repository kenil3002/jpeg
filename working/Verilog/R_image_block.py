import numpy as np
from PIL import Image

# ===== SETTINGS =====
INPUT_FILE = "image_blocks.txt"
OUTPUT_IMAGE = "back_test.png"
WIDTH = 256      # original image width
HEIGHT = 256     # original image height
BLOCK_SIZE = 8
BITS = 8         # signed 8-bit

# ===== HELPER =====
def from_twos_complement(bin_str, bits):
    val = int(bin_str, 2)
    if val >= (1 << (bits - 1)):
        val -= (1 << bits)
    return val

# ===== READ BINARY FILE =====
with open(INPUT_FILE, "r") as f:
    data = [from_twos_complement(line.strip(), BITS) for line in f]

data = np.array(data, dtype=np.int16)

expected = WIDTH * HEIGHT
if len(data) != expected:
    raise ValueError(f"Pixel count mismatch! Expected {expected}, got {len(data)}")

# Add 128 back to restore pixel range
data = data + 128
data = np.clip(data, 0, 255)

# ===== REBUILD IMAGE FROM BLOCKS =====
img = np.zeros((HEIGHT, WIDTH), dtype=np.uint8)

idx = 0
for by in range(0, HEIGHT, BLOCK_SIZE):
    for bx in range(0, WIDTH, BLOCK_SIZE):
        block_vals = data[idx:idx + BLOCK_SIZE * BLOCK_SIZE]
        idx += BLOCK_SIZE * BLOCK_SIZE

        block = block_vals.reshape((BLOCK_SIZE, BLOCK_SIZE))
        img[by:by+BLOCK_SIZE, bx:bx+BLOCK_SIZE] = block

# ===== SAVE IMAGE =====
Image.fromarray(img, mode="L").save(OUTPUT_IMAGE)

print("Reconstruction complete →", OUTPUT_IMAGE)