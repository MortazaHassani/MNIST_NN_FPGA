import sys

grid = [[0]*28 for _ in range(28)]

# Draw a classic MNIST-style '4'
# Left slant
for i in range(4, 16):
    col = 14 - (i-4)//2
    grid[i][col] = 1
    grid[i][col+1] = 1
    grid[i][col+2] = 1

# Horizontal line
for j in range(8, 22):
    grid[15][j] = 1
    grid[16][j] = 1

# Right vertical line
for i in range(6, 24):
    grid[i][18] = 1
    grid[i][19] = 1
    grid[i][20] = 1

# Write to MIF
with open('/home/m/projects/Andrew/veri-nn/fpga_demo/mem/image.mif', 'w') as f:
    for i in range(28):
        for j in range(28):
            f.write(f"{grid[i][j]:08X}\n")

print("Created image.mif with a digit '4'.")
