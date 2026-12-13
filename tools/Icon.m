// Original keycap artwork. Render each legacy ICNS size at its native resolution.
#import <Cocoa/Cocoa.h>

static NSColor *rgb(int hex) {
    return [NSColor colorWithSRGBRed:((hex>>16)&255)/255.0 green:((hex>>8)&255)/255.0
                               blue:(hex&255)/255.0 alpha:1];
}
static void surface(NSRect rect, CGFloat radius, int top, int bottom, CGFloat blur) {
    NSBezierPath *p = [NSBezierPath bezierPathWithRoundedRect:rect xRadius:radius yRadius:radius];
    if (blur) {
        [NSGraphicsContext saveGraphicsState];
        NSShadow *s = [NSShadow new];
        s.shadowOffset = NSMakeSize(0,-blur*0.56);
        s.shadowBlurRadius = blur;
        s.shadowColor = [NSColor colorWithWhite:0 alpha:0.30];
        [s set]; [rgb(bottom) setFill]; [p fill];
        [NSGraphicsContext restoreGraphicsState];
    }
    [[[NSGradient alloc] initWithStartingColor:rgb(top) endingColor:rgb(bottom)]
        drawInBezierPath:p angle:-90];
}
static void draw(int pixels) {
    CGFloat scale = pixels / 1024.0;
    NSAffineTransform *t = [NSAffineTransform transform];
    [t scaleBy:scale]; [t concat];
    surface(NSMakeRect(100,100,824,824),190,0x45caff,0x1843cb,24);
    surface(NSMakeRect(102,103,820,816),188,0x51ccff,0x164dd9,0);
    surface(NSMakeRect(235,226,554,552),126,0xe4f8ff,0x95bbf9,32);
    surface(NSMakeRect(237,294,550,492),120,0xffffff,0xd5eaff,0);
    surface(NSMakeRect(243,302,538,478),114,0xffffff,0xe2f3ff,0);
    NSBezierPath *check = [NSBezierPath bezierPath];
    [check moveToPoint:NSMakePoint(370,536)];
    [check lineToPoint:NSMakePoint(471,435)];
    [check lineToPoint:NSMakePoint(659,633)];
    check.lineWidth = pixels <= 32 ? 98 : 80;
    check.lineJoinStyle = NSLineJoinStyleRound;
    check.lineCapStyle = NSLineCapStyleRound;
    [rgb(0x1166df) setStroke]; [check stroke];
}
int main(int argc, const char **argv) {
    if (argc != 2) return 1;
    for (int size=16;size<=512;size*=2) for(int factor=1;factor<=2;factor++) @autoreleasepool {
        if (size==64) continue;
        int n = size*factor;
        NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
            pixelsWide:n pixelsHigh:n bitsPerSample:8 samplesPerPixel:4 hasAlpha:YES
            isPlanar:NO colorSpaceName:NSDeviceRGBColorSpace bytesPerRow:0 bitsPerPixel:0];
        NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
        draw(n);
        NSGraphicsContext.currentContext = nil;
        NSString *path = [NSString stringWithFormat:@"%s/icon_%dx%d%@.png",argv[1],size,size,
                          factor==2 ? @"@2x" : @""];
        if (![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}]
              writeToFile:path atomically:YES]) return 2;
    }
}
