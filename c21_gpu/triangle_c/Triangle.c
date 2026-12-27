// A panel that draws with the GPU through the core's own functions, whose names start with ECSGpu_ (OpenECS DESIGN 5.5): a triangle whose colours blend
// between its corners, and a small picture beside it. They are few and low, for a plugin that draws in a way of its own; most plugins draw shapes, texts
// and pictures with the gpu standard plugin instead, as s8_gpu does, which stands on the same functions.

#include "OpenECS.h"

#include "Shaders.h"

/// @brief A corner of a triangle, as TRIANGLE_ATTRIBUTES tells the GPU: its values follow one another without gaps.
typedef struct Corner
{
    f32 x; // in the surface's pixels
    f32 y;
    f32 u; // where it reads the texture, from 0 to 1
    f32 v;
    u8 color[4]; // red, green, blue and alpha
} Corner;

static const ECSGpuAttribute TRIANGLE_ATTRIBUTES[] = {ECSGpuAttribute_Float2, ECSGpuAttribute_Float2, ECSGpuAttribute_Color};

/// @brief An array's bytes, as the GPU's functions take them.
#define BYTES(array) ((SHUSliceView){(array), sizeof(array)})

#define TRIANGLE_BACKGROUND 0xFF1B2A4A
#define TRIANGLE_LEFT 20.0f // where the triangle starts, in pixels, and its side
#define TRIANGLE_SIDE 160.0f
#define PICTURE_LEFT 220.0f // where the picture starts, and its side
#define PICTURE_SIDE 80.0f

static struct
{
    ECSPlugin plugin;
    bool started; // what the panels draw with was asked for
    bool forgets; // the next draw forgets its vertices
    ECSGpuPipeline pipeline;
    ECSGpuBuffer triangle;
    ECSGpuTexture white;   // one white pixel, for what has no picture
    ECSGpuTexture picture; // four pixels
} TRIANGLE = {0};

/// @brief Makes a shader from the code that the GPU's driver takes: SPIR-V for Vulkan, DXBC for Direct3D 12.
static SHUResult TriangleMakeShader(ECSGpuShader *retShader, ECSGpuStage stage)
{
    bool vertex = stage == ECSGpuStage_Vertex;
    const ECSGpuShaderDesc spirv = {
        .stage = stage,
        .code = ECSGpuShaderCode_Spirv,
        .bytes = vertex ? BYTES(PICTURE_VERTEX_SPIRV) : BYTES(PICTURE_FRAGMENT_SPIRV),
        .uniformCount = vertex ? 1 : 0,
        .samplerCount = vertex ? 0 : 1,
    };
    const ECSGpuShaderDesc dxbc = {
        .stage = stage,
        .code = ECSGpuShaderCode_Dxbc,
        .bytes = vertex ? BYTES(PICTURE_VERTEX_DXBC) : BYTES(PICTURE_FRAGMENT_DXBC),
        .entry = vertex ? "vertexMain" : "fragmentMain",
        .uniformCount = spirv.uniformCount,
        .samplerCount = spirv.samplerCount,
    };
    const ECSGpuShaderDesc *desc = (ECSGpu_GetShaderCodes() & (u32)ECSGpuShaderCode_Spirv) != 0 ? &spirv : &dxbc;

    // with nullptr for the reason, the core logs it
    return ECSGpu_CreateShader(TRIANGLE.plugin, retShader, desc, nullptr);
}

static SHUResult TriangleMakePipeline(void)
{
    ECSGpuShader vertex = nullptr;
    ECSGpuShader fragment = nullptr;
    SHU_ReturnResult(TriangleMakeShader(&vertex, ECSGpuStage_Vertex));
    SHU_ReturnResult(TriangleMakeShader(&fragment, ECSGpuStage_Fragment), ECSGpu_DestroyShader(&vertex););

    const ECSGpuPipelineDesc desc = {
        .vertex = vertex,
        .fragment = fragment,
        .attributes = TRIANGLE_ATTRIBUTES,
        .attributeCount = sizeof(TRIANGLE_ATTRIBUTES) / sizeof(TRIANGLE_ATTRIBUTES[0]),
        .primitive = ECSGpuPrimitive_Triangles,
        .blend = ECSGpuBlend_Alpha,
    };
    SHUResult result = ECSGpu_CreatePipeline(TRIANGLE.plugin, &TRIANGLE.pipeline, &desc, nullptr);

    // a pipeline keeps what it needs of its shaders
    ECSGpu_DestroyShader(&vertex);
    ECSGpu_DestroyShader(&fragment);
    return result;
}

/// @brief Makes what the panels draw with, once.
static SHUResult TriangleMake(void)
{
    // the vertices that stay are in a buffer, copied to the GPU once
    const f32 right = TRIANGLE_LEFT + TRIANGLE_SIDE;
    const Corner corners[] = {
        {TRIANGLE_LEFT, right, 0.0f, 0.0f, {0xBF, 0x61, 0x6A, 0xFF}},
        {right, right, 0.0f, 0.0f, {0xA3, 0xBE, 0x8C, 0xFF}},
        {(TRIANGLE_LEFT + right) / 2.0f, TRIANGLE_LEFT, 0.0f, 0.0f, {0x5E, 0x81, 0xAC, 0xFF}},
    };

    // ARGB, as a surface's pixels
    const u32 white[] = {0xFFFFFFFF};
    const u32 picture[4] = {0xFFBF616A, 0xFFA3BE8C, 0xFFEBCB8B, 0xFF5E81AC};

    SHU_ReturnResult(TriangleMakePipeline());
    SHU_ReturnResult(ECSGpu_CreateBuffer(TRIANGLE.plugin, &TRIANGLE.triangle, ECSGpuBufferUsage_Vertices, BYTES(corners), nullptr));
    SHU_ReturnResult(ECSGpu_CreateTexture(TRIANGLE.plugin, &TRIANGLE.white, 1, 1, BYTES(white), nullptr));
    return ECSGpu_CreateTexture(TRIANGLE.plugin, &TRIANGLE.picture, 2, 2, BYTES(picture), nullptr);
}

static SHUResult TriangleCreate(ECSPanel panel, const ECSValue *savedState, u32 version, void **retState)
{
    (void)panel;
    (void)savedState;
    (void)version;
    *retState = nullptr;
    return SHUResult_Ok;
}

static void TriangleDestroy(void *state)
{
    (void)state;
}

// a GPU surface starts empty at each Draw, which draws all of its picture; the core sends the draws to the GPU together once the Draw returns
static void TriangleDraw(void *state, ECSSurface *surface, f64 seconds)
{
    (void)state;
    (void)seconds;

    // the GPU's device is made when something first needs it, so the plugin asks for its things here and not in ECSPlugin_Init
    if (!TRIANGLE.started)
    {
        TRIANGLE.started = true;

        if (ECSGpu_IsAvailable() && TriangleMake())
        {
            ECS_LogWarn(TRIANGLE.plugin, "The panel draws nothing, as the GPU does not make what it draws with.");
        }
    }

    ECSGpu_Clear(surface, TRIANGLE_BACKGROUND);

    if (TRIANGLE.picture == nullptr)
    {
        return;
    }

    // the shader's uniform block, as std140 lays it out: the surface's size, which turns pixels into the GPU's units
    const f32 size[4] = {(f32)surface->width, (f32)surface->height};
    const ECSGpuDraw triangle = {
        .pipeline = TRIANGLE.pipeline,
        .vertices = TRIANGLE.forgets ? nullptr : TRIANGLE.triangle,
        .vertexUniforms = BYTES(size),
        .texture = TRIANGLE.white,
    };

    // vertices that change at each draw are given as bytes, for this draw alone; indices let two triangles share their corners
    const f32 right = PICTURE_LEFT + PICTURE_SIDE;
    const f32 bottom = TRIANGLE_LEFT + PICTURE_SIDE;
    const Corner corners[] = {
        {PICTURE_LEFT, TRIANGLE_LEFT, 0.0f, 0.0f, {0xFF, 0xFF, 0xFF, 0xFF}},
        {right, TRIANGLE_LEFT, 1.0f, 0.0f, {0xFF, 0xFF, 0xFF, 0xFF}},
        {right, bottom, 1.0f, 1.0f, {0xFF, 0xFF, 0xFF, 0xFF}},
        {PICTURE_LEFT, bottom, 0.0f, 1.0f, {0xFF, 0xFF, 0xFF, 0xFF}},
    };
    const u32 indices[] = {0, 1, 2, 0, 2, 3};
    const ECSGpuDraw picture = {
        .pipeline = TRIANGLE.pipeline,
        .vertexBytes = BYTES(corners),
        .indexBytes = BYTES(indices),
        .vertexUniforms = BYTES(size),
        .texture = TRIANGLE.picture,
        .nearest = true, // its four pixels stay sharp
    };

    if (ECSGpu_Draw(surface, &triangle) || ECSGpu_Draw(surface, &picture))
    {
        ECS_LogWarn(TRIANGLE.plugin, "The panel is not drawn whole.");
    }
}

// turns the picture's first pixel white, as a texture that changes; what is drawn after it shows it
static bool TrianglePaint(void)
{
    const u32 white[] = {0xFFFFFFFF};
    bool painted = TRIANGLE.picture != nullptr && !ECSGpu_UpdateTexture(TRIANGLE.picture, 0, 0, 1, 1, BYTES(white), nullptr);
    ECSPanel panel = ECSLayout_GetFocus();

    if (painted && panel != nullptr)
    {
        ECSPanel_Redraw(panel);
    }

    return painted;
}

// makes the mistake of a draw without vertices, which the core reports, and shows on the panel
static void TriangleForget(void)
{
    TRIANGLE.forgets = true;
    ECSPanel panel = ECSLayout_GetFocus();

    if (panel != nullptr)
    {
        ECSPanel_Redraw(panel);
    }
}

// what the plugin made on the GPU belongs to it, and the core frees what is left once the plugin stops, so it has no Destroy
SHUResult ECSPlugin_Init(ECSPlugin plugin)
{
    TRIANGLE.plugin = plugin;

    const ECSPanelTypeDesc panel = {
        .name = "panel",
        .title = "Triangle in C",
        .surface = ECSSurfaceType_Gpu,
        .Create = TriangleCreate,
        .Destroy = TriangleDestroy,
        .Draw = TriangleDraw,
    };

    SHU_ReturnResult(ECSPanelType_Register(plugin, &panel));
    SHU_ReturnResult(ECSService_RegisterFunction(plugin, "paint", (ECSFunction)TrianglePaint, "bool()", "Turn the picture's first pixel white\n@return Whether the texture changed"));
    return ECSService_RegisterFunction(plugin, "forget", (ECSFunction)TriangleForget, "void()", "Draw a triangle without its vertices, a mistake that shows on the panel");
}
