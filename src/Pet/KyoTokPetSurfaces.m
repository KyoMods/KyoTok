#import "KyoTokPetSurfaces.h"
#import "KyoTokHooksPrivate.h"
#import <QuartzCore/QuartzCore.h>

@protocol KyoTokPetCommentPanel <NSObject>
- (UIView *)archView;
- (UITableView *)listTableView;
@end

@protocol KyoTokPetCommentContainer <NSObject>
- (UIView *)contentView;
@end

@protocol KyoTokPetTextLine <NSObject>
- (CGRect)bounds;
@end

@protocol KyoTokPetTextLayout <NSObject>
- (NSArray<id<KyoTokPetTextLine>> *)lines;
- (CGSize)textBoundingSize;
@end

@protocol KyoTokPetYYLabel <NSObject>
- (NSString *)text;
- (id<KyoTokPetTextLayout>)textLayout;
- (NSInteger)textVerticalAlignment;
- (BOOL)isVerticalForm;
@end

@interface KyoTokPetSurface ()
@property (nonatomic) BOOL usesTextLayer;
@end

static NSHashTable<UIViewController *> *KyoTokPetCommentPanels;

void KyoTokPetNoteCommentPanel(UIViewController *controller) {
    if (!KyoTokPetCommentPanels) KyoTokPetCommentPanels = [NSHashTable weakObjectsHashTable];
    [KyoTokPetCommentPanels addObject:controller];
}

static CGRect KyoTokPetRectInHost(CALayer *layer, CGRect rect, UIWindow *window, UIView *host) {
    if (!layer || !window || window.windowScene != host.window.windowScene || CGRectIsEmpty(rect)) return CGRectNull;
    CALayer *displayed = layer.presentationLayer ?: layer;
    CALayer *windowLayer = displayed == layer ? window.layer : (window.layer.presentationLayer ?: window.layer);
    CGRect inWindow = [displayed convertRect:rect toLayer:windowLayer];
    CGRect inOverlay = [window convertRect:inWindow toWindow:host.window];
    return [host convertRect:inOverlay fromView:host.window];
}

static BOOL KyoTokPetViewIsDisplayed(UIView *view) {
    return view.window && !view.hidden && view.alpha > 0.05 && !CGRectIsEmpty(view.bounds);
}

static NSString *KyoTokPetTextLayerString(CATextLayer *layer) {
    id text = layer.string;
    if ([text isKindOfClass:NSAttributedString.class]) return [text string];
    return [text isKindOfClass:NSString.class] ? text : nil;
}

@implementation KyoTokPetSurface

- (CGRect)visibleFrameInHost:(UIView *)host fullFrame:(CGRect *)fullFrame {
    UIView *view = self.view;
    CALayer *textLayer = self.textLayer;
    if (!KyoTokPetViewIsDisplayed(view)) return CGRectNull;
    if (self.usesTextLayer && !textLayer) return CGRectNull;
    if (textLayer && (!textLayer.superlayer || textLayer.hidden || textLayer.opacity <= 0.05)) return CGRectNull;
    if (self.text) {
        NSString *shown = textLayer ? KyoTokPetTextLayerString((CATextLayer *)textLayer) :
            [(UIView<KyoTokPetYYLabel> *)view text];
        if (![self.text isEqualToString:shown]) return CGRectNull;
    }
    CGRect local = self.kind == KyoTokPetSurfaceLedge ? self.localRect : view.bounds;
    CGRect rect = KyoTokPetRectInHost(textLayer ?: view.layer, local, view.window, host);
    if (CGRectIsEmpty(rect)) return CGRectNull;
    if (fullFrame) *fullFrame = rect;
    CGRect exposed = CGRectIntersection(rect, host.bounds);
    for (UIView *ancestor = view; ancestor && !CGRectIsEmpty(exposed); ancestor = ancestor.superview) {
        CALayer *presentation = ancestor.layer.presentationLayer;
        if (ancestor.hidden || ancestor.alpha <= 0.05 || (presentation && presentation.opacity <= 0.05)) return CGRectNull;
        if (ancestor.clipsToBounds && (textLayer || ancestor != view)) {
            exposed = CGRectIntersection(exposed, KyoTokPetRectInHost(ancestor.layer, ancestor.bounds, view.window, host));
        }
    }
    // A clipped edge cannot support the pet if the text baseline or the top of the platform scrolled away.
    if (CGRectIsEmpty(exposed) || CGRectGetMinY(exposed) > CGRectGetMinY(rect) + 1.5) return CGRectNull;
    return exposed;
}

@end

static void KyoTokPetAddSurface(NSMutableArray<KyoTokPetSurface *> *surfaces, UIView *host,
                                 UIView *view, CATextLayer *layer, CGRect rect, NSString *text,
                                 NSUInteger line, KyoTokPetSurfaceKind kind) {
    if (surfaces.count >= 140 || (kind == KyoTokPetSurfaceLedge && CGRectGetWidth(rect) < 9.0)) return;
    KyoTokPetSurface *surface = [KyoTokPetSurface new];
    surface.view = view;
    surface.textLayer = layer;
    surface.usesTextLayer = layer != nil;
    surface.localRect = rect;
    surface.text = text;
    surface.lineIndex = line;
    surface.kind = kind;
    surface.sampledFrame = [surface visibleFrameInHost:host fullFrame:NULL];
    if (!CGRectIsEmpty(surface.sampledFrame) || (kind == KyoTokPetSurfaceComments && view.window)) {
        [surfaces addObject:surface];
    }
}

static void KyoTokPetAddTextLines(NSMutableArray<KyoTokPetSurface *> *surfaces, UIView *host, UIView *view,
                                  CATextLayer *layer, NSAttributedString *text, UIFont *font, CGRect rect,
                                  NSTextAlignment alignment, NSLineBreakMode lineBreak, NSUInteger lineLimit) {
    if (!text.length || CGRectIsEmpty(rect)) return;
    NSMutableAttributedString *formatted = [[NSMutableAttributedString alloc] initWithString:text.string
                                                                                  attributes:@{NSFontAttributeName:font}];
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.alignment = alignment;
    [formatted addAttribute:NSParagraphStyleAttributeName value:paragraph range:NSMakeRange(0, text.length)];
    [text enumerateAttributesInRange:NSMakeRange(0, text.length) options:0
                           usingBlock:^(NSDictionary *attributes, NSRange range, __unused BOOL *stop) {
        [formatted addAttributes:attributes range:range];
    }];
    NSTextStorage *storage = [[NSTextStorage alloc] initWithAttributedString:formatted];
    NSLayoutManager *layout = [NSLayoutManager new];
    NSTextContainer *container = [[NSTextContainer alloc] initWithSize:rect.size];
    container.lineFragmentPadding = 0.0;
    container.maximumNumberOfLines = lineLimit;
    container.lineBreakMode = lineBreak;
    [storage addLayoutManager:layout];
    [layout addTextContainer:container];
    NSRange glyphs = [layout glyphRangeForTextContainer:container];
    __block NSUInteger line = 0;
    [layout enumerateLineFragmentsForGlyphRange:glyphs
                                     usingBlock:^(__unused CGRect fragment, CGRect used, __unused NSTextContainer *owner,
                                                  __unused NSRange range, BOOL *stop) {
        CGRect local = CGRectIntersection(rect, CGRectOffset(used, rect.origin.x, rect.origin.y));
        KyoTokPetAddSurface(surfaces, host, view, layer, local, text.string, line++, KyoTokPetSurfaceLedge);
        *stop = (line >= 8);
    }];
}

static void KyoTokPetCollectView(NSMutableArray<KyoTokPetSurface *> *surfaces, UIView *host, UIView *view,
                                 BOOL comments, NSUInteger *budget) {
    if (!*budget || surfaces.count >= 140 || !KyoTokPetViewIsDisplayed(view)) return;
    (*budget)--;
    if (CGRectIsEmpty(CGRectIntersection(host.bounds, KyoTokPetRectInHost(view.layer, view.bounds, view.window, host)))) return;
    static Class yyLabel;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ yyLabel = objc_getClass("YYLabel"); });
    if ([view isKindOfClass:yyLabel]) {
        UIView<KyoTokPetYYLabel> *label = (UIView<KyoTokPetYYLabel> *)view;
        NSString *text = label.text;
        if (!text.length || label.isVerticalForm) return;
        id<KyoTokPetTextLayout> layout = label.textLayout;
        CGFloat freeHeight = MAX(0.0, CGRectGetHeight(view.bounds) - layout.textBoundingSize.height);
        CGFloat offsetY = label.textVerticalAlignment == 1 ? freeHeight * 0.5 :
                          label.textVerticalAlignment == 2 ? freeHeight : 0.0;
        NSUInteger lineIndex = 0;
        for (id<KyoTokPetTextLine> line in layout.lines) {
            CGRect local = CGRectIntersection(view.bounds, CGRectOffset(line.bounds, 0.0, offsetY));
            KyoTokPetAddSurface(surfaces, host, view, nil, local, text, lineIndex++, KyoTokPetSurfaceLedge);
            if (lineIndex == 8) break;
        }
        return;
    }
    if ([view isKindOfClass:UILabel.class]) {
        UILabel *label = (UILabel *)view;
        if (!label.text.length) return;
        CGRect textRect = [label textRectForBounds:label.bounds limitedToNumberOfLines:label.numberOfLines];
        if (label.numberOfLines == 1 || textRect.size.height <= label.font.lineHeight * 1.2) {
            CGFloat textWidth = label.attributedText.length ? label.attributedText.size.width :
                [label.text sizeWithAttributes:@{NSFontAttributeName:label.font}].width;
            CGFloat spare = MAX(0.0, textRect.size.width - ceil(textWidth));
            NSTextAlignment alignment = label.textAlignment;
            BOOL rtl = label.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
            if (alignment == NSTextAlignmentCenter) textRect.origin.x += spare * 0.5;
            else if (alignment == NSTextAlignmentRight || (alignment == NSTextAlignmentNatural && rtl)) textRect.origin.x += spare;
            textRect.size.width -= spare;
            KyoTokPetAddSurface(surfaces, host, label, nil, CGRectIntersection(label.bounds, textRect),
                               label.text, 0, KyoTokPetSurfaceLedge);
        } else {
            NSAttributedString *text = label.attributedText ?: [[NSAttributedString alloc] initWithString:label.text];
            KyoTokPetAddTextLines(surfaces, host, label, nil, text, label.font, textRect,
                                  label.textAlignment, label.lineBreakMode, label.numberOfLines);
        }
        return;
    }
    if (!comments && ![view isKindOfClass:UIScrollView.class]) {
        NSString *name = NSStringFromClass(view.class);
        BOOL ledge = [view isKindOfClass:UIButton.class] || [name hasSuffix:@"ChipView"] || [name hasSuffix:@"CardView"];
        if (ledge && view.bounds.size.height >= 16.0 && view.bounds.size.height <= 110.0) {
            KyoTokPetAddSurface(surfaces, host, view, nil, view.bounds, nil, 0, KyoTokPetSurfaceLedge);
        }
    }
    for (CALayer *layer in view.layer.sublayers) {
        if (![layer isKindOfClass:CATextLayer.class] || layer.hidden || layer.opacity <= 0.05) continue;
        CATextLayer *textLayer = (CATextLayer *)layer;
        NSString *string = KyoTokPetTextLayerString(textLayer);
        if (!string.length) continue;
        NSAttributedString *text = [textLayer.string isKindOfClass:NSAttributedString.class] ? textLayer.string :
            [[NSAttributedString alloc] initWithString:string];
        CATextLayerAlignmentMode alignment = textLayer.alignmentMode;
        NSTextAlignment textAlignment = [alignment isEqual:kCAAlignmentCenter] ? NSTextAlignmentCenter :
            [alignment isEqual:kCAAlignmentRight] ? NSTextAlignmentRight : NSTextAlignmentNatural;
        KyoTokPetAddTextLines(surfaces, host, view, textLayer, text,
                              [UIFont systemFontOfSize:MAX(1.0, textLayer.fontSize)], textLayer.bounds,
                              textAlignment, NSLineBreakByWordWrapping, textLayer.wrapped ? 0 : 1);
    }
    for (UIView *child in view.subviews.reverseObjectEnumerator) {
        if (!*budget || surfaces.count >= 140) break;
        KyoTokPetCollectView(surfaces, host, child, comments, budget);
    }
}

static UIView *KyoTokPetCommentSurface(UIViewController<KyoTokPetCommentPanel> *panel) {
    UIView *arch = panel.archView;
    if (KyoTokPetViewIsDisplayed(arch)) return arch;
    Class adaptiveClass = objc_getClass("TTKCommentAdaptiveContainerViewController");
    for (UIViewController *parent = panel.parentViewController; parent; parent = parent.parentViewController) {
        if ([parent isKindOfClass:adaptiveClass]) return [(UIViewController<KyoTokPetCommentContainer> *)parent contentView];
    }
    return panel.viewIfLoaded;
}

NSArray<KyoTokPetSurface *> *KyoTokPetScanSurfaces(UIView *host) {
    UIViewController *top = KyoTokTopHostViewController();
    UIView *topView = top.viewIfLoaded;
    UIWindow *window = topView.window;
    if (!window || window.windowScene != host.window.windowScene) return @[];
    NSMutableArray<KyoTokPetSurface *> *surfaces = [NSMutableArray array];
    UIViewController<KyoTokPetCommentPanel> *visiblePanel = nil;
    UIView *sheet = nil;
    Class adaptiveClass = objc_getClass("TTKCommentAdaptiveContainerViewController");
    BOOL permitsComments = !top.presentingViewController || [top isKindOfClass:adaptiveClass];
    for (UIViewController<KyoTokPetCommentPanel> *panel in KyoTokPetCommentPanels) {
        UIView *root = panel.viewIfLoaded;
        if (root.window != window || !KyoTokPetViewIsDisplayed(root) ||
            (!permitsComments && ![root isDescendantOfView:topView] && root != topView)) continue;
        UIView *candidate = KyoTokPetCommentSurface(panel);
        if (!KyoTokPetViewIsDisplayed(candidate)) continue;
        CGRect frame = KyoTokPetRectInHost(candidate.layer, candidate.bounds, window, host);
        if (CGRectGetWidth(frame) < MIN(240.0, CGRectGetWidth(host.bounds) * 0.42) ||
            CGRectGetHeight(frame) < 70.0) continue;
        if (!sheet || CGRectGetMinY(frame) < CGRectGetMinY(KyoTokPetRectInHost(sheet.layer, sheet.bounds, window, host))) {
            visiblePanel = panel;
            sheet = candidate;
        }
    }
    if (sheet) {
        KyoTokPetAddSurface(surfaces, host, sheet, nil, sheet.bounds, nil, 0, KyoTokPetSurfaceComments);
    }
    CGRect sheetFrame = sheet ? KyoTokPetRectInHost(sheet.layer, sheet.bounds, window, host) : CGRectNull;
    for (TTKTabBar *bar in KyoTokActiveTabBars()) {
        if (bar.window != window || !KyoTokPetViewIsDisplayed(bar) ||
            (top.presentingViewController && ![bar isDescendantOfView:topView])) continue;
        CGRect barFrame = KyoTokPetRectInHost(bar.layer, bar.bounds, window, host);
        if (CGRectIntersectsRect(sheetFrame, barFrame)) continue;
        KyoTokPetAddSurface(surfaces, host, bar, nil, bar.bounds, nil, 0, KyoTokPetSurfaceTabBar);
    }

    NSUInteger budget = 420;
    if (visiblePanel) {
        UITableView *table = visiblePanel.listTableView;
        for (UITableViewCell *cell in table.visibleCells) {
            if (!budget || surfaces.count >= 140) break;
            KyoTokPetCollectView(surfaces, host, cell.contentView, YES, &budget);
        }
        if (!table) KyoTokPetCollectView(surfaces, host, sheet, YES, &budget);
    } else {
        KyoTokPetCollectView(surfaces, host, topView, NO, &budget);
    }
    return surfaces;
}
