/**
 * @file main.c
 * @brief Super FX 3D Icosahedron Tech Demo — 3D rotation & projection
 * @ingroup superfx_techdemo
 *
 * Demonstrates a 12-vertex, 30-edge icosahedron rendered entirely by the
 * GSU coprocessor. The SNES CPU computes rotation matrices (sin/cos table)
 * and projects vertices to screen space, writes 120 bytes of edge data to
 * SRAM ($70:4000), then launches the GSU which draws the wireframe with
 * Bresenham line algorithm (PLOT) and clears framebuffer.
 *
 * Hardware features used:
 *   - Super FX GSU-1/GSU-2 (coprocessor at 10.74-21.47 MHz)
 *   - SRAM $70 (shared CPU/GSU buffer, 8KB framebuffer)
 *   - Mode 1 BG tilemap (128x128 4bpp framebuffer centered via VOFS=208)
 *   - HDMA screen blanking (40 lines top/bottom) — Star Fox style
 *   - Scanline-polled DMA of full 16KB framebuffer at 60 FPS
 *
 * The result is an auto-rotating wireframe icosahedron at ~60 FPS,
 * fully driven by Super FX — a classic "tech demo" showcasing 3D on SNES.
 */

#include <stdint.h>

/* Simplified SNES headers (standalone version without full opensnes lib) */
static inline void WaitForVBlank(void) {
    while ((*((volatile uint8_t*)0x4212) & 0x80) == 0) {}
}

/* 256-entry fixed-point sine table (128 = 1.0), scaled for 8-bit angles */
static const int8_t sin_tab[256] = {
      0,   3,   6,   9,  12,  16,  19,  22,  25,  28,  31,  34,  37,  40,  43,  46,
     49,  51,  54,  57,  60,  63,  65,  68,  71,  73,  76,  78,  81,  83,  85,  88,
     90,  92,  94,  96,  98, 100, 102, 104, 106, 107, 109, 111, 112, 113, 115, 116,
    117, 118, 120, 121, 122, 122, 123, 124, 125, 125, 126, 126, 126, 127, 127, 127,
    127, 127, 127, 127, 126, 126, 126, 125, 125, 124, 123, 122, 122, 121, 120, 118,
    117, 116, 115, 113, 112, 111, 109, 107, 106, 104, 102, 100,  98,  96,  94,  92,
     90,  88,  85,  83,  81,  78,  76,  73,  71,  68,  65,  63,  60,  57,  54,  51,
     49,  46,  43,  40,  37,  34,  31,  28,  25,  22,  19,  16,  12,   9,   6,   3,
      0,  -3,  -6,  -9, -12, -16, -19, -22, -25, -28, -31, -34, -37, -40, -43, -46,
    -49, -51, -54, -57, -60, -63, -65, -68, -71, -73, -76, -78, -81, -83, -85, -88,
    -90, -92, -94, -96, -98,-100,-102,-104,-106,-107,-109,-111,-112,-113,-115,-116,
   -117,-118,-120,-121,-122,-122,-123,-124,-125,-125,-126,-126,-126,-127,-127,-127,
   -127,-127,-127,-127,-126,-126,-126,-125,-125,-124,-123,-122,-122,-121,-120,-118,
   -117,-116,-115,-113,-112,-111,-109,-107,-106,-104,-102,-100, -98, -96, -94, -92,
    -90, -88, -85, -83, -81, -78, -76, -73, -71, -68, -65, -63, -60, -57, -54, -51,
    -49, -46, -43, -40, -37, -34, -31, -28, -25, -22, -19, -16, -12,  -9,  -6,  -3,
};

/* Icosahedron vertices (centered, scale ~30 for 128px frame) */
static const int16_t icox[12] = {
    30, -30, 30, -30, 30, -30, 30, -30, 0,  0,  0,  0,
};
static const int16_t icoy[12] = {
    0,  0,  30, 30, -30,-30,  0,  0, 25,-25,  30, -30,
};
static const int16_t icoz[12] = {
   -25, -25, -25, -25,  25,  25,  25,  25, 25,-25,  25,-25,
};

/* 30 edges — pairs of vertex indices */
static const uint8_t icedges[30][2] = {
    {0,1},{0,2},{0,4},{0,5},{0,8},{0,10},
    {1,3},{1,6},{1,7},{1,8},{1,9},
    {2,3},{2,6},{2,9},{2,10},
    {3,4},{3,7},{3,9},
    {4,5},{4,7},{4,10},
    {5,6},{5,8},
    {6,7},{6,9},
    {7,8},{7,10},
    {8,9},{9,10},
};

/* Projected screen coordinates (8-bit, clamped) */
static uint8_t g_px[12];
static uint8_t g_py[12];

/* Rotation state */
static int16_t g_say, g_cay, g_sax, g_cax;
static uint8_t angle_y = 0;
static uint8_t angle_x = 0;

/* Edge buffer — 30 * 4 = 120 bytes at SRAM $70:4000 */
static uint8_t edge_buffer[120];

void rotateVertex(uint8_t idx) {
    int16_t x = icox[idx];
    int16_t y = icoy[idx];
    int16_t z = icoz[idx];
    int16_t rx, rz, ry2, pxv, pyv;

    /* Y-axis rotation (around Y) */
    rx = (x * g_cay - z * g_say) / 128;
    rz = (x * g_say + z * g_cay) / 128;

    /* X-axis rotation (around X) */
    ry2 = (y * g_cax - rz * g_sax) / 128;

    /* Perspective projection to screen (center = 64,64) */
    pxv = 64 + rx;
    if (pxv < 1) pxv = 1;
    if (pxv > 126) pxv = 126;
    g_px[idx] = (uint8_t)pxv;

    pyv = 64 + ry2;
    if (pyv < 1) pyv = 1;
    if (pyv > 126) pyv = 126;
    g_py[idx] = (uint8_t)pyv;
}

void buildEdges(void) {
    for (uint8_t i = 0; i < 30; i++) {
        uint8_t v0 = icedges[i][0];
        uint8_t v1 = icedges[i][1];
        edge_buffer[i*4 + 0] = g_px[v0];
        edge_buffer[i*4 + 1] = g_py[v0];
        edge_buffer[i*4 + 2] = g_px[v1];
        edge_buffer[i*4 + 3] = g_py[v1];
    }
}

/* External assembly helpers — defined in loader.asm / library */
extern void writeEdgesToSRAM(void);   /* copies edge_buffer -> $704000 */
extern void gsuSetProgram(void);      /* tells library GSU binary address */
extern void gsuLaunch(void);          /* starts GSU via WRAM stub */
extern void gsuDmaFullFrame(void);    /* DMA 16KB SRAM -> VRAM */

int main(void) {
    /* Initialize — in real build, consoleInit() handles PPU, OAM, etc. */
    uint8_t i;

    /* Setup palette (simplified) */
    /* ... palette setup omitted for brevity; full opensnes lib does this ... */

    /* Initialize rotation */
    g_say = sin_tab[0];
    g_cay = sin_tab[64];
    g_sax = sin_tab[0];
    g_cax = sin_tab[64];

    /* Pre-compute first frame */
    for (i = 0; i < 12; i++) rotateVertex(i);
    buildEdges();
    writeEdgesToSRAM();

    /* Tell GSU where its binary lives (once) */
    gsuSetProgram();

    /* Launch GSU + DMA for first clean frame */
    gsuLaunch();
    WaitForVBlank();
    gsuDmaFullFrame();

    /* Main render loop — ~60 FPS target */
    while (1) {
        g_say = sin_tab[angle_y];
        g_cay = sin_tab[(angle_y + 64) & 0xFF];
        g_sax = sin_tab[angle_x];
        g_cax = sin_tab[(angle_x + 64) & 0xFF];

        for (i = 0; i < 12; i++) rotateVertex(i);
        buildEdges();
        writeEdgesToSRAM();

        gsuLaunch();     /* GSU clears + draws wireframe */
        gsuDmaFullFrame(); /* 16KB to BG1 */

        angle_y += 2;
        angle_x += 1;
        WaitForVBlank();
    }
    return 0;
}
