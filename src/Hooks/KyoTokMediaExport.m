#import "KyoTokMediaExport.h"
#import "KyoTokHooksPrivate.h"
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>
#import <Photos/Photos.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

static NSURL *KyoTokMakeMediaDirectory(void) {
    NSURL *directory = [[NSURL fileURLWithPath:NSTemporaryDirectory() isDirectory:YES] URLByAppendingPathComponent:NSUUID.UUID.UUIDString isDirectory:YES];
    return [NSFileManager.defaultManager createDirectoryAtURL:directory
                                 withIntermediateDirectories:YES attributes:nil error:NULL] ? directory : nil;
}

static void KyoTokFinishMediaExport(NSURL *file, NSURL *directory, UIViewController *preferredPresenter, UIView *source) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presenter = preferredPresenter ?: KyoTokTopHostViewController();
        if (!file || !presenter.viewIfLoaded.window || presenter.presentedViewController) {
            if (directory) [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];
            [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
            return;
        }
        UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[ file ] applicationActivities:nil];
        KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, source);
        sheet.completionWithItemsHandler = ^(__unused UIActivityType activity, __unused BOOL completed,
                                             __unused NSArray *items, NSError *error) {
            [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];
            if (error) [KyoTokGlassPanel showToast:KyoTokTr(@"Не удалось экспортировать файл")];
        };
        [presenter presentViewController:sheet animated:YES completion:nil];
    });
}

void KyoTokPresentLocalAudioPicker(UIViewController *presenter, UIView *source) {
    __weak UIViewController *weakPresenter = presenter;
    __weak UIView *weakSource = source;
    KyoTokPickFile(presenter, @[ UTTypeAudio, UTTypeMovie ], ^(NSURL *input) {
        [KyoTokGlassPanel showToast:KyoTokTr(@"Подготовка звука…")];
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSURL *directory = KyoTokMakeMediaDirectory();
            if (!directory) {
                KyoTokFinishMediaExport(nil, nil, weakPresenter, weakSource);
                return;
            }
            BOOL scoped = [input startAccessingSecurityScopedResource];
            NSString *extension = input.pathExtension.lowercaseString;
            BOOL passthrough = [extension isEqualToString:@"mp3"] || [extension isEqualToString:@"m4a"];
            NSURL *output = [directory URLByAppendingPathComponent:passthrough ? [@"KyoTok Audio" stringByAppendingPathExtension:extension]
                                                                              : @"KyoTok Audio.m4a"];
            AVURLAsset *asset = [AVURLAsset URLAssetWithURL:input options:nil];
            [asset loadTracksWithMediaType:AVMediaTypeAudio completionHandler:^(NSArray<AVAssetTrack *> *tracks, __unused NSError *error) {
                if (!tracks.count || passthrough) {
                    BOOL copied = tracks.count && [NSFileManager.defaultManager copyItemAtURL:input toURL:output error:NULL];
                    if (scoped) [input stopAccessingSecurityScopedResource];
                    KyoTokFinishMediaExport(copied ? output : nil, directory, weakPresenter, weakSource);
                    return;
                }
                AVAssetExportSession *exporter = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetAppleM4A];
                if (!exporter) {
                    if (scoped) [input stopAccessingSecurityScopedResource];
                    KyoTokFinishMediaExport(nil, directory, weakPresenter, weakSource);
                    return;
                }
                exporter.outputURL = output;
                exporter.outputFileType = AVFileTypeAppleM4A;
                [exporter exportAsynchronouslyWithCompletionHandler:^{
                    if (scoped) [input stopAccessingSecurityScopedResource];
                    KyoTokFinishMediaExport(exporter.status == AVAssetExportSessionStatusCompleted ? output : nil,
                                            directory, weakPresenter, weakSource);
                }];
            }];
        });
    });
}

static void KyoTokAppendPhotoURLs(NSMutableOrderedSet<NSURL *> *urls, AWEURLModel *model) {
    NSArray *origin = [model respondsToSelector:@selector(originURLList)] ? [model originURLList] : nil;
    NSArray *fallback = [model respondsToSelector:@selector(URLList)] ? [model URLList] : nil;
    for (id list in @[ origin ?: @[], fallback ?: @[] ]) {
        if (![list isKindOfClass:NSArray.class]) continue;
        for (id value in list) {
            NSURL *url = [value isKindOfClass:NSString.class] ? [NSURL URLWithString:value] : nil;
            if (url.host.length && [url.scheme.lowercaseString isEqualToString:@"https"]) [urls addObject:url];
        }
    }
}

static NSArray<NSArray<NSURL *> *> *KyoTokCarouselPhotos(AWEAwemeModel *aweme) {
    AWEPhotoAlbumModel *album = [aweme photoAlbum];
    NSMutableArray *groups = [NSMutableArray array];
    NSArray *photos = [album respondsToSelector:@selector(photos)] ? [album photos] : nil;
    if ([photos isKindOfClass:NSArray.class]) {
        for (AWEPhotoAlbumPhoto *photo in photos) {
            NSMutableOrderedSet *urls = [NSMutableOrderedSet orderedSet];
            if ([photo respondsToSelector:@selector(originPhotoURL)]) KyoTokAppendPhotoURLs(urls, [photo originPhotoURL]);
            [groups addObject:urls.array];
        }
    }
    if (!groups.count) {
        NSArray *images = [aweme images];
        if ([images isKindOfClass:NSArray.class]) {
            for (AWEImageInfo *image in images) {
                NSMutableOrderedSet *urls = [NSMutableOrderedSet orderedSet];
                if ([image respondsToSelector:@selector(large)]) KyoTokAppendPhotoURLs(urls, [image large]);
                [groups addObject:urls.array];
            }
        }
    }
    return groups;
}

static void KyoTokDownloadPhoto(NSArray<NSURL *> *urls, NSUInteger candidate, NSUInteger slide, NSURL *directory,
                               void (^completion)(NSURL *file)) {
    if (candidate == urls.count || !directory) {
        completion(nil);
        return;
    }
    NSURLSessionDownloadTask *task = [NSURLSession.sharedSession downloadTaskWithURL:urls[candidate]
                                                                 completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:NSHTTPURLResponse.class] ? (NSHTTPURLResponse *)response : nil;
        if (!error && location && http.statusCode >= 200 && http.statusCode < 300 &&
            [response.URL.scheme.lowercaseString isEqualToString:@"https"]) {
            CGImageSourceRef image = CGImageSourceCreateWithURL((__bridge CFURLRef)location, NULL);
            if (image) {
                CFStringRef identifier = CGImageSourceGetType(image);
                UTType *type = identifier ? [UTType typeWithIdentifier:(__bridge NSString *)identifier] : nil;
                NSString *extension = [type conformsToType:UTTypeImage] && CGImageSourceGetStatus(image) == kCGImageStatusComplete &&
                                      CGImageSourceGetCount(image) > 0
                    ? type.preferredFilenameExtension : nil;
                CFRelease(image);
                if (extension.length) {
                    NSString *name = [[NSString stringWithFormat:@"KyoTok Slide %lu", (unsigned long)(slide + 1)]
                                      stringByAppendingPathExtension:extension];
                    NSURL *file = [directory URLByAppendingPathComponent:name];
                    if ([NSFileManager.defaultManager moveItemAtURL:location toURL:file error:NULL]) {
                        completion(file);
                        return;
                    }
                }
            }
        }
        KyoTokDownloadPhoto(urls, candidate + 1, slide, directory, completion);
    }];
    [task resume];
}

static NSURL *KyoTokPhotoLibraryFile(NSURL *file, NSURL *directory) {
    UTType *type = [UTType typeWithFilenameExtension:file.pathExtension];
    if ([type conformsToType:UTTypeJPEG] || [type conformsToType:UTTypePNG] ||
        [type conformsToType:UTTypeHEIC] || [type conformsToType:UTTypeGIF]) return file;
    NSURL *png = [directory URLByAppendingPathComponent:@"Photo.png"];
    CGImageSourceRef input = CGImageSourceCreateWithURL((__bridge CFURLRef)file, NULL);
    if (!input) return nil;
    CGImageDestinationRef output = CGImageDestinationCreateWithURL((__bridge CFURLRef)png,
                                                                      (__bridge CFStringRef)UTTypePNG.identifier, 1, NULL);
    BOOL converted = NO;
    if (output) {
        CGImageDestinationAddImageFromSource(output, input, 0, NULL);
        converted = CGImageDestinationFinalize(output);
        CFRelease(output);
    }
    CFRelease(input);
    return converted ? png : nil;
}

static void KyoTokSaveCarouselPhoto(NSArray<NSURL *> *urls, NSUInteger slide, BOOL toPhotos, UIView *source) {
    [KyoTokGlassPanel showToast:KyoTokTr(@"Скачивание фото…")];
    NSURL *directory = KyoTokMakeMediaDirectory();
    KyoTokDownloadPhoto(urls, 0, slide, directory, ^(NSURL *file) {
        if (!file || !toPhotos) {
            KyoTokFinishMediaExport(file, directory, nil, source);
            return;
        }
        NSURL *photo = KyoTokPhotoLibraryFile(file, directory);
        void (^finish)(BOOL) = ^(BOOL success) {
            [NSFileManager.defaultManager removeItemAtURL:directory error:NULL];
            [KyoTokGlassPanel showToast:KyoTokTr(success ? @"Фото сохранено" : @"Не удалось сохранить фото")];
        };
        if (!photo) {
            finish(NO);
            return;
        }
        [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
            if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
                finish(NO);
                return;
            }
            [PHPhotoLibrary.sharedPhotoLibrary performChanges:^{
                [PHAssetCreationRequest.creationRequestForAsset addResourceWithType:PHAssetResourceTypePhoto fileURL:photo options:nil];
            } completionHandler:^(BOOL success, __unused NSError *error) { finish(success); }];
        }];
    });
}

static void KyoTokChoosePhotoDestination(NSArray<NSURL *> *urls, NSUInteger slide, UIView *source) {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *presenter = KyoTokTopHostViewController();
        UIAlertController *sheet = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Сохранить фото")
                                                                         message:nil preferredStyle:UIAlertControllerStyleActionSheet];
        __weak UIAlertController *weakSheet = sheet;
        [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Поделиться или сохранить в Файлы")
                                                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            KyoTokAfterModalDismisses(weakSheet, ^{ KyoTokSaveCarouselPhoto(urls, slide, NO, source); });
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Сохранить в Фото")
                                                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            KyoTokAfterModalDismisses(weakSheet, ^{ KyoTokSaveCarouselPhoto(urls, slide, YES, source); });
        }]];
        [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
        KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, source);
        [presenter presentViewController:sheet animated:YES completion:nil];
    });
}

void KyoTokPresentMediaExportMenuForAweme(AWEAwemeModel *aweme, UIView *source) {
    UIViewController *presenter = KyoTokTopHostViewController();
    if (!presenter.viewIfLoaded.window || [presenter isKindOfClass:UIAlertController.class]) return;
    NSArray<NSArray<NSURL *> *> *groups = KyoTokCarouselPhotos(aweme);
    AWEPhotoAlbumModel *album = [aweme photoAlbum];
    NSInteger current = [album respondsToSelector:@selector(currentIndex)] ? [album currentIndex] : -1;
    UIAlertController *sheet = [UIAlertController alertControllerWithTitle:KyoTokTr(@"Экспорт медиа")
                                                                     message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    __weak UIAlertController *weakSheet = sheet;
    __weak UIViewController *weakPresenter = presenter;
    [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Экспорт звука из Файлов")
                                            style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
        KyoTokAfterModalDismisses(weakSheet, ^{ KyoTokPresentLocalAudioPicker(weakPresenter, source); });
    }]];
    [groups enumerateObjectsUsingBlock:^(NSArray<NSURL *> *urls, NSUInteger slide, __unused BOOL *stop) {
        if (!urls.count) return;
        NSString *format = KyoTokTr(slide == (NSUInteger)current ? @"Фото %lu (текущее)" : @"Фото %lu");
        [sheet addAction:[UIAlertAction actionWithTitle:[NSString stringWithFormat:format, (unsigned long)(slide + 1)]
                                                style:UIAlertActionStyleDefault handler:^(__unused UIAlertAction *action) {
            KyoTokAfterModalDismisses(weakSheet, ^{ KyoTokChoosePhotoDestination(urls, slide, source); });
        }]];
    }];
    [sheet addAction:[UIAlertAction actionWithTitle:KyoTokTr(@"Отмена") style:UIAlertActionStyleCancel handler:nil]];
    KyoTokAnchorPopover(sheet.popoverPresentationController, presenter, source);
    [presenter presentViewController:sheet animated:YES completion:nil];
}
