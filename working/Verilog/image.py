import sys
import os
sys.path.append(os.path.abspath("../script"))


import numpy as np
from PIL import Image
import matplotlib.pyplot as plt
import fastdct8
import binary_read

# ==============================
# SETTINGS
# ==============================
INPUT_FILE = "data_2d_out.txt"
OUTPUT_IMAGE = "reconstructed_from_hw.png"

# ==============================
# JPEG QUANT MATRIX
# ==============================
Q = np.array([
[16,11,10,16,24,40,51,61],
[12,12,14,19,26,58,60,55],
[14,13,16,24,40,57,69,56],
[14,17,22,29,51,87,80,62],
[18,22,37,56,68,109,103,77],
[24,35,55,64,81,104,113,92],
[49,64,78,87,103,121,120,101],
[72,92,95,98,112,100,103,99]
])

# ==============================
# LOAD HARDWARE 2D DCT
# ==============================
print("Reading hardware DCT output...")
blocks = binary_read.read_txt_binary(INPUT_FILE, 12, 1)
# shape = (8,8,1024)

# ==============================
# QUANTIZATION
# ==============================
print("Applying quantization...")
q_blocks = np.zeros_like(blocks)
for i in range(1024):
    q_blocks[:,:,i] = np.round(blocks[:,:,i] / Q)

# ==============================
# DEQUANTIZATION
# ==============================
print("Applying dequantization...")
dq_blocks = np.zeros_like(blocks)
for i in range(1024):
    dq_blocks[:,:,i] = q_blocks[:,:,i] * Q

# ==============================
# IDCT (column then row)
# ==============================
def idct_1d(b):
    out = np.zeros_like(b)
    for m in range(1024):
        for r in range(8):
            out[r,:,m] = fastdct8.inverse_transform(b[r,:,m])
    return np.transpose(out, (1,0,2))

print("Applying IDCT...")
spatial = idct_1d(idct_1d(dq_blocks))

# ==============================
# RECONSTRUCT IMAGE
# ==============================
print("Reconstructing image...")
img = np.zeros((256,256))

for u in range(8):
    for v in range(32):
        for w in range(32):
            row = u + v*8
            col = w*8
            img[row, col:col+8] = spatial[u,:, w*32 + v]

# undo level shift
img += 128

# clip to valid range
img = np.clip(np.round(img), 0, 255).astype(np.uint8)

Image.fromarray(img).save(OUTPUT_IMAGE)
print("Saved:", OUTPUT_IMAGE)

plt.imshow(img, cmap='gray')
plt.axis("off")
plt.show()
