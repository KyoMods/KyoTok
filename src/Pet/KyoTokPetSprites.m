#import "KyoTokPetSprites.h"
#import "KyoTokSettings.h"
#import <math.h>

typedef struct {
    uint8_t r;
    uint8_t g;
    uint8_t b;
    uint8_t a;
} KyoTokRGBA;

typedef struct {
    KyoTokRGBA outline;
    KyoTokRGBA primary;
    KyoTokRGBA shade;
    KyoTokRGBA belly;
    KyoTokRGBA eye;
    KyoTokRGBA highlight;
    KyoTokRGBA pink;
    KyoTokRGBA nose;
    KyoTokRGBA foot;
} KyoTokPetPalette;

static inline KyoTokRGBA KyoTokRGB(uint8_t r, uint8_t g, uint8_t b) {
    KyoTokRGBA c = { r, g, b, 255 };
    return c;
}

static KyoTokRGBA KyoTokAccentRGBA(void) {
    KyoTokAccentOption *opt = [KyoTokSettings activeAccentOption];
    uint8_t r = (uint8_t)lrint(fmin(fmax(opt.red, 0.0), 1.0) * 255.0);
    uint8_t g = (uint8_t)lrint(fmin(fmax(opt.green, 0.0), 1.0) * 255.0);
    uint8_t b = (uint8_t)lrint(fmin(fmax(opt.blue, 0.0), 1.0) * 255.0);
    return KyoTokRGB(r, g, b);
}

static KyoTokPetPalette KyoTokPaletteForPet(NSString *petID) {
    KyoTokPetPalette pal;
    pal.outline = KyoTokRGB(34, 27, 36);
    pal.eye = KyoTokRGB(24, 20, 28);
    pal.highlight = KyoTokRGB(255, 255, 255);
    pal.pink = KyoTokRGB(246, 152, 166);
    pal.nose = KyoTokRGB(54, 40, 48);
    pal.foot = KyoTokRGB(224, 152, 86);

    if ([petID isEqualToString:@"fox"]) {
        pal.primary = KyoTokRGB(236, 118, 52);
        pal.shade = KyoTokRGB(186, 78, 32);
        pal.belly = KyoTokRGB(252, 240, 224);
        pal.pink = KyoTokRGB(238, 158, 146);
        pal.nose = KyoTokRGB(38, 28, 34);
        pal.foot = KyoTokRGB(66, 48, 48);
    } else if ([petID isEqualToString:@"penguin"]) {
        pal.primary = KyoTokRGB(54, 68, 96);
        pal.shade = KyoTokRGB(36, 46, 68);
        pal.belly = KyoTokRGB(244, 247, 252);
        pal.pink = KyoTokRGB(248, 168, 178);
        pal.nose = KyoTokRGB(246, 178, 56);
        pal.foot = KyoTokRGB(238, 146, 48);
    } else if ([petID isEqualToString:@"boykisser"]) {
        pal.outline = KyoTokRGB(34, 28, 40);
        pal.primary = KyoTokRGB(253, 253, 255);
        pal.shade = KyoTokRGB(184, 190, 206);
        pal.belly = KyoTokRGB(236, 240, 248);
        pal.eye = KyoTokRGB(20, 16, 26);
        pal.highlight = KyoTokRGB(255, 255, 255);
        pal.pink = KyoTokRGB(248, 138, 164);
        pal.nose = KyoTokRGB(36, 28, 40);
        pal.foot = KyoTokRGB(216, 222, 236);
    } else if ([petID isEqualToString:@"shiba"]) {
        pal.primary = KyoTokRGB(228, 164, 82);
        pal.shade = KyoTokRGB(188, 122, 52);
        pal.belly = KyoTokRGB(252, 242, 220);
        pal.pink = KyoTokRGB(244, 138, 148);
        pal.nose = KyoTokRGB(40, 30, 32);
        pal.foot = KyoTokRGB(244, 228, 200);
    } else {
        // Ginger tabby cat (default)
        pal.primary = KyoTokRGB(242, 168, 96);
        pal.shade = KyoTokRGB(204, 118, 54);
        pal.belly = KyoTokRGB(254, 244, 226);
        pal.pink = KyoTokRGB(246, 154, 168);
        pal.nose = KyoTokRGB(232, 122, 136);
        pal.foot = KyoTokRGB(252, 240, 222);
    }
    return pal;
}

static KyoTokRGBA KyoTokColorForGlyph(char ch, const KyoTokPetPalette *pal, KyoTokRGBA accent) {
    switch (ch) {
        case 'o': return pal->outline;
        case 'p': return pal->primary;
        case 's': return pal->shade;
        case 'b': return pal->belly;
        case 'e': return pal->eye;
        case 'h': return pal->highlight;
        case 'k': return pal->pink;
        case 'n': return pal->nose;
        case 'a': return accent;
        case 'f': return pal->foot;
        default: {
            KyoTokRGBA clear = { 0, 0, 0, 0 };
            return clear;
        }
    }
}

static UIImage *KyoTokRenderPixelGrid(const char *const *rows,
                                      int width,
                                      int height,
                                      const KyoTokPetPalette *pal,
                                      KyoTokRGBA accent) {
    size_t byteCount = (size_t)width * (size_t)height * 4;
    uint8_t *pixels = (uint8_t *)calloc(byteCount, 1);
    if (!pixels) return nil;

    for (int y = 0; y < height; y++) {
        const char *row = rows[y];
        if (!row) continue;
        for (int x = 0; x < width && row[x] != '\0'; x++) {
            KyoTokRGBA c = KyoTokColorForGlyph(row[x], pal, accent);
            size_t idx = ((size_t)y * (size_t)width + (size_t)x) * 4;
            pixels[idx + 0] = c.r;
            pixels[idx + 1] = c.g;
            pixels[idx + 2] = c.b;
            pixels[idx + 3] = c.a;
        }
    }

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels,
                                             (size_t)width,
                                             (size_t)height,
                                             8,
                                             (size_t)width * 4,
                                             cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGImageRef cgImg = ctx ? CGBitmapContextCreateImage(ctx) : NULL;
    UIImage *image = cgImg ? [UIImage imageWithCGImage:cgImg scale:1.0 orientation:UIImageOrientationUp] : nil;
    if (cgImg) CGImageRelease(cgImg);
    if (ctx) CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    free(pixels);
    return image;
}

static UIImage *KyoTokRenderRawGlyph(const char *const *rows, int width, int height, KyoTokRGBA fg, KyoTokRGBA hi) {
    size_t byteCount = (size_t)width * (size_t)height * 4;
    uint8_t *pixels = (uint8_t *)calloc(byteCount, 1);
    if (!pixels) return nil;

    for (int y = 0; y < height; y++) {
        const char *row = rows[y];
        if (!row) continue;
        for (int x = 0; x < width && row[x] != '\0'; x++) {
            char ch = row[x];
            if (ch == '.') continue;
            KyoTokRGBA c = (ch == 'h') ? hi : fg;
            size_t idx = ((size_t)y * (size_t)width + (size_t)x) * 4;
            pixels[idx + 0] = c.r;
            pixels[idx + 1] = c.g;
            pixels[idx + 2] = c.b;
            pixels[idx + 3] = c.a;
        }
    }

    CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
    CGContextRef ctx = CGBitmapContextCreate(pixels,
                                             (size_t)width,
                                             (size_t)height,
                                             8,
                                             (size_t)width * 4,
                                             cs,
                                             kCGImageAlphaPremultipliedLast | kCGBitmapByteOrder32Big);
    CGImageRef cgImg = ctx ? CGBitmapContextCreateImage(ctx) : NULL;
    UIImage *image = cgImg ? [UIImage imageWithCGImage:cgImg scale:1.0 orientation:UIImageOrientationUp] : nil;
    if (cgImg) CGImageRelease(cgImg);
    if (ctx) CGContextRelease(ctx);
    CGColorSpaceRelease(cs);
    free(pixels);
    return image;
}

#pragma mark - Procedural 16x16 sprite definitions (facing right)

// Frame order: 0=idleA, 1=idleB, 2=blink, 3=walkA, 4=walkB, 5=happy, 6=sleep, 7=drag

static const char *const KyoTokCatFrames[KYOTOK_FRAME_COUNT][16] = {
    // 0: idleA
    {
        "................",
        "..oo......oo....",
        ".okpoooooopko...",
        ".oppspppppspo...",
        ".oppppppppppo...",
        ".opppopppoppo...",
        ".oppheppphepo...",
        ".opppbbnbbppo.o.",
        "..opkbbbbbkpo.po",
        "...oaaaaaaaao.po",
        "..opppbbbpppo.po",
        "..oppsbbbpppoppo",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 1: idleB (gentle breathe + tail flick)
    {
        "................",
        "................",
        "..oo......oo....",
        ".okpoooooopko...",
        ".oppspppppspo...",
        ".oppppppppppo.o.",
        ".oppheppphppo.po",
        ".opppbbnbbppo.po",
        "..opkbbbbbkpoppo",
        "...oaaaaaaaao.po",
        "..opppbbbpppppo.",
        "..oppsbbbpppppo.",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 2: blink
    {
        "................",
        "..oo......oo....",
        ".okpoooooopko...",
        ".oppspppppspo...",
        ".oppppppppppo...",
        ".oppppppppppo...",
        ".opooopppoopo...",
        ".opppbbnbbppo.o.",
        "..opkbbbbbkpo.po",
        "...oaaaaaaaao.po",
        "..opppbbbpppo.po",
        "..oppsbbbpppoppo",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 3: walkA
    {
        "................",
        "..oo......oo....",
        ".okpoooooopko...",
        ".oppspppppspo...",
        ".oppppppppppo...",
        ".oppheppphppo.o.",
        ".opppbbnbbppo.po",
        "..opkbbbbbkpo.po",
        "...oaaaaaaaao.po",
        "..opppbbbpppoppo",
        "..oppsbbbpppppo.",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "..ofo..oo..ofo..",
        "..oo........oo..",
        "................",
    },
    // 4: walkB
    {
        "................",
        "................",
        "..oo......oo..o.",
        ".okpoooooopko.po",
        ".oppspppppspo.po",
        ".oppheppphppoppo",
        ".opppbbnbbpppppo",
        "..opkbbbbbkpppo.",
        "...oaaaaaaaao...",
        "..opppbbbpppo...",
        "..oppsbbbpppo...",
        "..opppbbbpppo...",
        "...oppppppppo...",
        "....ofo..ofo....",
        "....oo....oo....",
        "................",
    },
    // 5: happy (eyes curved, paws up, tail high)
    {
        "..oo......oo.oo.",
        ".okpoooooopkopo.",
        ".oppspppppspopo.",
        ".oppppppppppopo.",
        ".oppopppopppo...",
        ".opkbbnbbkppo...",
        "..opbbbbbbbpppo.",
        "...oaaaaaaaao...",
        ".oooppbbbpppooo.",
        "ofoppsbbbpppopfo",
        ".o.opppbbbpppo..",
        "...oppppppppo...",
        "....opooooop....",
        "....oo....oo....",
        "................",
        "................",
    },
    // 6: sleep (curled cozy loaf)
    {
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "...oo....oo.....",
        "..okpoooopko....",
        "..oppspppspooo..",
        "..oppooppooppps.",
        "..opkbbnbbppppos",
        "..oaaaaaaaaaaao.",
        ".oppbbbbbbpppppo",
        ".oppppppppppppo.",
        "..oooooooooooo..",
        "................",
    },
    // 7: drag (dangling surprised pose)
    {
        "..oo......oo....",
        ".okpoooooopko...",
        ".oppspppppspo...",
        ".opphopppohpo...",
        ".oppheppphepo...",
        ".opppbknbbppo...",
        "..opkbbbbbkpo...",
        "...oaaaaaaaao...",
        ".oooppbbbpppooo.",
        "ofoppsbbbpppopfo",
        "...opppbbbpppo..",
        "...oppppppppo.o.",
        "...oppppppppo.po",
        "....ofo..ofo..po",
        "....ofo..ofo..o.",
        ".....o....o.....",
    },
};

static const char *const KyoTokFoxFrames[KYOTOK_FRAME_COUNT][16] = {
    // 0: idleA
    {
        "................",
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        "oppppspppspppo..",
        ".opppopppoppo...",
        ".obphepphebbbo..",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbo.oo",
        "...oaaaaaaaaoobo",
        "..opppbbbpppopbo",
        "..opppbbbpppoppo",
        "..osppbbbppoppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 1: idleB
    {
        "................",
        "................",
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        "oppppspppspppo..",
        ".obphepphebbo.oo",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbopbo",
        "...oaaaaaaaaoopo",
        "..opppbbbpppppo.",
        "..osppbbbpppppo.",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 2: blink
    {
        "................",
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        "oppppspppspppo..",
        ".oppppppppppo...",
        ".obooopppobbo...",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbo.oo",
        "...oaaaaaaaaoobo",
        "..opppbbbpppopbo",
        "..opppbbbpppoppo",
        "..osppbbbppoppo.",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 3: walkA
    {
        "................",
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        "oppppspppspppo..",
        ".obphepphebbo.oo",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbopbo",
        "...oaaaaaaaaoopo",
        "..opppbbbpppppo.",
        "..osppbbbpppppo.",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "..ofo..oo..ofo..",
        "..oo........oo..",
        "................",
    },
    // 4: walkB
    {
        "................",
        "................",
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        ".obphepphebbbo..",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbo.oo",
        "...oaaaaaaaaoobo",
        "..opppbbbpppopbo",
        "..osppbbbpppppo.",
        "..opppbbbpppppo.",
        "...oppppppppo...",
        "....ofo..ofo....",
        "....oo....oo....",
        "................",
    },
    // 5: happy
    {
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        "oppppspppspppo..",
        ".obpopppopbpo.oo",
        ".obkbbknbbkboobo",
        "..obbbbbbbbboobo",
        "...oaaaaaaaaoopo",
        ".oooppbbbpppooo.",
        "ofopppbbbpppopfo",
        "...osppbbbpppo..",
        "...oppppppppo...",
        "....opooooop....",
        "....oo....oo....",
        "................",
        "................",
    },
    // 6: sleep
    {
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "..oo......oo....",
        ".osboooooobso...",
        ".oppppssppppooo.",
        ".obbooppoobbbpso",
        ".obbpbknbpbbbbbo",
        ".ooaaaaaaaaaaoo.",
        ".oppbbbbbbppppo.",
        ".ospppppppppppo.",
        "..oooooooooooo..",
        "................",
    },
    // 7: drag
    {
        ".oo........oo...",
        "ooso..oo..osoo..",
        "osbpoppppopbso..",
        ".obphoppohbbo...",
        ".obphepphebbbo..",
        ".obbpbknbpbbbo..",
        "..obbbbbbbbbo...",
        "...oaaaaaaaao...",
        ".oooppbbbpppooo.",
        "ofopppbbbpppopfo",
        "...osppbbbpppo..",
        "...oppppppppo.oo",
        "...oppppppppoobo",
        "....ofo..ofo.obo",
        "....ofo..ofo..o.",
        ".....o....o.....",
    },
};

static const char *const KyoTokPenguinFrames[KYOTOK_FRAME_COUNT][16] = {
    // 0: idleA
    {
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...oppbbbbppo...",
        "..opbhebbheppo..",
        "..opbkbnnkbppo..",
        "..opppnnnnpppo..",
        "...oaaaaaaaao...",
        "..osppbbbbppso..",
        ".osppbbbbbbppso.",
        ".ospbbbbbbbbpso.",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "...offo..offo...",
        "................",
    },
    // 1: idleB
    {
        "................",
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...oppbbbbppo...",
        "..opbhebbheppo..",
        "..opbkbnnkbppo..",
        "...oaaaaaaaao...",
        "..osppbbbbppso..",
        ".osppbbbbbbppso.",
        ".ospbbbbbbbbpso.",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "...offo..offo...",
        "................",
    },
    // 2: blink
    {
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...oppbbbbppo...",
        "..opboobbooppo..",
        "..opbkbnnkbppo..",
        "..opppnnnnpppo..",
        "...oaaaaaaaao...",
        "..osppbbbbppso..",
        ".osppbbbbbbppso.",
        ".ospbbbbbbbbpso.",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "...offo..offo...",
        "................",
    },
    // 3: walkA (waddle left foot)
    {
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...oppbbbbppo...",
        "..opbhebbheppo..",
        "..opbkbnnkbppo..",
        "...oaaaaaaaao...",
        "..osppbbbbppso..",
        ".osppbbbbbbppso.",
        ".ospbbbbbbbbpso.",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "..offo...offo...",
        "...oo.....oo....",
        "................",
    },
    // 4: walkB (waddle right foot)
    {
        "................",
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "..opbhebbheppo..",
        "..opbkbnnkbppo..",
        "...oaaaaaaaao...",
        ".ossppbbbbppsso.",
        ".osppbbbbbbppso.",
        "..spbbbbbbbbps..",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "....offo.offo...",
        ".....oo...oo....",
        "................",
    },
    // 5: happy (flippers up!)
    {
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...oppbbbbppo...",
        "..opbopbbopppo..",
        "..opbkbnnkbppo..",
        ".oo.oaaaaaaao.oo",
        "osoooppbbbppooos",
        "osoppbbbbbbpppso",
        ".ospbbbbbbbbpso.",
        "..osppbbbbppso..",
        "...oppppppppo...",
        "....offo.offo...",
        "....ooo...ooo...",
        "................",
        "................",
    },
    // 6: sleep
    {
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "..opboobbooppo..",
        "..opbkbnnkbppo..",
        "..ooaaaaaaaaoo..",
        ".osppbbbbbbppso.",
        ".osppbbbbbbppso.",
        "..offoooooooffo.",
        "................",
    },
    // 7: drag
    {
        ".....oooooo.....",
        "....oppppppo....",
        "...oppppppppo...",
        "...opbhbbhbpo...",
        "..opbhebbheppo..",
        "..opbkbnnkbppo..",
        "...oaaaaaaaao...",
        ".ooosppbbppsooo.",
        "osoppbbbbbbpposo",
        ".o.ospbbbbpso.o.",
        "...osppbbppso...",
        "...oppppppppo...",
        "....offo.offo...",
        "....offo.offo...",
        ".....oo...oo....",
        "................",
    },
};

static const char *const KyoTokShibaFrames[KYOTOK_FRAME_COUNT][16] = {
    // 0: idleA
    {
        "................",
        "..oo......oo....",
        ".ospoooooopso...",
        ".opppopppoppo...",
        ".opbpopppobpo...",
        ".oppheppphepo...",
        ".oppbbbnbbbpo...",
        "..opkbbbbbkpo.o.",
        "...oaaaaaaaaoopo",
        "..opppbbbpppoppo",
        "..opppbbbppoppo.",
        "..osppbbbpppppo.",
        "..oppppppppppo..",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 1: idleB
    {
        "................",
        "................",
        "..oo......oo....",
        ".ospoooooopso...",
        ".opbpopppobpo...",
        ".oppheppphppo.o.",
        ".oppbbbnbbbpoopo",
        "..opkbbbbbkpoppo",
        "...oaaaaaaaao.o.",
        "..opppbbbpppo...",
        "..opppbbbpppo...",
        "..osppbbbpppo...",
        "..oppppppppppo..",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 2: blink
    {
        "................",
        "..oo......oo....",
        ".ospoooooopso...",
        ".opppopppoppo...",
        ".opbpopppobpo...",
        ".oppoopppoopo...",
        ".oppbbbnbbbpo...",
        "..opkbbbbbkpo.o.",
        "...oaaaaaaaaoopo",
        "..opppbbbpppoppo",
        "..opppbbbppoppo.",
        "..osppbbbpppppo.",
        "..oppppppppppo..",
        "..oppppppppppo..",
        "...ofoo..oofo...",
        "................",
    },
    // 3: walkA
    {
        "................",
        "..oo......oo....",
        ".ospoooooopso...",
        ".opbpopppobpo...",
        ".oppheppphepo...",
        ".oppbbbnbbbpo.o.",
        "..opkbbbbbkpoopo",
        "...oaaaaaaaaoopo",
        "..opppbbbpppoppo",
        "..osppbbbpppppo.",
        "..opppbbbpppppo.",
        "..oppppppppppo..",
        "..ofo..oo..ofo..",
        "..ooo......ooo..",
        "................",
        "................",
    },
    // 4: walkB
    {
        "................",
        "................",
        "..oo......oo....",
        ".ospoooooopso...",
        ".opbpopppobpo...",
        ".oppheppphppo.o.",
        ".oppbbbnbbbpoopo",
        "..opkbbbbbkpoppo",
        "...oaaaaaaaao...",
        "..opppbbbpppo...",
        "..osppbbbpppo...",
        "..opppbbbpppo...",
        "...oppppppppo...",
        "....ofo..ofo....",
        "....ooo..ooo....",
        "................",
    },
    // 5: happy (tongue out!)
    {
        "..oo......oo....",
        ".ospoooooopso...",
        ".opbpopppobpo.o.",
        ".oppopppopppo.o.",
        ".oppbbbnbbbpobpo",
        "..opkbbkbbkpoppo",
        "...oaaaaaaaao...",
        ".oooppbbbpppooo.",
        "ofopppbbbpppopfo",
        "...osppbbbpppo..",
        "...oppppppppo...",
        "....opooooop....",
        "....ofo..ofo....",
        "....ooo..ooo....",
        "................",
        "................",
    },
    // 6: sleep
    {
        "................",
        "................",
        "................",
        "................",
        "................",
        "................",
        "...oo....oo.....",
        "..ospoooopso....",
        "..opbppppbpooo..",
        "..oppooppooppbo.",
        "..oppbbbnbbbppo.",
        "..oaaaaaaaaaaao.",
        ".oppbbbbbbpppppo",
        ".oppppppppppppo.",
        "..oooooooooooo..",
        "................",
    },
    // 7: drag
    {
        "..oo......oo....",
        ".ospoooooopso...",
        ".opbpopppobpo...",
        ".opphoppohppo...",
        ".oppheppphepo...",
        ".oppbbbnbbbpo...",
        "..opkbbbbbkpo...",
        "...oaaaaaaaao...",
        ".oooppbbbpppooo.",
        "ofopppbbbpppopfo",
        "...osppbbbpppo..",
        "...oppppppppo.o.",
        "...oppppppppoopo",
        "....ofo..ofo.op.",
        "....ofo..ofo..o.",
        ".....o....o.....",
    },
};

static const char *const KyoTokBoykisserFrames[KYOTOK_FRAME_COUNT][24] = {
    // idleA
    {
        "........................",
        ".........ss.............",
        "........spps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......sppepopepps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppss..",
        "..spppsppppppppspppppa..",
        "..sppppspppppppspppppa..",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sssssssssppps......",
        "..............sss.......",
        "........................",
    },
    // idleB
    {
        "........................",
        ".........ss.............",
        "........ssps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......sppepopepps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppsa..",
        "..spppsppppppppspppppas.",
        "..sppppspppppppsppppp...",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sssssssssppps......",
        "..............sss.......",
        "........................",
    },
    // blink
    {
        "........................",
        ".........ss.............",
        "........spps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spppppppps.......",
        "......sppepopepps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppss..",
        "..spppsppppppppspppppa..",
        "..sppppspppppppspppppa..",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sssssssssppps......",
        "..............sss.......",
        "........................",
    },
    // walkA
    {
        "........................",
        ".........ss.............",
        "........spps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......sppepopepps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppss..",
        "..spppsppppppppspppppa..",
        "..sppppspppppppspppppa..",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....pppssssssssss......",
        "......ss................",
        "........................",
    },
    // walkB
    {
        "........................",
        ".........ss.............",
        "........ssps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......sppepopepps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppsa..",
        "..spppsppppppppspppppas.",
        "..sppppspppppppsppppp...",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sssssssssppps......",
        "...............ss.......",
        "........................",
    },
    // happy
    {
        ".........ss.............",
        "........spps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......spepeoepeps.......",
        ".....spkkpspspkkps......",
        "....sppppppppppppps.....",
        "...sppppppppppppppss....",
        "..sppppppppppppppppps...",
        "...sppppppppppppppppss..",
        "..sppppppppppppppppppa..",
        "..sppppppppppppppppppa..",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sssssssssppps......",
        "..............sss.......",
        "........................",
        "........................",
    },
    // sleep
    {
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........................",
        "........ss....ss........",
        ".......spps..spps.......",
        ".......spppssppps.......",
        "......sppppsspppps......",
        ".....spppppppppppps.....",
        "....sppeeppppppeepps....",
        "....spkkpppnpppkkppss...",
        "...spppppppppppppppaas..",
        "...sppppppppppppppppps..",
        "...sbppppppppppppppbbs..",
        "....ssssssssssssssssss..",
        "........................",
        "........................",
        "........................",
    },
    // drag
    {
        "........................",
        ".........ss.............",
        "........spps..sss.......",
        "........spps.spps.......",
        "........spppsppps.......",
        "........spspppppps......",
        ".......spppspppps.......",
        ".......spepppepps.......",
        "......sppepopepps.......",
        ".....spkkppoppkkps......",
        "....sppppppopppppps.....",
        "...spppppppppppppps.....",
        "...sppppppppppppppps....",
        "...sppspppppppppspppss..",
        "..spppsppppppppspppppa..",
        "..sppppspppppppspppppa..",
        "..spppppppppppppppppps..",
        "..sppppppppppppppppps...",
        "..spppppppppppppppps....",
        "...sppppppppppppppps....",
        "....sppppppppppppps.....",
        ".....sppssssssppps......",
        ".....sffs....sffs.......",
        "........................",
    },
};

static const char *const KyoTokHeartSprite[7] = {
    ".XX.XX.",
    "XhXXXX.",
    "XXXXXX.",
    ".XXXX..",
    "..XX...",
    ".......",
    ".......",
};

static const char *const KyoTokSparkleSprite[7] = {
    "...X...",
    "...X...",
    "..XhX..",
    "XXhhhXX",
    "..XhX..",
    "...X...",
    "...X...",
};

static const char *const KyoTokZzzSprite[5] = {
    "XXXXX",
    "...X.",
    "..X..",
    ".X...",
    "XXXXX",
};

NSArray<UIImage *> *KyoTokFramesForPet(NSString *petID) {
    static NSMutableDictionary<NSString *, NSArray<UIImage *> *> *cache;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        cache = [NSMutableDictionary dictionary];
    });

    NSString *resolvedPet = petID.length ? petID : @"cat";
    NSString *accentID = [KyoTokSettings selectedAccentID] ?: @"coral";
    NSString *key = [NSString stringWithFormat:@"%@|%@", resolvedPet, accentID];

    @synchronized(cache) {
        NSArray<UIImage *> *cached = cache[key];
        if (cached) return cached;

        const char *const (*source)[16] = KyoTokCatFrames;
        if ([resolvedPet isEqualToString:@"fox"]) {
            source = KyoTokFoxFrames;
        } else if ([resolvedPet isEqualToString:@"penguin"]) {
            source = KyoTokPenguinFrames;
        } else if ([resolvedPet isEqualToString:@"shiba"]) {
            source = KyoTokShibaFrames;
        }

        KyoTokPetPalette pal = KyoTokPaletteForPet(resolvedPet);
        KyoTokRGBA accent = [resolvedPet isEqualToString:@"boykisser"]
            ? KyoTokRGB(250, 212, 222)
            : KyoTokAccentRGBA();
        NSMutableArray<UIImage *> *frames = [NSMutableArray arrayWithCapacity:KYOTOK_FRAME_COUNT];
        if ([resolvedPet isEqualToString:@"boykisser"]) {
            for (int i = 0; i < KYOTOK_FRAME_COUNT; i++) {
                UIImage *img = KyoTokRenderPixelGrid(KyoTokBoykisserFrames[i], 24, 24, &pal, accent);
                if (img) [frames addObject:img];
            }
        } else {
            for (int i = 0; i < KYOTOK_FRAME_COUNT; i++) {
                UIImage *img = KyoTokRenderPixelGrid(source[i], KYOTOK_PET_GRID, KYOTOK_PET_GRID, &pal, accent);
                if (img) [frames addObject:img];
            }
        }
        cache[key] = [frames copy];
        return cache[key];
    }
}

UIImage *KyoTokHeartImage(void) {
    static UIImage *img;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        img = KyoTokRenderRawGlyph(KyoTokHeartSprite, 7, 7, KyoTokRGB(252, 92, 125), KyoTokRGB(255, 224, 232));
    });
    return img;
}

UIImage *KyoTokSparkleImage(void) {
    static UIImage *img;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        img = KyoTokRenderRawGlyph(KyoTokSparkleSprite, 7, 7, KyoTokRGB(255, 214, 96), KyoTokRGB(255, 255, 255));
    });
    return img;
}

UIImage *KyoTokZzzImage(void) {
    static UIImage *img;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        img = KyoTokRenderRawGlyph(KyoTokZzzSprite, 5, 5, KyoTokRGB(232, 240, 255), KyoTokRGB(255, 255, 255));
    });
    return img;
}

