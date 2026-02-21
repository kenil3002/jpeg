# # import numpy as np
# # from PIL import Image
# # import matplotlib.pyplot as plt
# # from scipy.fftpack import idct

# # # ==============================
# # # SETTINGS
# # # ==============================
# # INPUT_FILE = "quantized_output.txt"
# # OUTPUT_IMAGE = "reconstructed_image.png"
# # IMAGE_SIZE = 256
# # BLOCK_SIZE = 8
# # QUALITY = 90   # 50 or 90 (must match testbench)

# # # ==============================
# # # JPEG QUANTIZATION MATRICES
# # # ==============================
# # Q50 = np.array([
# #     [16,11,10,16,24,40,51,61],
# #     [12,12,14,19,26,58,60,55],
# #     [14,13,16,24,40,57,69,56],
# #     [14,17,22,29,51,87,80,62],
# #     [18,22,37,56,68,109,103,77],
# #     [24,35,55,64,81,104,113,92],
# #     [49,64,78,87,103,121,120,101],
# #     [72,92,95,98,112,100,103,99]
# # ])

# # Q90 = np.array([
# #     [3,2,2,3,5,8,10,12],
# #     [2,2,3,4,5,12,12,11],
# #     [3,3,3,5,8,11,14,11],
# #     [3,3,4,6,10,17,16,12],
# #     [4,4,7,11,14,22,21,15],
# #     [5,7,11,13,16,21,23,18],
# #     [10,13,16,17,21,24,24,20],
# #     [14,18,19,20,22,20,21,20]
# # ])

# # Q = Q50 if QUALITY == 50 else Q90

# # print("="*60)
# # print("JPEG RECONSTRUCTION (MATCHED TO YOUR RTL)")
# # print("="*60)

# # # ==============================
# # # STEP 1: READ DATA
# # # ==============================
# # print("\n[1/5] Reading quantized data...")

# # data = []
# # with open(INPUT_FILE) as f:
# #     for line in f:
# #         val = int(line.strip(), 2)
# #         if val >= 2048:
# #             val -= 4096
# #         data.append(val)

# # data = np.array(data)
# # num_blocks = len(data) // 64
# # print("Total blocks:", num_blocks)

# # # ==============================
# # # STEP 2: RESHAPE INTO BLOCKS
# # # ==============================
# # print("\n[2/5] Reshaping into 8x8 blocks...")

# # q_blocks = data.reshape(num_blocks, 8, 8)

# # # ==============================
# # # STEP 3: DEQUANTIZATION
# # # ==============================
# # print("\n[3/5] Dequantization...")

# # dct_blocks = np.zeros_like(q_blocks, dtype=float)

# # for i in range(num_blocks):
# #     dct_blocks[i] = q_blocks[i] * Q

# # # ==============================
# # # ==============================
# # print("\n[4/5] Applying IDCT (hardware matched)...")

# # spatial_blocks = np.zeros_like(dct_blocks)

# # for i in range(num_blocks):

# #     # IMPORTANT: hardware butterfly scaling compensation
# #     block = dct_blocks[i] / 8.0

# #     # Column IDCT then Row IDCT (matches your pipeline)
# #     temp = idct(block, axis=0, norm='ortho')
# #     spatial_blocks[i] = idct(temp, axis=1, norm='ortho')

# # # ==============================
# # # STEP 5: RECONSTRUCT IMAGE
# # # ==============================
# # # ==============================
# # # STEP 5: REBUILD IMAGE (MATCH RTL ORDER)
# # # ==============================
# # print("\n[5/5] Reconstructing image...")

# # img = np.zeros((IMAGE_SIZE, IMAGE_SIZE))

# # blocks_per_row = IMAGE_SIZE // BLOCK_SIZE
# # idx = 0

# # # IMPORTANT: column-major block placement
# # for col_block in range(blocks_per_row):
# #     for row_block in range(blocks_per_row):
# #         r = row_block * 8
# #         c = col_block * 8
# #         img[r:r+8, c:c+8] = spatial_blocks[idx]
# #         idx += 1

# # # Undo level shift
# # img += 128

# # img = np.clip(np.round(img), 0, 255).astype(np.uint8)
# # Image.fromarray(img).save(OUTPUT_IMAGE)



# import numpy as np
# from PIL import Image
# import fastdct8

# # ==============================
# # SETTINGS
# # ==============================
# INPUT_FILE = "quantized_output.txt"
# OUTPUT_IMAGE = "reconstructed_lenna.png"

# IMG_SIZE = 256
# BLOCK = 8
# TOTAL_BLOCKS = (IMG_SIZE // BLOCK) ** 2   # 1024 blocks

# # ==============================
# # JPEG QUANT MATRIX (QF ≈ 90)
# # ==============================
# Q = np.array([
# [16,11,10,16,24,40,51,61],
# [12,12,14,19,26,58,60,55],
# [14,13,16,24,40,57,69,56],
# [14,17,22,29,51,87,80,62],
# [18,22,37,56,68,109,103,77],
# [24,35,55,64,81,104,113,92],
# [49,64,78,87,103,121,120,101],
# [72,92,95,98,112,100,103,99]
# ])

# # ==============================
# # READ 12-bit SIGNED BINARY
# # ==============================
# def bin_to_int(b, bits=12):
#     b = b.strip()

#     # force fixed 12-bit sign extension
#     if len(b) < bits:
#         if b[0] == '1':
#             b = b[0] * (bits - len(b)) + b
#         else:
#             b = '0' * (bits - len(b)) + b
#     else:
#         b = b[-bits:]

#     val = int(b, 2)
#     if val >= 2**(bits-1):
#         val -= 2**bits
#     return val

# print("Reading quantized coefficients...")

# vals = []
# with open(INPUT_FILE) as f:
#     for line in f:
#         line = line.strip()
#         if line:
#             vals.append(bin_to_int(line))

# vals = np.array(vals)

# # reshape to (8,8,1024)
# blocks = vals.reshape(TOTAL_BLOCKS, BLOCK, BLOCK)
# blocks = np.transpose(blocks, (1,2,0))

# # ==============================
# # DEQUANTIZATION
# # ==============================
# print("Applying dequantization...")
# dq = np.zeros_like(blocks, dtype=float)

# for i in range(TOTAL_BLOCKS):
#     dq[:,:,i] = blocks[:,:,i] * Q

# # ==============================
# # 2D IDCT
# # ==============================
# def idct_2d(b):
#     temp = np.zeros_like(b, dtype=float)

#     for m in range(TOTAL_BLOCKS):
#         for r in range(8):
#             temp[r,:,m] = fastdct8.inverse_transform(b[r,:,m])

#     temp = np.transpose(temp, (1,0,2))

#     out = np.zeros_like(temp, dtype=float)

#     for m in range(TOTAL_BLOCKS):
#         for r in range(8):
#             out[r,:,m] = fastdct8.inverse_transform(temp[r,:,m])

#     return out

# print("Applying IDCT...")
# spatial = idct_2d(dq)

# # ==============================
# # 🔥 CORRECT BLOCK RECONSTRUCTION
# # (same as your working reference)
# # ==============================
# print("Reconstructing image (hardware order)...")

# img = np.zeros((IMG_SIZE, IMG_SIZE))

# for u in range(8):
#     for v in range(32):
#         for w in range(32):
#             row = u + v*8
#             col = w*8
#             img[row, col:col+8] = spatial[u,:, w*32 + v]

# # undo level shift
# img += 128

# img = np.clip(np.round(img), 0, 255).astype(np.uint8)

# Image.fromarray(img).save(OUTPUT_IMAGE)

# print("DONE ✅ Saved:", OUTPUT_IMAGE)



"""
Image Reconstruction using fastdct8.py
---------------------------------------
Pipeline:
  1. Load a grayscale image (or generate a test pattern)
  2. Split into 8x8 blocks
  3. Level shift: subtract 128
  4. Apply 2D forward DCT (row-wise then column-wise) using fastdct8.transform
  5. Quantize using JPEG standard luminance matrix Q
  6. Dequantize (multiply back by Q)
  7. Apply 2D inverse DCT using fastdct8.inverse_transform
  8. Level shift: add 128, clip, reconstruct image
  9. Show original vs reconstructed + PSNR

Usage:
  python reconstruct_image.py                  # uses generated test pattern
  python reconstruct_image.py myimage.png      # uses your own grayscale image
"""

import numpy as np
import fastdct8
from PIL import Image
import matplotlib.pyplot as plt

# ── Settings ────────────────────────────────────────────────────────────────
INPUT_FILE  = "quantized_output.txt"
OUTPUT_FILE = "reconstructed_from_quantized.png"
BITS        = 12          # word width in the txt file
N_BLOCKS    = 1024        # 32×32 blocks for a 256×256 image

# ── JPEG standard luminance quantization table (quality 50) ─────────────────
Q = np.array([
    [16, 11, 10, 16, 24, 40, 51, 61],
    [12, 12, 14, 19, 26, 58, 60, 55],
    [14, 13, 16, 24, 40, 57, 69, 56],
    [14, 17, 22, 29, 51, 87, 80, 62],
    [18, 22, 37, 56, 68,109,103, 77],
    [24, 35, 55, 64, 81,104,113, 92],
    [49, 64, 78, 87,103,121,120,101],
    [72, 92, 95, 98,112,100,103, 99],
], dtype=np.float64)

# ── Helper: parse 12-bit two's-complement binary string to signed int ────────
def twos_comp(val_str, bits):
    val = int(val_str, 2)
    if val >= (1 << (bits - 1)):
        val -= (1 << bits)
    return val

# ── Read quantized output ────────────────────────────────────────────────────
print(f"Reading quantized output from '{INPUT_FILE}' ...")
with open(INPUT_FILE, "r") as f:
    lines = [l.strip() for l in f if l.strip()]

assert len(lines) == N_BLOCKS * 64, \
    f"Expected {N_BLOCKS*64} lines, got {len(lines)}"

raw = np.array([twos_comp(l, BITS) for l in lines], dtype=np.float64)

# Reshape to (8, 8, 1024) matching original binary_read convention:
# original script uses read_txt_binary(file, 12, 1) → shape (8,8,1024)
# Values arrive row-by-row per block: block0[row0,col0..7], block0[row1,col0..7] ...
# Reshape: (1024 blocks × 64 values) → (1024, 8, 8) → transpose → (8, 8, 1024)
q_blocks = raw.reshape(N_BLOCKS, 8, 8).transpose(1, 2, 0)  # (8, 8, 1024)

# ── Dequantization ───────────────────────────────────────────────────────────
print("Dequantizing ...")
dq_blocks = np.zeros_like(q_blocks)
for i in range(N_BLOCKS):
    dq_blocks[:, :, i] = q_blocks[:, :, i] * Q

# ── IDCT (same two-pass approach as original script) ────────────────────────
def idct_pass(b):
    """Apply 1-D IDCT along axis=1 for every (row, block), then transpose axes 0↔1."""
    out = np.zeros_like(b)
    for m in range(N_BLOCKS):
        for r in range(8):
            out[r, :, m] = fastdct8.inverse_transform(b[r, :, m])
    return np.transpose(out, (1, 0, 2))   # swap row/col axes

print("Applying IDCT (pass 1 – columns) ...")
tmp = idct_pass(dq_blocks)
print("Applying IDCT (pass 2 – rows) ...")
spatial = idct_pass(tmp)   # final shape: (8, 8, 1024)

# ── Reconstruct 256×256 image ────────────────────────────────────────────────
print("Reconstructing image ...")
img = np.zeros((256, 256), dtype=np.float64)

for u in range(8):
    for v in range(32):
        for w in range(32):
            row = u + v * 8
            col = w * 8
            img[row, col:col+8] = spatial[u, :, w * 32 + v]

# Undo level shift (+128) that was applied before DCT
img += 128
img = np.clip(np.round(img), 0, 255).astype(np.uint8)

Image.fromarray(img).save(OUTPUT_FILE)
print(f"Saved reconstructed image → '{OUTPUT_FILE}'")

plt.imshow(img, cmap='gray')
plt.axis('off')
plt.title('Reconstructed from HW Quantized Output')
plt.tight_layout()
plt.show()
