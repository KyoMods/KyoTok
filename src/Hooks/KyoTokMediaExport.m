#import "KyoTokMediaExport.h"
#import "KyoTokHooksPrivate.h"
#import "KyoTokUIPrivate.h"
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface TTKNShareBasePanelViewController : UIViewController
- (void)dismissAnimated:(BOOL)animated completion:(dispatch_block_t)completion;
@end

@interface KyoTokVideoVariant : NSObject
@property (nonatomic) NSInteger width;
@property (nonatomic) NSInteger height;
@property (nonatomic) NSInteger bitrate;
@property (nonatomic) long long byteCount;
@property (nonatomic, copy) NSString *codec;
@property (nonatomic, copy) NSString *fileID;
@property (nonatomic, strong) NSMutableOrderedSet<NSURL *> *urls;
@end

@implementation KyoTokVideoVariant
@end

static void KyoTokAppendURLs(NSMutableOrderedSet<NSURL *> *urls, id model) {
    if (![model respondsToSelector:@selector(URLList)]) return;
    NSArray *origin = [model respondsToSelector:@selector(originURLList)] ? [model originURLList] : nil;
    for (id list in @[ origin ?: @[], [model URLList] ?: @[] ]) {
        if (![list isKindOfClass:NSArray.class]) continue;
        for (id value in list) {
            NSURL *url = [value isKindOfClass:NSString.class] ? [NSURL URLWithString:value] : nil;
            if ([value isKindOfClass:NSURL.class]) url = value;
            if ([url.scheme.lowercaseString isEqualToString:@"https"] && url.host.length &&
                !url.user && !url.password) [urls addObject:url];
        }
    }
}

static void KyoTokAddVideoVariant(NSMutableArray<KyoTokVideoVariant *> *variants, KyoTokVideoVariant *candidate) {
    if (!candidate.urls.count) return;
    for (KyoTokVideoVariant *existing in variants) {
        BOOL sameFile = candidate.fileID.length && [existing.fileID isEqualToString:candidate.fileID];
        for (NSURL *url in candidate.urls) {
            if ([existing.urls containsObject:url]) {
                sameFile = YES;
                break;
            }
        }
        if (!sameFile) continue;
        [existing.urls unionOrderedSet:candidate.urls];
        if (!existing.codec) existing.codec = candidate.codec;
        if (existing.byteCount <= 0) existing.byteCount = candidate.byteCount;
        return;
    }
    [variants addObject:candidate];
}

static KyoTokVideoVariant *KyoTokMakeVariant(AWEURLModel *url, NSInteger width, NSInteger height) {
    KyoTokVideoVariant *variant = [KyoTokVideoVariant new];
    variant.urls = [NSMutableOrderedSet orderedSet];
    KyoTokAppendURLs(variant.urls, url);
    variant.width = width > 0 ? width : (NSInteger)[url imageWidth];
    variant.height = height > 0 ? height : (NSInteger)[url imageHeight];
    variant.byteCount = [url remoteFileSize];
    return variant;
}

static NSString *KyoTokVideoCodec(NSString *codec) {
    if (![codec isKindOfClass:NSString.class]) return nil;
    NSString *name = [[codec lowercaseString] stringByReplacingOccurrencesOfString:@"." withString:@""];
    if ([name hasPrefix:@"h264"] || [name hasPrefix:@"avc"] || [name isEqualToString:@"264"]) return @"H.264";
    if ([name hasPrefix:@"h265"] || [name hasPrefix:@"hev"] || [name hasPrefix:@"hvc"] || [name isEqualToString:@"265"]) return @"HEVC";
    if ([name hasPrefix:@"av1"] || [name hasPrefix:@"av01"]) return @"AV1";
    return nil;
}

static NSArray<KyoTokVideoVariant *> *KyoTokVideoVariants(AWEVideoModel *video) {
    if (!video) return @[];
    NSMutableArray<KyoTokVideoVariant *> *variants = [NSMutableArray array];
    NSArray *sdr = [video SDRBitrateModels];
    NSArray *regular = [video bitrateModels];
    for (NSArray *list in @[ sdr ?: @[], regular ?: @[] ]) {
        if (![list isKindOfClass:NSArray.class]) continue;
        for (AWEVideoBSModel *model in list) {
            if (![model isKindOfClass:objc_getClass("AWEVideoBSModel")]) continue;
            KyoTokVideoVariant *variant = KyoTokMakeVariant([model playAddr], [model width], [model height]);
            variant.bitrate = [model bitrate];
            variant.codec = KyoTokVideoCodec([model codec]);
            if ([model fileSize] > 0) variant.byteCount = [model fileSize];
            variant.fileID = [model fileID];
            KyoTokAddVideoVariant(variants, variant);
        }
    }

    NSInteger width = [video width].integerValue;
    NSInteger height = [video height].integerValue;
    // The download URL can be a different encode. Keep its CDN fallbacks together.
    KyoTokVideoVariant *download = KyoTokMakeVariant([video downloadNoWatermarkURL], 0, 0);
    KyoTokAddVideoVariant(variants, download);
    KyoTokAddVideoVariant(variants, KyoTokMakeVariant([video downloadURL], 0, 0));

    KyoTokVideoVariant *h264 = KyoTokMakeVariant([video h264DownloadURL], 0, 0);
    h264.codec = @"H.264";
    KyoTokAddVideoVariant(variants, h264);
    h264 = KyoTokMakeVariant([video h264URL], width, height);
    h264.codec = @"H.264";
    KyoTokAddVideoVariant(variants, h264);
    KyoTokAddVideoVariant(variants, KyoTokMakeVariant([video playURL], width, height));
    [variants sortUsingComparator:^NSComparisonResult(KyoTokVideoVariant *a, KyoTokVideoVariant *b) {
        NSInteger sizeA = MIN(a.width, a.height);
        NSInteger sizeB = MIN(b.width, b.height);
        if (sizeA != sizeB) return sizeA > sizeB ? NSOrderedAscending : NSOrderedDescending;
        if (a.bitrate != b.bitrate) return a.bitrate > b.bitrate ? NSOrderedAscending : NSOrderedDescending;
        return NSOrderedSame;
    }];
    return variants;
}

static NSString *KyoTokVideoVariantTitle(KyoTokVideoVariant *variant) {
    NSInteger resolution = MIN(variant.width, variant.height);
    if (resolution == 2160) return @"2160p 4K";
    if (resolution == 1080) return @"1080p Full HD";
    if (resolution == 720) return @"720p HD";
    if (resolution > 0) return [NSString stringWithFormat:@"%ldp", (long)resolution];
    return KyoTokTr(@"Исходное качество");
}

static NSString *KyoTokVideoVariantSubtitle(KyoTokVideoVariant *variant) {
    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    if (variant.width > 0 && variant.height > 0) {
        [parts addObject:[NSString stringWithFormat:@"%ld×%ld", (long)variant.width, (long)variant.height]];
    }
    if (variant.codec.length) [parts addObject:variant.codec];
    if (variant.byteCount > 0) {
        double size = (double)variant.byteCount / 1000000.0;
        NSNumberFormatter *formatter = [NSNumberFormatter new];
        formatter.locale = [NSLocale localeWithLocaleIdentifier:[KyoTokSettings languageCode]];
        formatter.numberStyle = NSNumberFormatterDecimalStyle;
        formatter.maximumFractionDigits = 1;
        if (size >= 0.1) {
            [parts addObject:[NSString stringWithFormat:KyoTokL(@"%@ МБ", @"%@ MB"), [formatter stringFromNumber:@(size)]]];
        } else {
            [parts addObject:[NSString stringWithFormat:KyoTokL(@"%@ КБ", @"%@ KB"), [formatter stringFromNumber:@(size * 1000.0)]]];
        }
    } else if (variant.bitrate >= 1000) {
        [parts addObject:[NSString stringWithFormat:KyoTokTr(@"%ld кбит/с"), (long)(variant.bitrate / 1000)]];
    }
    return [parts componentsJoinedByString:@" · "];
}

static NSArray<NSArray<NSURL *> *> *KyoTokCarouselPhotos(AWEAwemeModel *aweme) {
    NSArray *photos = [[aweme photoAlbum] photos];
    NSArray *images = [aweme images];
    NSMutableArray *groups = [NSMutableArray array];
    NSUInteger photoCount = [photos isKindOfClass:NSArray.class] ? photos.count : 0;
    NSUInteger imageCount = [images isKindOfClass:NSArray.class] ? images.count : 0;
    for (NSUInteger i = 0; i < MAX(photoCount, imageCount); ++i) {
        NSMutableOrderedSet *urls = [NSMutableOrderedSet orderedSet];
        AWEPhotoAlbumPhoto *photo = i < photoCount ? photos[i] : nil;
        if ([photo respondsToSelector:@selector(originPhotoURL)]) KyoTokAppendURLs(urls, [photo originPhotoURL]);
        AWEImageInfo *image = i < imageCount ? images[i] : nil;
        if ([image respondsToSelector:@selector(large)]) KyoTokAppendURLs(urls, [image large]);
        [groups addObject:urls.array];
    }
    return groups;
}

static NSURL *KyoTokMakeMediaDirectory(void) {
    NSURL *directory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES]
        URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    return [NSFileManager.defaultManager createDirectoryAtURL:directory
                                 withIntermediateDirectories:YES attributes:nil error:NULL] ? directory : nil;
}

static void KyoTokRemoveMediaFiles(NSURL *directory) {
    if (directory) [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];
}

static void KyoTokFinishMediaExport(NSArray<NSURL *> *files, NSURL *directory, PHAssetResourceType photosType) {
    if (!files.count) {
        KyoTokRemoveMediaFiles(directory);
        [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
        return;
    }
    if (photosType) {
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
            if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
                KyoTokFinishMediaExport(files, directory, 0);
                return;
            }
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                for (NSURL *file in files) {
                    [PHAssetCreationRequest.creationRequestForAsset addResourceWithType:photosType fileURL:file options:nil];
                }
            } completionHandler:^(BOOL success, __unused NSError *error) {
                if (!success) {
                    KyoTokFinishMediaExport(files, directory, 0);
                    return;
                }
                KyoTokRemoveMediaFiles(directory);
                [KyoTokGlassPanel showToast:KyoTokTr(@"Сохранено в Фото")];
            }];
        }];
        return;
    }
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presenter = KyoTokTopHostViewController();
        if (!presenter.viewIfLoaded.window || presenter.presentedViewController) {
            KyoTokRemoveMediaFiles(directory);
            [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
            return;
        }
        UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:files applicationActivities:nil];
        KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, nil);
        sheet.completionWithItemsHandler = ^(__unused UIActivityType activity, BOOL completed,
                                             __unused NSArray *items, NSError *error) {
            KyoTokRemoveMediaFiles(directory);
            if (error) [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
            else if (completed) [KyoTokGlassPanel showToast:KyoTokTr(@"Файл экспортирован")];
        };
        [presenter presentViewController:sheet animated:YES completion:nil];
    });
}

typedef void (^KyoTokMediaFileCompletion)(NSURL *file);
typedef void (^KyoTokValidateDownload)(NSURL *location, NSURLResponse *response, KyoTokMediaFileCompletion completion);

static void KyoTokDownloadMedia(NSArray<NSURL *> *urls, NSUInteger index, KyoTokValidateDownload validate,
                                KyoTokMediaFileCompletion completion) {
    if (index >= urls.count) {
        completion(nil);
        return;
    }
    static NSURLSession *session;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
        configuration.HTTPShouldSetCookies = NO;
        configuration.timeoutIntervalForResource = 120;
        session = [NSURLSession sessionWithConfiguration:configuration];
    });
    NSURLSessionDownloadTask *task = [session downloadTaskWithURL:urls[index]
                                               completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
        KyoTokMediaFileCompletion finish = ^(NSURL *file) {
            if (file) completion(file);
            else KyoTokDownloadMedia(urls, index + 1, validate, completion);
        };
        if (error || !location || http.statusCode < 200 || http.statusCode >= 300 ||
            ![response.URL.scheme.lowercaseString isEqualToString:@"https"]) {
            finish(nil);
            return;
        }
        validate(location, response, finish);
    }];
    [task resume];
}

static void KyoTokDownloadTrack(NSArray<NSURL *> *urls, NSURL *directory, AVMediaType type,
                                BOOL videoContainer, BOOL requireMP3, KyoTokMediaFileCompletion completion) {
    if (!directory) {
        completion(nil);
        return;
    }
    KyoTokDownloadMedia(urls, 0, ^(NSURL *location, NSURLResponse *response, KyoTokMediaFileCompletion finish) {
        NSString *mime = response.MIMEType.lowercaseString;
        NSString *pathExtension = response.URL.pathExtension.lowercaseString;
        if ([mime containsString:@"mpegurl"] || [pathExtension isEqualToString:@"m3u8"]) {
            finish(nil);
            return;
        }
        BOOL mp3 = !videoContainer && ([mime isEqualToString:@"audio/mpeg"] || [pathExtension isEqualToString:@"mp3"]);
        NSString *name = videoContainer ? KyoTokL(@"KyoTok Видео.mp4", @"KyoTok Video.mp4")
            : (mp3 ? KyoTokL(@"KyoTok Звук.mp3", @"KyoTok Audio.mp3") : @"input.m4a");
        if (requireMP3 && !mp3) {
            finish(nil);
            return;
        }
        NSURL *input = [directory URLByAppendingPathComponent:name];
        if (![NSFileManager.defaultManager moveItemAtURL:location toURL:input error:NULL]) {
            finish(nil);
            return;
        }
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:input options:nil];
        [asset loadTracksWithMediaType:type completionHandler:^(NSArray<AVAssetTrack *> *tracks, NSError *error) {
            // Objective-C has no equivalent to Swift's typed asynchronous property loader.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
            BOOL protectedContent = asset.hasProtectedContent;
            BOOL verifiedMP3 = !requireMP3;
            if (requireMP3 && tracks.count == 1) {
                for (id description in tracks.firstObject.formatDescriptions) {
                    if (CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)description) == kAudioFormatMPEGLayer3) {
                        verifiedMP3 = YES;
                        break;
                    }
                }
            }
#pragma clang diagnostic pop
            if (error || !tracks.count || protectedContent || !verifiedMP3) {
                [NSFileManager.defaultManager removeItemAtURL:input error:NULL];
                finish(nil);
                return;
            }
            finish(input);
        }];
    }, completion);
}

static void KyoTokExportM4A(NSURL *input, NSURL *directory, KyoTokMediaFileCompletion completion) {
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:input options:nil];
    AVAssetExportSession *exporter = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetAppleM4A];
    if (![exporter.supportedFileTypes containsObject:AVFileTypeAppleM4A]) {
        completion(nil);
        return;
    }
    NSURL *output = [directory URLByAppendingPathComponent:KyoTokL(@"KyoTok Звук.m4a", @"KyoTok Audio.m4a")];
    exporter.outputURL = output;
    exporter.outputFileType = AVFileTypeAppleM4A;
    [exporter exportAsynchronouslyWithCompletionHandler:^{
        if (exporter.status == AVAssetExportSessionStatusCompleted) completion(output);
        else {
            [NSFileManager.defaultManager removeItemAtURL:output error:NULL];
            completion(nil);
        }
    }];
}

static BOOL KyoTokCanExportPostAudio(AWEAwemeModel *aweme) {
    NSString *account = [[objc_getClass("AWEUserService") sharedService] currentLoginUser].userID;
    if (!account.length || ![account isEqualToString:[aweme author].userID] ||
        [aweme musicIsMutedDueToCopyrightViolation]) return NO;
    AWEMusicModel *music = [aweme music];
    AWEMusicModel *added = [aweme addedSoundMusicInfo];
    for (id item in @[ music ?: NSNull.null, added ?: NSNull.null ]) {
        if (item == NSNull.null) continue;
        AWEMusicModel *sound = item;
        if (![sound isOriginalSound] || [sound isPGC] || ![account isEqualToString:[sound ownerId]]) return NO;
    }
    return YES;
}

static void KyoTokSaveAudio(NSArray<NSURL *> *audio, NSArray<NSURL *> *video, BOOL mp3) {
    [KyoTokGlassPanel showToast:KyoTokTr(@"Подготовка звука…")];
    NSURL *directory = KyoTokMakeMediaDirectory();
    KyoTokMediaFileCompletion finish = ^(NSURL *file) {
        KyoTokFinishMediaExport(file ? @[ file ] : @[], directory, 0);
    };
    if (mp3) {
        KyoTokDownloadTrack(audio, directory, AVMediaTypeAudio, NO, YES, finish);
        return;
    }
    void (^fallback)(void) = ^{
        // Fetch a regular downloadable video and read its unprotected audio track.
        KyoTokDownloadTrack(video, directory, AVMediaTypeAudio, YES, NO, ^(NSURL *input) {
            if (input) KyoTokExportM4A(input, directory, finish);
            else finish(nil);
        });
    };
    KyoTokDownloadTrack(audio, directory, AVMediaTypeAudio, NO, NO, ^(NSURL *file) {
        if (!file) fallback();
        else KyoTokExportM4A(file, directory, ^(NSURL *output) {
            if (output) finish(output);
            else {
                [NSFileManager.defaultManager removeItemAtURL:file error:NULL];
                fallback();
            }
        });
    });
}

static void KyoTokDownloadPhoto(NSArray<NSURL *> *urls, NSUInteger slide, NSURL *directory, BOOL toPhotos,
                                KyoTokMediaFileCompletion completion) {
    KyoTokDownloadMedia(urls, 0, ^(NSURL *location, __unused NSURLResponse *response, KyoTokMediaFileCompletion finish) {
        CGImageSourceRef image = CGImageSourceCreateWithURL((__bridge CFURLRef)location, NULL);
        if (!image) {
            finish(nil);
            return;
        }
        CFStringRef identifier = CGImageSourceGetType(image);
        UTType *type = identifier ? [UTType typeWithIdentifier:(__bridge NSString *)identifier] : nil;
        NSString *extension = [type conformsToType:UTTypeImage] && CGImageSourceGetStatus(image) == kCGImageStatusComplete &&
            CGImageSourceGetCount(image) > 0 ? type.preferredFilenameExtension : nil;
        NSURL *result = nil;
        if (extension.length) {
            BOOL convert = toPhotos && ![type conformsToType:UTTypeJPEG] && ![type conformsToType:UTTypePNG] &&
                ![type conformsToType:UTTypeHEIC] && ![type conformsToType:UTTypeGIF];
            NSString *name = [NSString stringWithFormat:KyoTokL(@"KyoTok Фото %lu", @"KyoTok Photo %lu"), (unsigned long)(slide + 1)];
            NSURL *file = [directory URLByAppendingPathComponent:[name stringByAppendingPathExtension:convert ? @"png" : extension]];
            if (convert) {
                CGImageDestinationRef writer = CGImageDestinationCreateWithURL((__bridge CFURLRef)file,
                    (__bridge CFStringRef)UTTypePNG.identifier, 1, NULL);
                if (writer) {
                    CGImageDestinationAddImageFromSource(writer, image, 0, NULL);
                    if (CGImageDestinationFinalize(writer)) result = file;
                    CFRelease(writer);
                }
            } else if ([NSFileManager.defaultManager moveItemAtURL:location toURL:file error:NULL]) {
                result = file;
            }
        }
        CFRelease(image);
        finish(result);
    }, completion);
}

static void KyoTokDownloadPhotoSelection(NSArray<NSArray<NSURL *> *> *groups, NSArray<NSNumber *> *slides,
                                        NSURL *directory, BOOL toPhotos, NSMutableArray<NSURL *> *files) {
    if (!slides.count) {
        KyoTokFinishMediaExport(files, directory, toPhotos ? PHAssetResourceTypePhoto : 0);
        return;
    }
    NSUInteger slide = slides.firstObject.unsignedIntegerValue;
    KyoTokDownloadPhoto(groups[slide], slide, directory, toPhotos, ^(NSURL *file) {
        if (!file) {
            KyoTokRemoveMediaFiles(directory);
            [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать выбранные фото")];
            return;
        }
        [files addObject:file];
        KyoTokDownloadPhotoSelection(groups, [slides subarrayWithRange:NSMakeRange(1, slides.count - 1)],
                                     directory, toPhotos, files);
    });
}

@interface KyoTokDownloadSheet : KyoTokModalPicker
@property (nonatomic, copy) NSString *heading;
@property (nonatomic, strong) NSMutableArray<KyoTokNavRow *> *rows;
- (void)addAction:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol action:(dispatch_block_t)action;
- (void)presentInHost;
@end

@implementation KyoTokDownloadSheet

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.rows = [NSMutableArray array];
        self.followsInterfaceStyle = YES;
        self.accessibilityViewIsModal = YES;
    }
    return self;
}

- (void)addAction:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol action:(dispatch_block_t)action {
    KyoTokNavRow *row = [[KyoTokNavRow alloc] initWithSymbol:symbol title:title subtitle:subtitle
        value:nil valueActive:NO trailingSymbol:@"chevron.right" showSeparator:YES];
    row.followsInterfaceStyle = YES;
    if (!subtitle.length) row.titleLabel.numberOfLines = 2;
    __weak KyoTokDownloadSheet *weakSheet = self;
    [row addAction:[UIAction actionWithHandler:^(__unused UIAction *item) {
        [weakSheet dismissWithCompletion:action];
    }] forControlEvents:UIControlEventTouchUpInside];
    [self.rows addObject:row];
}

- (void)presentInHost {
    UIViewController *presenter = KyoTokTopHostViewController();
    UIView *host = presenter.viewIfLoaded;
    if (!host.window || presenter.presentedViewController || [presenter isKindOfClass:UIAlertController.class]) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось открыть меню скачивания")];
        return;
    }
    for (UIView *child in host.subviews) {
        if ([child isKindOfClass:KyoTokDownloadSheet.class]) return;
    }

    self.rows.lastObject.separatorView.hidden = YES;
    UIScrollView *scroll = [UIScrollView new];
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:self.rows];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    UILayoutGuide *content = scroll.contentLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor],
        [stack.bottomAnchor constraintEqualToAnchor:content.bottomAnchor],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor],
    ]];

    CGFloat height = 0.0;
    for (KyoTokNavRow *row in self.rows) {
        CGFloat rowHeight = row.subtitleLabel ? 56.0 : 55.0;
        [row.heightAnchor constraintEqualToConstant:rowHeight].active = YES;
        height += rowHeight;
    }
    [self setupShellInView:host fromSource:nil title:self.heading trailingText:nil trailingOut:NULL
                 footerBtn:KyoTokTr(@"Закрыть") footerTint:UIColor.labelColor
                bodyHeight:MIN(height, 350.0) content:scroll];
    [self presentAnimated];
    UIAccessibilityPostNotification(UIAccessibilityScreenChangedNotification, self.rows.firstObject);
}

- (BOOL)accessibilityPerformEscape {
    [self dismiss];
    return YES;
}

@end

static KyoTokDownloadSheet *KyoTokMakeDownloadSheet(NSString *heading) {
    KyoTokDownloadSheet *sheet = [[KyoTokDownloadSheet alloc] initWithFrame:CGRectZero];
    sheet.heading = KyoTokTr(heading);
    return sheet;
}

static void KyoTokChooseDestination(void (^save)(BOOL toPhotos)) {
    KyoTokDownloadSheet *sheet = KyoTokMakeDownloadSheet(@"Куда сохранить?");
    [sheet addAction:KyoTokTr(@"Сохранить в Фото") subtitle:nil symbol:@"photo.on.rectangle" action:^{ save(YES); }];
    [sheet addAction:KyoTokTr(@"Поделиться или сохранить в Файлы") subtitle:nil symbol:@"square.and.arrow.up" action:^{ save(NO); }];
    [sheet presentInHost];
}

static void KyoTokChoosePhotos(NSArray<NSArray<NSURL *> *> *groups, NSArray<NSNumber *> *slides) {
    KyoTokChooseDestination(^(BOOL toPhotos) {
        NSURL *directory = KyoTokMakeMediaDirectory();
        if (!directory) {
            KyoTokFinishMediaExport(@[], nil, 0);
            return;
        }
        [KyoTokGlassPanel showToast:KyoTokTr(@"Скачивание фото…")];
        KyoTokDownloadPhotoSelection(groups, slides, directory, toPhotos, [NSMutableArray array]);
    });
}

static void KyoTokChooseVideo(KyoTokVideoVariant *variant) {
    KyoTokChooseDestination(^(BOOL toPhotos) {
        NSURL *directory = KyoTokMakeMediaDirectory();
        [KyoTokGlassPanel showToast:KyoTokTr(@"Скачивание видео…")];
        KyoTokDownloadTrack(variant.urls.array, directory, AVMediaTypeVideo, YES, NO, ^(NSURL *file) {
            KyoTokFinishMediaExport(file ? @[ file ] : @[], directory, toPhotos ? PHAssetResourceTypeVideo : 0);
        });
    });
}

BOOL KyoTokInterceptDownloadShare(AWEDownloadShareChannel *channel, KyoTokDownloadShareCompletion completion) {
    if (![NSThread isMainThread] || ![KyoTokSettings boolForKey:@"media_export"]) return NO;
    AWEAwemeModel *aweme = [[channel downloadOptions] awemeModel] ?: [[channel context] aweme];
    if (![aweme isKindOfClass:objc_getClass("AWEAwemeModel")] || [aweme preventDownload]) return NO;

    NSArray *variants = KyoTokVideoVariants([aweme video]);
    NSArray *groups = KyoTokCarouselPhotos(aweme);
    NSMutableArray<NSNumber *> *slides = [NSMutableArray array];
    [groups enumerateObjectsUsingBlock:^(NSArray *urls, NSUInteger index, __unused BOOL *stop) {
        if (urls.count) [slides addObject:@(index)];
    }];
    BOOL carousel = groups.count > 0;
    if ((carousel && !slides.count) || (!carousel && !variants.count)) return NO;

    KyoTokDownloadSheet *sheet = KyoTokMakeDownloadSheet(carousel ? @"Скачать фото" : @"Скачать видео");
    if (carousel) {
        NSInteger current = [aweme photoAlbum] ? [[aweme photoAlbum] currentIndex] : (groups.count == 1 ? 0 : -1);
        if ([slides containsObject:@(current)]) {
            [sheet addAction:KyoTokTr(@"Сохранить текущее фото") subtitle:nil symbol:@"photo" action:^{
                KyoTokChoosePhotos(groups, @[ @(current) ]);
            }];
        }
        [sheet addAction:KyoTokTr(@"Выбрать фото") subtitle:nil symbol:@"rectangle.on.rectangle" action:^{
            KyoTokDownloadSheet *picker = KyoTokMakeDownloadSheet(@"Выбрать фото");
            for (NSNumber *slide in slides) {
                NSString *label = [NSString stringWithFormat:KyoTokTr(@"Фото %lu"), slide.unsignedLongValue + 1];
                [picker addAction:label subtitle:nil symbol:@"photo" action:^{ KyoTokChoosePhotos(groups, @[ slide ]); }];
            }
            [picker presentInHost];
        }];
        if (slides.count == groups.count && slides.count > 1) {
            [sheet addAction:KyoTokTr(@"Сохранить все фото") subtitle:nil symbol:@"photo.stack" action:^{
                KyoTokChoosePhotos(groups, slides);
            }];
        }
    } else {
        for (KyoTokVideoVariant *variant in variants) {
            [sheet addAction:KyoTokVideoVariantTitle(variant) subtitle:KyoTokVideoVariantSubtitle(variant)
                      symbol:@"film" action:^{ KyoTokChooseVideo(variant); }];
        }
    }
    if (KyoTokCanExportPostAudio(aweme)) {
        NSMutableOrderedSet<NSURL *> *audio = [NSMutableOrderedSet orderedSet];
        KyoTokAppendURLs(audio, [[aweme music] playURL]);
        if (!audio.count) KyoTokAppendURLs(audio, [[aweme addedSoundMusicInfo] playURL]);
        NSMutableOrderedSet<NSURL *> *video = [NSMutableOrderedSet orderedSet];
        if (!carousel) {
            for (KyoTokVideoVariant *variant in variants.reverseObjectEnumerator) {
                if (MIN(variant.width, variant.height) > 0) [video unionOrderedSet:variant.urls];
            }
            for (KyoTokVideoVariant *variant in variants) [video unionOrderedSet:variant.urls];
        }
        NSMutableArray<NSURL *> *mp3 = [NSMutableArray array];
        for (NSURL *url in audio) {
            if ([url.pathExtension.lowercaseString isEqualToString:@"mp3"]) [mp3 addObject:url];
        }
        if (mp3.count) {
            [sheet addAction:KyoTokTr(@"Только звук (MP3)") subtitle:nil symbol:@"waveform"
                       action:^{ KyoTokSaveAudio(mp3, nil, YES); }];
        }
        if (audio.count || video.count) {
            [sheet addAction:KyoTokTr(@"Только звук (M4A)") subtitle:nil symbol:@"waveform"
                       action:^{ KyoTokSaveAudio(audio.array, video.array, NO); }];
        }
    }

    // The native channel uses 3 for cancellation. Let its panel unwind before presenting.
    UIViewController *native = KyoTokTopHostViewController();
    BOOL sharePanel = [native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")] ||
        [native isKindOfClass:objc_getClass("TTKShareBasePanelController")];
    if (completion) completion(3, nil);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (native.isBeingDismissed) {
            KyoTokAfterModalDismisses(native, ^{ [sheet presentInHost]; });
        } else if (sharePanel && native == KyoTokTopHostViewController()) {
            if ([native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")]) {
                [(TTKNShareBasePanelViewController *)native dismissAnimated:YES completion:^{ [sheet presentInHost]; }];
            } else if (native.presentingViewController) {
                [native dismissViewControllerAnimated:YES completion:^{ [sheet presentInHost]; }];
            } else {
                [sheet presentInHost];
            }
        } else {
            [sheet presentInHost];
        }
    });
    return YES;
}
