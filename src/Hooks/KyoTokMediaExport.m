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
typedef void (^KyoTokDownloadValidationResult)(NSURL *file, BOOL retry);
typedef void (^KyoTokValidateDownload)(NSURL *location, NSURLResponse *response, KyoTokDownloadValidationResult finish);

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
        KyoTokDownloadValidationResult finish = ^(NSURL *file, BOOL retry) {
            if (file || !retry) completion(file);
            else KyoTokDownloadMedia(urls, index + 1, validate, completion);
        };
        if (error || !location || http.statusCode < 200 || http.statusCode >= 300 ||
            ![response.URL.scheme.lowercaseString isEqualToString:@"https"]) {
            finish(nil, YES);
            return;
        }
        validate(location, response, finish);
    }];
    [task resume];
}

typedef NS_ENUM(NSInteger, KyoTokTrackIssue) {
    KyoTokTrackIssueNone,
    KyoTokTrackIssuePlaylist,
    KyoTokTrackIssueNoAudio,
    KyoTokTrackIssueProtected,
};

static BOOL KyoTokIsPlaylistURL(NSURL *url) {
    NSString *extension = url.pathExtension.lowercaseString;
    return [extension isEqualToString:@"m3u8"] || [extension isEqualToString:@"m3u"] ||
        [extension isEqualToString:@"mpd"];
}

static BOOL KyoTokIsPlaylistDownload(NSURL *file, NSURLResponse *response) {
    NSString *mime = response.MIMEType.lowercaseString;
    if (KyoTokIsPlaylistURL(response.URL) || [mime containsString:@"mpegurl"] ||
        [mime isEqualToString:@"application/dash+xml"]) return YES;

    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:file error:NULL];
    NSData *prefix = [handle readDataUpToLength:10 error:NULL];
    [handle closeFile];
    const uint8_t *bytes = prefix.bytes;
    return (prefix.length >= 7 && memcmp(bytes, "#EXTM3U", 7) == 0) ||
        (prefix.length == 10 && memcmp(bytes, "\xef\xbb\xbf#EXTM3U", 10) == 0);
}

// A raw MPEG Layer III file may start with an ID3v2 tag. Verify consecutive
// frame headers so a container carrying MP3 audio never gets an .mp3 suffix.
static NSUInteger KyoTokMP3FrameSize(const uint8_t *header) {
    if (header[0] != 0xff || (header[1] & 0xe6) != 0xe2) return 0;
    NSUInteger version = (header[1] >> 3) & 3;
    NSUInteger bitrateIndex = header[2] >> 4;
    NSUInteger rateIndex = (header[2] >> 2) & 3;
    if (version == 1 || rateIndex == 3 || bitrateIndex == 0 || bitrateIndex == 15) return 0;
    static const NSUInteger bitrates[2][15] = {
        { 0, 8, 16, 24, 32, 40, 48, 56, 64, 80, 96, 112, 128, 144, 160 },
        { 0, 32, 40, 48, 56, 64, 80, 96, 112, 128, 160, 192, 224, 256, 320 },
    };
    static const NSUInteger rates[] = { 44100, 48000, 32000 };
    NSUInteger rate = rates[rateIndex] / (version == 3 ? 1 : version == 2 ? 2 : 4);
    NSUInteger scale = version == 3 ? 144000 : 72000;
    return scale * bitrates[version == 3][bitrateIndex] / rate + ((header[2] >> 1) & 1);
}

static NSUInteger KyoTokMP3AudioOffset(NSData *prefix) {
    const uint8_t *bytes = prefix.bytes;
    if (prefix.length < 10 || memcmp(bytes, "ID3", 3)) return 0;
    if ((bytes[6] | bytes[7] | bytes[8] | bytes[9]) & 0x80) return NSNotFound;
    NSUInteger tagLength = ((NSUInteger)bytes[6] << 21) | ((NSUInteger)bytes[7] << 14) |
                           ((NSUInteger)bytes[8] << 7) | bytes[9];
    return 10 + tagLength + ((bytes[3] == 4 && (bytes[5] & 0x10)) ? 10 : 0);
}

static BOOL KyoTokHasMP3Frames(NSData *data, NSUInteger offset) {
    if (offset > data.length || data.length - offset < 8) return NO;
    const uint8_t *first = (const uint8_t *)data.bytes + offset;
    NSUInteger length = KyoTokMP3FrameSize(first);
    if (!length || length > data.length - offset - 4) return NO;
    const uint8_t *next = first + length;
    return (first[1] & 0xfe) == (next[1] & 0xfe) && (first[2] & 0x0c) == (next[2] & 0x0c) &&
        KyoTokMP3FrameSize(next) > 0;
}

static BOOL KyoTokInputIsMP3(NSURL *url) {
    NSFileHandle *handle = [NSFileHandle fileHandleForReadingFromURL:url error:NULL];
    NSData *header = [handle readDataUpToLength:10 error:NULL];
    NSUInteger offset = KyoTokMP3AudioOffset(header);
    BOOL valid = offset != NSNotFound && [handle seekToOffset:offset error:NULL] &&
        KyoTokHasMP3Frames([handle readDataUpToLength:2048 error:NULL], 0);
    [handle closeFile];
    return valid;
}

static BOOL KyoTokTrackIsMP3(AVAssetTrack *track) {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    for (id description in track.formatDescriptions) {
        if (CMFormatDescriptionGetMediaSubType((__bridge CMFormatDescriptionRef)description) == kAudioFormatMPEGLayer3) {
            return YES;
        }
    }
#pragma clang diagnostic pop
    return NO;
}

static void KyoTokInspectTracks(AVURLAsset *asset, AVMediaType type, BOOL requireMP3,
                                 void (^completion)(BOOL valid, KyoTokTrackIssue issue)) {
    // AVFoundation's typed async property loader is Swift-only on this SDK.
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    [asset loadValuesAsynchronouslyForKeys:@[ @"hasProtectedContent" ] completionHandler:^{
        NSError *protectionError = nil;
        AVKeyValueStatus protection = [asset statusOfValueForKey:@"hasProtectedContent" error:&protectionError];
        if ((protection == AVKeyValueStatusLoaded && asset.hasProtectedContent) ||
            ([protectionError.domain isEqualToString:AVFoundationErrorDomain] && protectionError.code == AVErrorContentIsProtected)) {
            completion(NO, KyoTokTrackIssueProtected);
            return;
        }
        if (protection != AVKeyValueStatusLoaded) {
            completion(NO, KyoTokTrackIssueNone);
            return;
        }
        [asset loadTracksWithMediaType:type completionHandler:^(NSArray<AVAssetTrack *> *tracks, NSError *error) {
            if ([error.domain isEqualToString:AVFoundationErrorDomain] && error.code == AVErrorContentIsProtected) {
                completion(NO, KyoTokTrackIssueProtected);
                return;
            }
            BOOL valid = !error && tracks.count > 0;
            if (requireMP3) valid = valid && tracks.count == 1 && KyoTokTrackIsMP3(tracks.firstObject);
            completion(valid, !error && !tracks.count && [type isEqualToString:AVMediaTypeAudio]
                ? KyoTokTrackIssueNoAudio : KyoTokTrackIssueNone);
        }];
    }];
#pragma clang diagnostic pop
}

static void KyoTokExportM4A(AVURLAsset *asset, NSURL *directory, void (^completion)(NSURL *, KyoTokTrackIssue)) {
    AVAssetExportSession *exporter = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetAppleM4A];
    if (![exporter.supportedFileTypes containsObject:AVFileTypeAppleM4A]) {
        completion(nil, KyoTokTrackIssueNone);
        return;
    }
    NSURL *output = [directory URLByAppendingPathComponent:KyoTokTr(@"KyoTok Звук.m4a")];
    exporter.outputURL = output;
    exporter.outputFileType = AVFileTypeAppleM4A;
    [exporter exportAsynchronouslyWithCompletionHandler:^{
        if (exporter.status == AVAssetExportSessionStatusCompleted) completion(output, KyoTokTrackIssueNone);
        else {
            [NSFileManager.defaultManager removeItemAtURL:output error:NULL];
            NSError *error = exporter.error;
            completion(nil, [error.domain isEqualToString:AVFoundationErrorDomain] && error.code == AVErrorContentIsProtected
                ? KyoTokTrackIssueProtected : KyoTokTrackIssueNone);
        }
    }];
}

static void KyoTokDownloadTrack(NSArray<NSURL *> *urls, NSURL *directory, AVMediaType type,
                                BOOL videoContainer, BOOL requireMP3, BOOL exportM4A,
                                void (^reportIssue)(KyoTokTrackIssue), KyoTokMediaFileCompletion completion) {
    if (!directory) {
        completion(nil);
        return;
    }
    KyoTokDownloadMedia(urls, 0, ^(NSURL *location, NSURLResponse *response, KyoTokDownloadValidationResult finish) {
        if (KyoTokIsPlaylistDownload(location, response)) {
            if (reportIssue) reportIssue(KyoTokTrackIssuePlaylist);
            finish(nil, YES);
            return;
        }
        BOOL mp3 = !videoContainer && KyoTokInputIsMP3(location);
        if (requireMP3 && !mp3) {
            finish(nil, YES);
            return;
        }
        NSString *name = videoContainer ? KyoTokL(@"KyoTok Видео.mp4", @"KyoTok Video.mp4")
            : (requireMP3 ? KyoTokTr(@"KyoTok Звук.mp3") : (mp3 ? @"input.mp3" : @"input.m4a"));
        NSURL *input = [directory URLByAppendingPathComponent:name];
        if (![NSFileManager.defaultManager moveItemAtURL:location toURL:input error:NULL]) {
            finish(nil, YES);
            return;
        }
        AVURLAsset *asset = [AVURLAsset URLAssetWithURL:input options:nil];
        KyoTokInspectTracks(asset, type, requireMP3, ^(BOOL valid, KyoTokTrackIssue issue) {
            if (!valid) {
                [NSFileManager.defaultManager removeItemAtURL:input error:NULL];
                if (reportIssue) reportIssue(issue);
                finish(nil, issue != KyoTokTrackIssueProtected);
            } else if (exportM4A) {
                KyoTokExportM4A(asset, directory, ^(NSURL *file, KyoTokTrackIssue exportIssue) {
                    [NSFileManager.defaultManager removeItemAtURL:input error:NULL];
                    if (reportIssue) reportIssue(exportIssue);
                    finish(file, exportIssue != KyoTokTrackIssueProtected);
                });
            } else {
                finish(input, NO);
            }
        });
    }, completion);
}

static void KyoTokSaveAudio(NSArray<NSURL *> *audio, NSArray<NSURL *> *video, BOOL mp3) {
    [KyoTokGlassPanel showToast:KyoTokTr(@"Подготовка звука…")];
    NSURL *directory = KyoTokMakeMediaDirectory();
    __block KyoTokTrackIssue lastIssue = KyoTokTrackIssueNone;
    void (^reportIssue)(KyoTokTrackIssue) = ^(KyoTokTrackIssue issue) {
        lastIssue = MAX(lastIssue, issue);
    };
    KyoTokMediaFileCompletion finish = ^(NSURL *file) {
        if (file) {
            KyoTokFinishMediaExport(@[ file ], directory, 0);
            return;
        }
        KyoTokRemoveMediaFiles(directory);
        NSString *message = @"Не удалось экспортировать звук";
        if (lastIssue == KyoTokTrackIssueProtected) message = @"Звуковая дорожка защищена";
        else if (lastIssue == KyoTokTrackIssueNoAudio) message = @"В файле нет звуковой дорожки";
        else if (lastIssue == KyoTokTrackIssuePlaylist) message = @"Потоковое аудио недоступно для скачивания";
        [KyoTokGlassPanel showToast:KyoTokTr(message)];
    };
    KyoTokDownloadTrack(audio, directory, AVMediaTypeAudio, NO, mp3, !mp3, reportIssue, ^(NSURL *file) {
        if (file || mp3 || lastIssue == KyoTokTrackIssueProtected) finish(file);
        else KyoTokDownloadTrack(video, directory, AVMediaTypeAudio, YES, NO, YES, reportIssue, finish);
    });
}

static void KyoTokDownloadPhoto(NSArray<NSURL *> *urls, NSUInteger slide, NSURL *directory, BOOL toPhotos,
                                KyoTokMediaFileCompletion completion) {
    KyoTokDownloadMedia(urls, 0, ^(NSURL *location, __unused NSURLResponse *response, KyoTokDownloadValidationResult finish) {
        CGImageSourceRef image = CGImageSourceCreateWithURL((__bridge CFURLRef)location, NULL);
        if (!image) {
            finish(nil, YES);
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
        finish(result, YES);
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
@property (nonatomic, weak) UIStackView *stack;
@property (nonatomic) CGFloat rowHeight;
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
    self.rows.lastObject.separatorView.hidden = NO;
    row.separatorView.hidden = YES;
    CGFloat height = row.subtitleLabel ? 56.0 : 55.0;
    [row.heightAnchor constraintEqualToConstant:height].active = YES;
    self.rowHeight += height;
    [self.rows addObject:row];
    if (self.stack) {
        [self.stack addArrangedSubview:row];
        self.bodyHeightConstraint.constant = MIN(self.rowHeight, 350.0);
    }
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

    UIScrollView *scroll = [UIScrollView new];
    scroll.contentInsetAdjustmentBehavior = UIScrollViewContentInsetAdjustmentNever;
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:self.rows];
    self.stack = stack;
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

    [self setupShellInView:host fromSource:nil title:self.heading trailingText:nil trailingOut:NULL
                 footerBtn:KyoTokTr(@"Закрыть") footerTint:UIColor.labelColor
                bodyHeight:MIN(self.rowHeight, 350.0) content:scroll];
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
        KyoTokDownloadTrack(variant.urls.array, directory, AVMediaTypeVideo, YES, NO, NO, nil, ^(NSURL *file) {
            KyoTokFinishMediaExport(file ? @[ file ] : @[], directory, toPhotos ? PHAssetResourceTypeVideo : 0);
        });
    });
}

static void KyoTokAddM4AAction(KyoTokDownloadSheet *sheet, NSArray<NSURL *> *audio, NSArray<NSURL *> *video,
                              NSString *unavailableMessage) {
    [sheet addAction:KyoTokTr(@"Скачать звук · M4A") subtitle:nil symbol:@"waveform" action:^{
        if (unavailableMessage) [KyoTokGlassPanel showToast:KyoTokTr(unavailableMessage)];
        else KyoTokSaveAudio(audio, video, NO);
    }];
}

@interface KyoTokAudioPrefixRequest : NSObject <NSURLSessionDataDelegate>
@property (nonatomic) NSUInteger offset;
@property (nonatomic, strong) NSMutableData *bytes;
@property (nonatomic, copy) void (^completion)(NSData *data);
@end

@implementation KyoTokAudioPrefixRequest

- (void)URLSession:(__unused NSURLSession *)session dataTask:(__unused NSURLSessionDataTask *)task
didReceiveResponse:(NSURLResponse *)response completionHandler:(void (^)(NSURLSessionResponseDisposition))reply {
    NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
    BOOL valid = [http.URL.scheme.lowercaseString isEqualToString:@"https"] && !KyoTokIsPlaylistURL(http.URL) &&
        (http.statusCode == 206 || (http.statusCode == 200 && self.offset == 0));
    if (valid && http.statusCode == 206) {
        NSString *contentRange = [http valueForHTTPHeaderField:@"Content-Range"];
        NSString *start = [NSString stringWithFormat:@"bytes %lu-", (unsigned long)self.offset];
        valid = [contentRange hasPrefix:start];
    }
    reply(valid ? NSURLSessionResponseAllow : NSURLSessionResponseCancel);
}

- (void)URLSession:(__unused NSURLSession *)session dataTask:(NSURLSessionDataTask *)task didReceiveData:(NSData *)data {
    NSUInteger count = MIN(data.length, 2048 - self.bytes.length);
    [self.bytes appendBytes:data.bytes length:count];
    if (self.bytes.length == 2048) [task cancel];
}

- (void)URLSession:(NSURLSession *)session task:(__unused NSURLSessionTask *)task didCompleteWithError:(__unused NSError *)error {
    self.completion(self.bytes.length >= 8 ? self.bytes : nil);
    [session finishTasksAndInvalidate];
}

@end

static void KyoTokReadAudioPrefix(NSURL *url, NSUInteger offset, void (^completion)(NSData *)) {
    KyoTokAudioPrefixRequest *delegate = [KyoTokAudioPrefixRequest new];
    delegate.offset = offset;
    delegate.bytes = [NSMutableData data];
    delegate.completion = completion;
    NSURLSessionConfiguration *configuration = NSURLSessionConfiguration.ephemeralSessionConfiguration;
    configuration.HTTPShouldSetCookies = NO;
    configuration.timeoutIntervalForResource = 3.0;
    NSURLSession *session = [NSURLSession sessionWithConfiguration:configuration delegate:delegate delegateQueue:nil];
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    [request setValue:[NSString stringWithFormat:@"bytes=%lu-%lu", (unsigned long)offset, (unsigned long)(offset + 2047)]
   forHTTPHeaderField:@"Range"];
    [[session dataTaskWithRequest:request] resume];
}

static void KyoTokProbeMP3Container(NSURL *url, void (^completion)(BOOL)) {
    KyoTokReadAudioPrefix(url, 0, ^(NSData *data) {
        NSUInteger offset = KyoTokMP3AudioOffset(data);
        if (offset == NSNotFound || !data.length) {
            completion(NO);
        } else if (offset > 0 && data.length - MIN(offset, data.length) < 1450) {
            KyoTokReadAudioPrefix(url, offset, ^(NSData *audio) { completion(KyoTokHasMP3Frames(audio, 0)); });
        } else {
            completion(KyoTokHasMP3Frames(data, offset));
        }
    });
}

static void KyoTokProbeMP3(KyoTokDownloadSheet *sheet, NSArray<NSURL *> *urls, NSUInteger index) {
    if (!sheet.window || sheet.dismissing || index >= urls.count) return;
    NSURL *url = urls[index];
    if (KyoTokIsPlaylistURL(url)) {
        KyoTokProbeMP3(sheet, urls, index + 1);
        return;
    }
    __weak KyoTokDownloadSheet *weakSheet = sheet;
    void (^finish)(BOOL, KyoTokTrackIssue) = ^(BOOL isMP3, KyoTokTrackIssue issue) {
        dispatch_async(dispatch_get_main_queue(), ^{
            KyoTokDownloadSheet *openSheet = weakSheet;
            if (!openSheet.window || openSheet.dismissing) return;
            if (isMP3) {
                [openSheet addAction:KyoTokTr(@"Скачать звук · MP3") subtitle:nil symbol:@"waveform"
                              action:^{ KyoTokSaveAudio(@[ url ], nil, YES); }];
            } else if (issue != KyoTokTrackIssueProtected) {
                KyoTokProbeMP3(openSheet, urls, index + 1);
            }
        });
    };
    KyoTokProbeMP3Container(url, ^(BOOL isMP3) {
        if (!isMP3) {
            finish(NO, KyoTokTrackIssueNone);
            return;
        }
        dispatch_async(dispatch_get_main_queue(), ^{
            if (!weakSheet.window || weakSheet.dismissing) return;
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
            KyoTokInspectTracks(asset, AVMediaTypeAudio, YES, finish);
        });
    });
}

static void KyoTokPresentDownloadSheet(KyoTokDownloadSheet *sheet, NSArray<NSURL *> *audio) {
    [sheet presentInHost];
    if (audio.count) KyoTokProbeMP3(sheet, audio, 0);
}

void KyoTokPresentMusicDownload(AWEMusicModel *music) {
    if (![KyoTokSettings boolForKey:@"media_export"]) return;
    if ([music preventDownload]) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Звуковая дорожка защищена")];
        return;
    }

    NSMutableOrderedSet<NSURL *> *audio = [NSMutableOrderedSet orderedSet];
    KyoTokAppendURLs(audio, [music playURL]);
    if (!audio.count) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Нет ссылки на звук")];
        return;
    }

    KyoTokDownloadSheet *sheet = KyoTokMakeDownloadSheet(@"Скачать звук");
    KyoTokAddM4AAction(sheet, audio.array, nil, nil);
    KyoTokPresentDownloadSheet(sheet, audio.array);
}

static NSArray<NSURL *> *KyoTokAddPostAudioActions(KyoTokDownloadSheet *sheet, AWEAwemeModel *aweme,
                                                   NSArray<KyoTokVideoVariant *> *variants) {
    AWEMusicModel *music = [aweme music];
    AWEMusicModel *added = [aweme addedSoundMusicInfo];
    if ([aweme musicIsMutedDueToCopyrightViolation] || [music preventDownload] || [added preventDownload]) {
        if (sheet.rows.count) KyoTokAddM4AAction(sheet, nil, nil, @"Звуковая дорожка защищена");
        return @[];
    }

    NSMutableOrderedSet<NSURL *> *audio = [NSMutableOrderedSet orderedSet];
    KyoTokAppendURLs(audio, [music playURL]);
    KyoTokAppendURLs(audio, [added playURL]);

    NSMutableOrderedSet<NSURL *> *video = [NSMutableOrderedSet orderedSet];
    // Try the lightest encode with dimensions first, then the remaining fallback URLs.
    for (KyoTokVideoVariant *variant in variants.reverseObjectEnumerator) {
        if (MIN(variant.width, variant.height) > 0) [video unionOrderedSet:variant.urls];
    }
    for (KyoTokVideoVariant *variant in variants) [video unionOrderedSet:variant.urls];

    if (audio.count || video.count) KyoTokAddM4AAction(sheet, audio.array, video.array, nil);
    else if (sheet.rows.count) KyoTokAddM4AAction(sheet, nil, nil, @"Нет ссылки на звук");
    return audio.array;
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
    KyoTokDownloadSheet *sheet = KyoTokMakeDownloadSheet(carousel ? @"Скачать фото" : @"Скачать видео");
    if (carousel && slides.count) {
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
    NSArray<NSURL *> *mp3Candidates = KyoTokAddPostAudioActions(sheet, aweme, variants);
    if (!sheet.rows.count) return NO;

    // The native channel uses 3 for cancellation. Let its panel unwind before presenting.
    UIViewController *native = KyoTokTopHostViewController();
    BOOL sharePanel = [native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")] ||
        [native isKindOfClass:objc_getClass("TTKShareBasePanelController")];
    if (completion) completion(3, nil);
    dispatch_block_t present = ^{
        KyoTokPresentDownloadSheet(sheet, mp3Candidates);
    };
    dispatch_async(dispatch_get_main_queue(), ^{
        if (native.isBeingDismissed) {
            KyoTokAfterModalDismisses(native, present);
        } else if (sharePanel && native == KyoTokTopHostViewController()) {
            if ([native isKindOfClass:objc_getClass("TTKNShareBasePanelViewController")]) {
                [(TTKNShareBasePanelViewController *)native dismissAnimated:YES completion:present];
            } else if (native.presentingViewController) {
                [native dismissViewControllerAnimated:YES completion:present];
            } else {
                present();
            }
        } else {
            present();
        }
    });
    return YES;
}
