import numpy as np
from PIL import Image
import matplotlib.pyplot as plt
import fastdct8
import binary_read
import math

# ---------- helper ----------
def to_uint8_image(arr):
    arr = np.round(arr)
    arr = np.clip(arr, 0, 255)
    return arr.astype(np.uint8)

def MSE_PSNR(ref, img):
    diff = ref.astype(np.float64) - img.astype(np.float64)
    MSE = np.mean(diff ** 2)
    if MSE == 0:
        return float("inf")
    PSNR = 10 * math.log10((255 * 255) / MSE)
    return PSNR

# ---------- load image ----------
image = Image.open("Lenna.png").resize((256,256))
imgData = np.asarray(image)

# RGB → grayscale
newImageArray = np.round(np.dot(imgData[:,:,:3], [0.2126, 0.7152, 0.0722]))
newImageArray -= 128

# ---------- split into 8x8 blocks ----------
newImageArray_8x8 = np.zeros((8, 8, 1024))
for i in range(32):
    for j in range(32):
        for k in range(8):
            idx_row = j*8 + k
            idx_col = i*8
            newImageArray_8x8[k, :, i*32 + j] = newImageArray[idx_row, idx_col:idx_col+8]

# ---------- DCT ----------
def dct_1d_python(blocks):
    out = np.zeros((8, 8, 1024))
    for m in range(1024):
        for l in range(8):
            out[l, :, m] = fastdct8.transform(blocks[l, :, m])
    return np.transpose(out, (1, 0, 2))

def dct_1d_verilog_model(blocks, sigbits):
    out = np.zeros((8, 8, 1024))
    for m in range(1024):
        for l in range(8):
            out[l, :, m] = fastdct8.transform_As_Verilog(blocks[l, :, m], sigbits)
    return np.transpose(out, (1, 0, 2))

newImg_dct3_1d = binary_read.read_txt_binary("data_1d_out.txt", 10, 0)
newImg_dct1_1d_trans = dct_1d_python(newImageArray_8x8)
newImg_dct2_1d_trans = dct_1d_verilog_model(newImageArray_8x8, 3)
newImg_dct3_1d_trans = np.transpose(newImg_dct3_1d, (1, 0, 2))

newImg_dct1_2d_trans = dct_1d_python(newImg_dct1_1d_trans)
newImg_dct2_2d_trans = dct_1d_verilog_model(newImg_dct2_1d_trans, 3)
newImg_dct3_2d_trans = dct_1d_verilog_model(newImg_dct3_1d_trans, 3)
newImg_dct4_2d_trans = binary_read.read_txt_binary("data_2d_out.txt", 12, 1)

# ---------- quantization ----------
quant_matrix = np.array([
[16,11,10,16,24,40,51,61],
[12,12,14,19,26,58,60,55],
[14,13,16,24,40,57,69,56],
[14,17,22,29,51,87,80,62],
[18,22,37,56,68,109,103,77],
[24,35,55,64,81,104,113,92],
[49,64,78,87,103,121,120,101],
[72,92,95,98,112,100,103,99]
])

def quantize(blocks):
    out = np.zeros((8, 8, 1024))
    for i in range(1024):
        out[:,:,i] = np.round(blocks[:,:,i] / quant_matrix)
    return out

def dequantize(blocks):
    out = np.zeros((8, 8, 1024))
    for i in range(1024):
        out[:,:,i] = blocks[:,:,i] * quant_matrix
    return out

newImg_dequant1 = dequantize(quantize(newImg_dct1_2d_trans))
newImg_dequant2 = dequantize(quantize(newImg_dct2_2d_trans))
newImg_dequant3 = dequantize(quantize(newImg_dct3_2d_trans))
newImg_dequant4 = dequantize(quantize(newImg_dct4_2d_trans))

# ---------- IDCT ----------
def idct_1d(blocks):
    out = np.zeros((8, 8, 1024))
    for m in range(1024):
        for l in range(8):
            out[l, :, m] = fastdct8.inverse_transform(blocks[l, :, m])
    return np.transpose(out, (1, 0, 2))

newImg_Idct1_2d_trans = idct_1d(idct_1d(newImg_dequant1))
newImg_Idct2_2d_trans = idct_1d(idct_1d(newImg_dequant2))
newImg_Idct3_2d_trans = idct_1d(idct_1d(newImg_dequant3))
newImg_Idct4_2d_trans = idct_1d(idct_1d(newImg_dequant4))

# ---------- reconstruct image ----------
def reconstruct(blocks):
    img = np.zeros((256, 256))
    for u in range(8):
        for v in range(32):
            for w in range(32):
                row = u + v*8
                col = w*8
                img[row, col:col+8] = blocks[u, :, w*32 + v]
    return img

newImg_restore1 = reconstruct(newImg_Idct1_2d_trans)
newImg_restore2 = reconstruct(newImg_Idct2_2d_trans)
newImg_restore3 = reconstruct(newImg_Idct3_2d_trans)
newImg_restore4 = reconstruct(newImg_Idct4_2d_trans)

# undo level shift
newImg_restore1 += 128
newImg_restore2 += 128
newImg_restore3 += 128
newImg_restore4 += 128
newImageArray += 128

# convert to image format
img1_uint8 = to_uint8_image(newImg_restore1)
img2_uint8 = to_uint8_image(newImg_restore2)
img3_uint8 = to_uint8_image(newImg_restore3)
img4_uint8 = to_uint8_image(newImg_restore4)
ref_uint8 = to_uint8_image(newImageArray)

# ---------- PSNR ----------
print("PSNR reference:", MSE_PSNR(ref_uint8, img1_uint8))
print("PSNR python model:", MSE_PSNR(ref_uint8, img2_uint8))
print("PSNR verilog 1D:", MSE_PSNR(ref_uint8, img3_uint8))
print("PSNR verilog 2D:", MSE_PSNR(ref_uint8, img4_uint8))

# ---------- show images ----------
plt.subplot(1,4,1); plt.imshow(img1_uint8, cmap='gray'); plt.title("ref"); plt.axis('off')
plt.subplot(1,4,2); plt.imshow(img2_uint8, cmap='gray'); plt.title("mine"); plt.axis('off')
plt.subplot(1,4,3); plt.imshow(img3_uint8, cmap='gray'); plt.title("verilog"); plt.axis('off')
plt.subplot(1,4,4); plt.imshow(img4_uint8, cmap='gray'); plt.title("verilog-final"); plt.axis('off')
plt.show()
