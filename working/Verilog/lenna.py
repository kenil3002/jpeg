import numpy as np
import matplotlib.pyplot as plt

file_path = "data1.txt"

IMG = 256
B = 8
BLOCKS = IMG // B

def bin_to_signed(b):
    v = int(b, 2)
    if v >= 128:   # convert from 2's complement
        v -= 256
    return v

# Read signed values correctly
with open(file_path, "r") as f:
    data = np.array([bin_to_signed(x) for x in f.read().split()], dtype=np.int16)

# Level shift back to pixel range
data = data + 128
data = np.clip(data, 0, 255).astype(np.uint8)

image = np.zeros((IMG, IMG), dtype=np.uint8)

idx = 0
for br in range(BLOCKS):
    for bc in range(BLOCKS):
        for col in range(B):
            for row in range(B):
                r = br * B + row
                c = bc * B + col
                image[r, c] = data[idx]
                idx += 1
image = np.rot90(image, k=-1)
image = np.fliplr(image)   # flip left ↔ right


plt.imshow(image, cmap='gray')
plt.axis('off')
plt.title("Reconstructed Lenna Image (Final)")
plt.show()

plt.imsave("lenna_reconstructed.png", image, cmap='gray')
print("✅ DONE — this should match original")
