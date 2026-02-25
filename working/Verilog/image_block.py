# import numpy as np
# from PIL import Image

# # ===== SETTINGS =====
# INPUT_IMAGE = "input.png"
# OUTPUT_FILE = "image_blocks.txt"
# BLOCK_SIZE = 8
# BITS = 8   # 8-bit signed

# # ===== HELPER =====
# def to_twos_complement(val, bits):
#     if val < 0:
#         val = (1 << bits) + val
#     return format(val, f"0{bits}b")

# # ===== LOAD IMAGE =====
# img = Image.open(INPUT_IMAGE).convert("L")
# img_np = np.array(img, dtype=np.int16)

# h, w = img_np.shape

# if h % BLOCK_SIZE != 0 or w % BLOCK_SIZE != 0:
#     raise ValueError("Image size must be divisible by 8")

# # ===== WRITE BLOCKS =====
# with open(OUTPUT_FILE, "w") as f:
#     for by in range(0, h, BLOCK_SIZE):
#         for bx in range(0, w, BLOCK_SIZE):
#             block = img_np[by:by+BLOCK_SIZE, bx:bx+BLOCK_SIZE]

#             for r in range(BLOCK_SIZE):
#                 for c in range(BLOCK_SIZE):
#                     val = int(block[r, c]) - 128   # range [-128,127]
#                     bin_val = to_twos_complement(val, BITS)
#                     f.write(bin_val + "\n")

# print("8-bit binary block file created →", OUTPUT_FILE)


import numpy as np
import matplotlib.pyplot as plt
from PIL import Image

IMG = 256
B = 8
BLOCKS = IMG // B

# ---------- LOAD IMAGE ----------
img = Image.open("input.png").convert("L")
img = img.resize((IMG, IMG))
image = np.array(img, dtype=np.uint8)

# ---------- UNDO FINAL DISPLAY OPERATIONS ----------
# Your reconstruction did:
# image = np.rot90(image, k=-1)
# image = np.fliplr(image)
# So reverse it:
image = np.fliplr(image)
image = np.rot90(image, k=1)

# ---------- LEVEL SHIFT ----------
data = image.astype(np.int16) - 128

# ---------- SIGNED → 8-bit TWO'S COMPLEMENT ----------
def to_twos_complement(val):
    if val < 0:
        val = 256 + val
    return format(val & 0xFF, '08b')

# ---------- BLOCK SCAN ----------
out = []

for br in range(BLOCKS):
    for bc in range(BLOCKS):
        for col in range(B):
            for row in range(B):
                r = br * B + row
                c = bc * B + col
                out.append(to_twos_complement(int(data[r, c])))

# ---------- WRITE FILE ----------
with open("image_blocks.txt", "w") as f:
    f.write("\n".join(out))

print("✅ image_blocks.txt generated — ready for Verilog TB")