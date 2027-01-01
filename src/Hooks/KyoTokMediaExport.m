#import "KyoTokMediaExport.h"
#import "KyoTokHooksPrivate.h"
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
@property (nonatomic, copy) NSString *gear;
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
    return variant;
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
            variant.gear = [model gearName];
            variant.fileID = [model fileID];
            KyoTokAddVideoVariant(variants, variant);
        }
    }

    NSInteger width = [video width].integerValue;
    NSInteger height = [video height].integerValue;
    // The download URL can be a different encode. Keep its CDN fallbacks together.
    KyoTokVideoVariant *download = KyoTokMakeVariant([video downloadNoWatermarkURL], width, height);
    KyoTokAppendURLs(download.urls, [video h264DownloadURL]);
    KyoTokAppendURLs(download.urls, [video downloadURL]);
    download.gear = KyoTokTr(@"Версия для скачивания");
    KyoTokAddVideoVariant(variants, download);

    KyoTokVideoVariant *original = KyoTokMakeVariant([video h264URL], width, height);
    KyoTokAppendURLs(original.urls, [video playURL]);
    KyoTokAddVideoVariant(variants, original);
    [variants sortUsingComparator:^NSComparisonResult(KyoTokVideoVariant *a, KyoTokVideoVariant *b) {
        NSInteger sizeA = MIN(a.width, a.height);
        NSInteger sizeB = MIN(b.width, b.height);
        if (sizeA != sizeB) return sizeA > sizeB ? NSOrderedAscending : NSOrderedDescending;
        if (a.bitrate != b.bitrate) return a.bitrate > b.bitrate ? NSOrderedAscending : NSOrderedDescending;
        return [(a.gear ?: @"") localizedStandardCompare:(b.gear ?: @"")];
    }];
    return variants;
}

static NSString *KyoTokVideoVariantTitle(KyoTokVideoVariant *variant) {
    NSMutableArray *parts = [NSMutableArray array];
    if (variant.width > 0 && variant.height > 0) {
        [parts addObject:[NSString stringWithFormat:@"%ld × %ld", (long)variant.width, (long)variant.height]];
    }
    if (variant.bitrate > 0) {
        [parts addObject:[NSString stringWithFormat:KyoTokTr(@"%ld кбит/с"), (long)(variant.bitrate / 1000)]];
    }
    if (variant.gear.length) [parts addObject:variant.gear];
    return parts.count ? [parts componentsJoinedByString:@" · "] : KyoTokTr(@"Исходное качество");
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
        sheet.completionWithItemsHandler = ^(__unused UIActivityType activity, __unused BOOL completed,
                                             __unused NSArray *items, NSError *error) {
            KyoTokRemoveMediaFiles(directory);
            if (error) [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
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
                                BOOL videoContainer, KyoTokMediaFileCompletion completion) {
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
        NSString *name = videoContainer ? @"KyoTok Video.mp4" : (mp3 ? @"KyoTok Audio.mp3" : @"KyoTok Input.m4a");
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
#pragma clang diagnostic pop
            if (error || !tracks.count || protectedContent) {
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
    NSURL *output = [directory URLByAppendingPathComponent:@"KyoTok Audio.m4a"];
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

static void KyoTokSaveAudio(NSArray<NSURL *> *audio, NSArray<NSURL *> *video) {
    [KyoTokGlassPanel showToast:KyoTokTr(@"Подготовка звука…")];
    NSURL *directory = KyoTokMakeMediaDirectory();
    KyoTokMediaFileCompletion finish = ^(NSURL *file) {
        KyoTokFinishMediaExport(file ? @[ file ] : @[], directory, 0);
    };
    void (^fallback)(void) = ^{
        // Fetch a regular downloadable video and read its unprotected audio track.
        KyoTokDownloadTrack(video, directory, AVMediaTypeAudio, YES, ^(NSURL *input) {
            if (input) KyoTokExportM4A(input, directory, finish);
            else finish(nil);
        });
    };
    KyoTokDownloadTrack(audio, directory, AVMediaTypeAudio, NO, ^(NSURL *file) {
        if (!file) fallback();
        else if ([file.pathExtension isEqualToString:@"mp3"]) finish(file);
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
            NSString *name = [NSString stringWithFormat:@"KyoTok Photo %lu", (unsigned long)(slide + 1)];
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

static UIAlertController *KyoTokDownloadSheet(NSString *title) {
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:KyoTokTr(title)
        message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    return sheet;
}

static void KyoTokPresentDownloadSheet(UIAlertController *sheet) {
    UIViewController *presenter = KyoTokTopHostViewController();
    if (!presenter.viewIfLoaded.window || presenter.presentedViewController ||
        [presenter isKindOfClass:UIAlertController.class]) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось открыть меню скачивания")];
        return;
    }
    KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, nil);
    [presenter presentViewController:sheet animated:YES completion:nil];
}

static void KyoTokAddDownloadAction(UIAlertController *sheet, NSString *title, dispatch_block_t action) {
    __weak UIAlertController *weakSheet = sheet;
    [sheet addAction:[UIAlertAction actionWithTitle:title style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *item) {
        KyoTokAfterModalDismisses(weakSheet, action);
    }]];
}

static void KyoTokChooseDestination(void (^save)(BOOL toPhotos)) {
    UIAlertController *sheet = KyoTokDownloadSheet(@"Куда сохранить?");
    KyoTokAddDownloadAction(sheet, KyoTokTr(@"Сохранить в Фото"), ^{ save(YES); });
    KyoTokAddDownloadAction(sheet, KyoTokTr(@"Поделиться или сохранить в Файлы"), ^{ save(NO); });
    KyoTokPresentDownloadSheet(sheet);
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
        KyoTokDownloadTrack(variant.urls.array, directory, AVMediaTypeVideo, YES, ^(NSURL *file) {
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

    UIAlertController *sheet = KyoTokDownloadSheet(@"Меню скачивания");
    if (carousel) {
        NSInteger current = [aweme photoAlbum] ? [[aweme photoAlbum] currentIndex] : (groups.count == 1 ? 0 : -1);
        if ([slides containsObject:@(current)]) {
            KyoTokAddDownloadAction(sheet, KyoTokTr(@"Сохранить текущее фото"), ^{ KyoTokChoosePhotos(groups, @[ @(current) ]); });
        }
        KyoTokAddDownloadAction(sheet, KyoTokTr(@"Выбрать фото"), ^{
            UIAlertController *picker = KyoTokDownloadSheet(@"Выбрать фото");
            for (NSNumber *slide in slides) {
                NSString *label = [NSString stringWithFormat:KyoTokTr(@"Фото %lu"), slide.unsignedLongValue + 1];
                KyoTokAddDownloadAction(picker, label, ^{ KyoTokChoosePhotos(groups, @[ slide ]); });
            }
            KyoTokPresentDownloadSheet(picker);
        });
        if (slides.count == groups.count && slides.count > 1) {
            KyoTokAddDownloadAction(sheet, KyoTokTr(@"Сохранить все фото"), ^{ KyoTokChoosePhotos(groups, slides); });
        }
    } else {
        for (KyoTokVideoVariant *variant in variants) {
            KyoTokAddDownloadAction(sheet, KyoTokVideoVariantTitle(variant), ^{ KyoTokChooseVideo(variant); });
        }
    }
    if (KyoTokCanExportPostAudio(aweme)) {
        NSMutableOrderedSet *audio = [NSMutableOrderedSet orderedSet];
        KyoTokAppendURLs(audio, [[aweme music] playURL]);
        if (!audio.count) KyoTokAppendURLs(audio, [[aweme addedSoundMusicInfo] playURL]);
        NSMutableOrderedSet *video = [NSMutableOrderedSet orderedSet];
        for (KyoTokVideoVariant *variant in variants) [video unionOrderedSet:variant.urls];
        if (audio.count || video.count) {
            KyoTokAddDownloadAction(sheet, KyoTokTr(@"Скачать только звук"), ^{ KyoTokSaveAudio(audio.array, video.array); });
        }
    }

    // The native channel uses 3 for cancellation. Let its panel unwind before presenting.
    UIViewController *native = KyoTokTopHostViewController();
    BOOL sharePanel = [native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")] ||
        [native isKindOfClass:objc_getClass("TTKShareBasePanelController")];
    if (completion) completion(3, nil);
    dispatch_async(dispatch_get_main_queue(), ^{
        if (native.isBeingDismissed) {
            KyoTokAfterModalDismisses(native, ^{ KyoTokPresentDownloadSheet(sheet); });
        } else if (sharePanel && native == KyoTokTopHostViewController()) {
            if ([native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")]) {
                [(TTKNShareBasePanelViewController *)native dismissAnimated:YES completion:^{ KyoTokPresentDownloadSheet(sheet); }];
            } else if (native.presentingViewController) {
                [native dismissViewControllerAnimated:YES completion:^{ KyoTokPresentDownloadSheet(sheet); }];
            } else {
                KyoTokPresentDownloadSheet(sheet);
            }
        } else {
            KyoTokPresentDownloadSheet(sheet);
        }
    });
    return YES;
}
