%config(generator=internal);
#import "KyoTokHooksPrivate.h"

static __thread BOOL KyoTokUpgradingCameraDevice = NO;
static __thread BOOL KyoTokInCameraPreset = NO;
static __thread BOOL KyoTokInHighFpsCall = NO;

static BOOL KyoTokIsStandardYUVSubType(FourCharCode subType) {
    return (subType == kCVPixelFormatType_420YpCbCr8BiPlanarFullRange ||
            subType == kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange);
}

static CMTime KyoTokTarget60FPSDurationForRange(AVFrameRateRange *range) {
    if (!range) return CMTimeMake(1, 60);
    if (range.maxFrameRate <= 60.5) {
        return range.minFrameDuration;
    }
    CMTime target = CMTimeMake(1, 60);
    if (CMTIME_IS_VALID(range.minFrameDuration) && CMTimeCompare(target, range.minFrameDuration) < 0) {
        return range.minFrameDuration;
    }
    if (CMTIME_IS_VALID(range.maxFrameDuration) && CMTimeCompare(target, range.maxFrameDuration) > 0) {
        return range.maxFrameDuration;
    }
    return target;
}

static BOOL KyoTokDeviceIsAlreadyAt60FPS(AVCaptureDevice *device) {
    if (!device || !device.activeFormat) return NO;
    CMTime minDur = device.activeVideoMinFrameDuration;
    CMTime maxDur = device.activeVideoMaxFrameDuration;
    if (!CMTIME_IS_VALID(minDur) || !CMTIME_IS_VALID(maxDur)) return NO;
    if (minDur.value <= 0 || minDur.timescale <= 0 || maxDur.value <= 0 || maxDur.timescale <= 0) return NO;
    double minFps = (double)minDur.timescale / (double)minDur.value;
    double maxFps = (double)maxDur.timescale / (double)maxDur.value;
    return (minFps >= 59.0 && maxFps >= 59.0);
}

static AVCaptureDeviceFormat *KyoTokFindMatching60FPSFormat(AVCaptureDevice *device,
                                                            AVCaptureDeviceFormat *reference,
                                                            CMTime *outDuration) {
    if (!device) return nil;
    AVCaptureDeviceFormat *base = reference ?: device.activeFormat;
    if (!base || !base.formatDescription) return nil;

    // Fast path: if the reference format already supports 60 FPS, keep it.
    AVFrameRateRange *base60Range = nil;
    for (AVFrameRateRange *range in base.videoSupportedFrameRateRanges) {
        if (range.maxFrameRate >= 59.5 && range.minFrameRate <= 60.5) {
            if (!base60Range || range.maxFrameRate < base60Range.maxFrameRate) {
                base60Range = range;
            }
        }
    }
    if (base60Range) {
        if (outDuration) {
            *outDuration = KyoTokTarget60FPSDurationForRange(base60Range);
        }
        return base;
    }

    CMVideoDimensions refDims = CMVideoFormatDescriptionGetDimensions(base.formatDescription);
    FourCharCode refSubType = CMFormatDescriptionGetMediaSubType(base.formatDescription);
    BOOL refHDR = base.isVideoHDRSupported;
    BOOL refBinned = base.isVideoBinned;

    AVCaptureDeviceFormat *bestFormat = nil;
    CMTime bestDuration = kCMTimeInvalid;
    NSInteger bestScore = NSIntegerMin;

    for (AVCaptureDeviceFormat *fmt in device.formats) {
        if (!fmt.formatDescription) continue;
        FourCharCode subType = CMFormatDescriptionGetMediaSubType(fmt.formatDescription);
        BOOL exactSubType = (subType == refSubType);
        BOOL compatYUV = KyoTokIsStandardYUVSubType(subType);
        if (!exactSubType && !compatYUV) continue;

        AVFrameRateRange *matchRange = nil;
        for (AVFrameRateRange *range in fmt.videoSupportedFrameRateRanges) {
            if (range.maxFrameRate >= 59.5 && range.minFrameRate <= 60.5) {
                if (!matchRange || (range.maxFrameRate <= 61.5 && matchRange.maxFrameRate > 61.5)) {
                    matchRange = range;
                }
            }
        }
        if (!matchRange) continue;

        CMVideoDimensions dims = CMVideoFormatDescriptionGetDimensions(fmt.formatDescription);
        if (dims.width < 1280 || dims.height < 720) continue;

        NSInteger score = 0;
        if (exactSubType) {
            score += 20000;
        } else if (KyoTokIsStandardYUVSubType(refSubType)) {
            score += 5000;
        } else {
            score += 3000;
        }

        if (dims.width == refDims.width && dims.height == refDims.height) {
            score += 10000;
        } else if (dims.width == 1920 && dims.height == 1080) {
            score += 7000;
        } else if (dims.width == 1280 && dims.height == 720) {
            score += 5500;
        } else {
            NSInteger diff = labs((long)dims.width - (long)refDims.width) +
                             labs((long)dims.height - (long)refDims.height);
            score += 3000 - diff;
        }

        if (matchRange.maxFrameRate <= 61.5) score += 1500;
        if (fmt.isVideoBinned == refBinned) score += 400;
        if (fmt.isVideoHDRSupported == refHDR) score += 200;
        if (!fmt.isVideoBinned) score += 100;

        if (score > bestScore) {
            bestScore = score;
            bestFormat = fmt;
            bestDuration = KyoTokTarget60FPSDurationForRange(matchRange);
        }
    }

    if (bestFormat && outDuration) {
        *outDuration = bestDuration;
    }
    return bestFormat;
}

static void KyoTokApply60FPSToCaptureDevice(AVCaptureDevice *device, BOOL needsLock, const char *reason) {
    if (![KyoTokSettings boolForKey:@"camera_60fps"]) return;
    if (!device || ![device hasMediaType:AVMediaTypeVideo]) return;
    if (KyoTokUpgradingCameraDevice) return;
    if (KyoTokDeviceIsAlreadyAt60FPS(device)) return;

    AVCaptureDeviceFormat *oldFmt = device.activeFormat;
    CMVideoDimensions oldDims = oldFmt && oldFmt.formatDescription
        ? CMVideoFormatDescriptionGetDimensions(oldFmt.formatDescription)
        : (CMVideoDimensions){0, 0};
    FourCharCode oldSub = oldFmt && oldFmt.formatDescription
        ? CMFormatDescriptionGetMediaSubType(oldFmt.formatDescription)
        : 0;

    CMTime target = kCMTimeInvalid;
    AVCaptureDeviceFormat *best = KyoTokFindMatching60FPSFormat(device, oldFmt, &target);
    if (!best || !CMTIME_IS_VALID(target)) {
        os_log(OS_LOG_DEFAULT, "KyoTok camera 60fps no format (%s): pos=%ld old=%dx%d sub=0x%x",
               reason ?: "?", (long)device.position, oldDims.width, oldDims.height, (unsigned int)oldSub);
        return;
    }

    KyoTokUpgradingCameraDevice = YES;
    @try {
        BOOL locked = !needsLock;
        NSError *err = nil;
        if (needsLock) {
            locked = [device lockForConfiguration:&err];
        }
        if (locked) {
            if (best != device.activeFormat) {
                device.activeFormat = best;
            }
            // Keep min <= max regardless of whether we are raising or lowering FPS.
            CMTime curMax = device.activeVideoMaxFrameDuration;
            if (CMTIME_IS_VALID(curMax) && curMax.value > 0 && CMTimeCompare(target, curMax) > 0) {
                device.activeVideoMaxFrameDuration = target;
                device.activeVideoMinFrameDuration = target;
            } else {
                device.activeVideoMinFrameDuration = target;
                device.activeVideoMaxFrameDuration = target;
            }
            CMVideoDimensions d = CMVideoFormatDescriptionGetDimensions(device.activeFormat.formatDescription);
            FourCharCode sub = CMFormatDescriptionGetMediaSubType(device.activeFormat.formatDescription);
            CMTime minD = device.activeVideoMinFrameDuration;
            CMTime maxD = device.activeVideoMaxFrameDuration;
            double minFps = (minD.value > 0) ? ((double)minD.timescale / (double)minD.value) : 0.0;
            double maxFps = (maxD.value > 0) ? ((double)maxD.timescale / (double)maxD.value) : 0.0;
            os_log(OS_LOG_DEFAULT,
                   "KyoTok camera 60fps (%s): pos=%ld %dx%d(0x%x)->%dx%d(0x%x) dur=%.1f..%.1f fps",
                   reason ?: "?", (long)device.position,
                   oldDims.width, oldDims.height, (unsigned int)oldSub,
                   d.width, d.height, (unsigned int)sub,
                   maxFps, minFps);
            if (needsLock) {
                [device unlockForConfiguration];
            }
        } else {
            os_log(OS_LOG_DEFAULT, "KyoTok camera 60fps lock failed (%s): %{public}@",
                   reason ?: "?", err.localizedDescription ?: @"unknown");
        }
    } @catch (NSException *exception) {
        os_log(OS_LOG_DEFAULT, "KyoTok camera 60fps exception (%s): %{public}@",
               reason ?: "?", exception.reason ?: @"unknown");
    }
    KyoTokUpgradingCameraDevice = NO;
}

static void KyoTokRefresh60FPSForCaptureSession(AVCaptureSession *session, const char *reason) {
    if (!session || ![KyoTokSettings boolForKey:@"camera_60fps"]) return;
    if (KyoTokUpgradingCameraDevice) return;
    for (AVCaptureInput *input in session.inputs) {
        if ([input isKindOfClass:[AVCaptureDeviceInput class]]) {
            AVCaptureDevice *dev = ((AVCaptureDeviceInput *)input).device;
            if ([dev hasMediaType:AVMediaTypeVideo]) {
                KyoTokApply60FPSToCaptureDevice(dev, YES, reason);
            }
        }
    }
}


#pragma mark - Camera Hooks (60 FPS Capture)

%group CameraHooks

%hook IESMMCameraConfig

- (NSUInteger)preferedFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setPreferedFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (NSUInteger)preferedMinFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 30) {
        return 30;
    }
    return orig;
}

- (void)setPreferedMinFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 30) {
        %orig(30);
        return;
    }
    %orig(fps);
}

- (NSUInteger)cameraDropFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 0;
    }
    return %orig;
}

- (void)setCameraDropFps:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(0);
        return;
    }
    %orig(fps);
}

- (BOOL)enablePhotoCaptureFormat {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setEnablePhotoCaptureFormat:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (BOOL)enableDarkLightOptimize {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setEnableDarkLightOptimize:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (BOOL)enableVEAdaptivePerf {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setEnableVEAdaptivePerf:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (BOOL)disableSquareCapture {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (void)setDisableSquareCapture:(BOOL)disable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(disable);
}

%end

%hook IESMMARCamera

- (void)setFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)setFrameRateWithMinimum:(NSUInteger)minFps maximum:(NSUInteger)maxFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60);
        return;
    }
    %orig(minFps, maxFps);
}

- (void)chooseBestFormatWithMaxFps:(NSInteger)maxFps minFps:(NSInteger)minFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(60, MAX(minFps, (NSInteger)30));
        return;
    }
    %orig(maxFps, minFps);
}

- (void)disableHighFrameRateFpsAndResetToPreset:(id)preset {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig(preset);
}

- (void)switchCameraFormatToPhotoCapture:(BOOL)photo {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && photo) {
        %orig(NO);
        return;
    }
    %orig(photo);
}

%end

%hook VERecorderSession

- (void)enableHighFramerate:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)disableHighFramerate {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig;
}

- (void)resetPreferredFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)resetPreferredFrameRateWithMinimum:(NSUInteger)minFps maxmum:(NSUInteger)maxFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60);
        return;
    }
    %orig(minFps, maxFps);
}

- (void)setDropFrame:(BOOL)drop {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(drop);
}

- (void)setVEAdaptivePerf:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (void)switchCameraFormatToPhotoCapture:(BOOL)photo {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && photo) {
        %orig(NO);
        return;
    }
    %orig(photo);
}

- (void)setInputFps:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)startVideoCapture {
    %orig;
    if (!KyoTokInHighFpsCall && [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self respondsToSelector:@selector(enableHighFramerate:)]) {
        KyoTokInHighFpsCall = YES;
        [self enableHighFramerate:60];
        KyoTokInHighFpsCall = NO;
    }
}

- (void)startVideoCaptureWithPrivacyCert:(id)cert {
    %orig(cert);
    if (!KyoTokInHighFpsCall && [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self respondsToSelector:@selector(enableHighFramerate:)]) {
        KyoTokInHighFpsCall = YES;
        [self enableHighFramerate:60];
        KyoTokInHighFpsCall = NO;
    }
}

- (BOOL)startVideoCaptureWithAppStatusCheckWithPrivacyCert:(id)cert {
    BOOL ok = %orig(cert);
    if (ok && !KyoTokInHighFpsCall && [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self respondsToSelector:@selector(enableHighFramerate:)]) {
        KyoTokInHighFpsCall = YES;
        [self enableHighFramerate:60];
        KyoTokInHighFpsCall = NO;
    }
    return ok;
}

%end

%hook VEAdaptiveFrameRateController

- (void)activeController:(BOOL)active {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(active);
}

- (BOOL)frameArrived {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (double)maxFPS {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60.0) {
        return 60.0;
    }
    return orig;
}

- (void)setMaxFPS:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

- (double)desiredFPS {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60.0) {
        return 60.0;
    }
    return orig;
}

- (void)setDesiredFPS:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

- (void)discardFrameSignalWithCurrentFPS:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig(fps);
}

%end

%hook VERecorderSplitUnit

- (void)controlMaxFrameRate:(double)fps atStreamIndex:(NSUInteger)idx {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23.0 && fps < 60.0) {
        %orig(60.0, idx);
        return;
    }
    %orig(fps, idx);
}

%end

%hook VEMoviePlayer

- (BOOL)isHighFrameRateRender {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (void)setIsHighFrameRateRender:(BOOL)high {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(high);
}

%end

%hook VEPlayerUnit

- (void)enableHighFrameRateRender:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(enable);
}

%end

%hook IESMediaInfo

- (BOOL)enableHighFrameRatePreview {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (void)setEnableHighFrameRatePreview:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(enable);
}

%end

%hook VEEditorSessionConfig

- (BOOL)enableMultiHighFPSPreview {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (void)setEnableMultiHighFPSPreview:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(enable);
}

%end

%hook ACCNLEEditPreviewWrapper

- (void)setHighFrameRateRender:(BOOL)high {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(high);
}

%end

%hook IESMMCaptureKitConfig

- (NSUInteger)maxFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setMaxFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (NSUInteger)minFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 30) {
        return 30;
    }
    return orig;
}

- (void)setMinFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 30) {
        %orig(30);
        return;
    }
    %orig(fps);
}

- (NSInteger)cameraOutputHighFrameRate {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setCameraOutputHighFrameRate:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (BOOL)enablePhotoCaptureFormat {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setEnablePhotoCaptureFormat:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (BOOL)enableDarkLightOptimize {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setEnableDarkLightOptimize:(BOOL)enable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(NO);
        return;
    }
    %orig(enable);
}

- (BOOL)disableSquareCapture {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (void)setDisableSquareCapture:(BOOL)disable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(YES);
        return;
    }
    %orig(disable);
}

%end

%hook IESMMCaptureKit

- (void)setFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)setFrameRateWithMinimum:(NSUInteger)minFps maximum:(NSUInteger)maxFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60);
        return;
    }
    %orig(minFps, maxFps);
}

- (void)setFrameRateWithMinimum:(NSUInteger)minFps maximum:(NSUInteger)maxFps then:(id)then {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60, then);
        return;
    }
    %orig(minFps, maxFps, then);
}

- (void)p_setFrameRateWithMinimum:(NSUInteger)minFps maximum:(NSUInteger)maxFps forceApply:(BOOL)force then:(id)then {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60, YES, then);
        return;
    }
    %orig(minFps, maxFps, force, then);
}

- (void)p_configuraCameraFrameRate:(id)device minFrameRate:(NSUInteger)minFps maxFrameRate:(NSUInteger)maxFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(device, MAX(minFps, (NSUInteger)30), 60);
        return;
    }
    %orig(device, minFps, maxFps);
}

- (void)chooseBestFormatWithMaxFps:(NSInteger)maxFps minFps:(NSInteger)minFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(60, MAX(minFps, (NSInteger)30));
        return;
    }
    %orig(maxFps, minFps);
}

- (BOOL)p_configureCameraFormatForHighFpsWithMaxFps:(NSInteger)maxFps minFps:(NSInteger)minFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        return %orig(60, MAX(minFps, (NSInteger)30));
    }
    return %orig(maxFps, minFps);
}

- (void)disableHighFrameRateFpsAndResetToPreset:(id)preset {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig(preset);
}

- (void)setMultiCamFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)setMultiCamMinFrameRate:(NSUInteger)minFps maxFrameRate:(NSUInteger)maxFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && maxFps < 60) {
        %orig(MAX(minFps, (NSUInteger)30), 60);
        return;
    }
    %orig(minFps, maxFps);
}

- (BOOL)shouldUseSquareCapture {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (void)setSessionPreset:(id)preset {
    %orig(preset);
    if (!KyoTokInCameraPreset && [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self respondsToSelector:@selector(p_configureCameraFormatForHighFpsWithMaxFps:minFps:)]) {
        KyoTokInCameraPreset = YES;
        [self p_configureCameraFormatForHighFpsWithMaxFps:60 minFps:60];
        KyoTokInCameraPreset = NO;
    }
}

- (BOOL)p_configureSessionPreset:(id)preset {
    BOOL ok = %orig(preset);
    if (ok && !KyoTokInCameraPreset && [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self respondsToSelector:@selector(p_configureCameraFormatForHighFpsWithMaxFps:minFps:)]) {
        KyoTokInCameraPreset = YES;
        [self p_configureCameraFormatForHighFpsWithMaxFps:60 minFps:60];
        KyoTokInCameraPreset = NO;
    }
    return ok;
}

%end

%hook IESMMParamModule

- (BOOL)veabtest_enableHighCameraFps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (BOOL)veabtest_enableFpsChangeWhenRecord {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return YES;
    }
    return %orig;
}

- (int)veabtest_recordFpsLimited {
    int orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (int)editFpsLimited {
    int orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (int)previewFpsLimited {
    int orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig > 0 && orig < 60) {
        return 60;
    }
    return orig;
}

- (BOOL)ve_adaptive_fps_and_size {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

- (BOOL)ve_enable_square_capture {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return NO;
    }
    return %orig;
}

%end

%hook VEAdaptivePerfManager

- (void)doPerfAdjust:(id)block {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig(block);
}

- (NSInteger)maxSupportedFPS {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setMaxSupportedFPS:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (NSInteger)evaluateAndAdjustFrameRate:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 60;
    }
    return %orig(fps);
}

- (NSInteger)evaluateAndAdjustFrameRateV2:(NSInteger)fps frameProcessTime:(double)time {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 60;
    }
    return %orig(fps, time);
}

- (NSInteger)p_calculateUpdatedCameraFPS:(NSInteger)fps avgProcessFrameTime:(double)time FpsChangeMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 60;
    }
    return %orig(fps, time, mode);
}

%end

%hook VEMovieWriterUnit

- (int)controlFrameRate {
    int orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig > 0 && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setControlFrameRate:(int)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps > 0 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (double)captureFrameRate {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig >= 23.0 && orig < 60.0) {
        return 60.0;
    }
    return orig;
}

- (void)setCaptureFrameRate:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23.0 && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

%end

%hook VEVTMovieWriterUnit

- (int)controlFrameRate {
    int orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig > 0 && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setControlFrameRate:(int)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps > 0 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (double)captureFrameRate {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig >= 23.0 && orig < 60.0) {
        return 60.0;
    }
    return orig;
}

- (void)setCaptureFrameRate:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23.0 && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

%end

%hook VEMovieWriterWrapper

- (void)setCaptureFrameRate:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23.0 && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

- (NSInteger)writeFps {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig >= 23 && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setWriteFps:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

%end

%hook IESMMStoryConfig

- (double)recordFrameRate {
    double orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig >= 23.0 && orig < 60.0) {
        return 60.0;
    }
    return orig;
}

- (void)setRecordFrameRate:(double)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23.0 && fps < 60.0) {
        %orig(60.0);
        return;
    }
    %orig(fps);
}

%end

%hook ACCMainShootAdaptivePreviewPolicyHub

- (void)attachWithPublishModel:(id)model recorder:(id)recorder preferredFrameRate:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(model, recorder, 60);
        return;
    }
    %orig(model, recorder, fps);
}

%end

%hook ACCMainShootCameraConfigVEAdaptivePolicy

+ (void)applyVEAdaptivePerfSwitchOnCameraConfig:(id)config
                                   publishModel:(id)model
                disableCameraDynamicFPSFromInput:(BOOL)disable {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        %orig(config, model, YES);
        return;
    }
    %orig(config, model, disable);
}

%end

%hook VEVideoConfig

- (NSInteger)targetFPS {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setTargetFPS:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

%end

%hook ACCABTestTiktok

- (NSInteger)shootCameraRefinePreferredFPS:(BOOL)arg1 isBackCamera:(BOOL)isBack enableHighFps:(BOOL)enableHigh {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 60;
    }
    return %orig(arg1, isBack, enableHigh);
}

%end

%hook ACCCameraControlWrapper

- (void)resetPreferredFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

%end

%hook ACCMainShootPolicyRecorderRoute

+ (void)resetPreferredFrameRate:(NSUInteger)fps recorder:(id)recorder publishModel:(id)model {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60, recorder, model);
        return;
    }
    %orig(fps, recorder, model);
}

+ (void)resetPreferredFrameRate:(NSUInteger)fps cameraControl:(id)control publishModel:(id)model {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60, control, model);
        return;
    }
    %orig(fps, control, model);
}

%end

%hook ACCMainShootAdaptivePerfEngine

- (NSInteger)maxSupportedFPS {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setMaxSupportedFPS:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (NSInteger)minSupportedFPS {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 30) {
        return 30;
    }
    return orig;
}

- (void)setMinSupportedFPS:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 30) {
        %orig(30);
        return;
    }
    %orig(fps);
}

- (NSInteger)p_calculateUpdatedCameraFPS:(NSInteger)fps avgProcessFrameTime:(double)time FpsChangeMode:(NSInteger)mode {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return 60;
    }
    return %orig(fps, time, mode);
}

- (void)evaluateAndApplyAdaptiveSettings:(NSInteger)mode
                            thermalState:(NSInteger)thermal
                       currentRenderSize:(CGSize)renderSize
                             captureSize:(CGSize)captureSize
                          avgProcessTime:(double)avgTime
                        targetFPSHandler:(void (^)(NSInteger))fpsHandler
                 targetRenderSizeHandler:(void (^)(CGSize))sizeHandler {
    if ([KyoTokSettings boolForKey:@"camera_60fps"]) {
        return;
    }
    %orig(mode, thermal, renderSize, captureSize, avgTime, fpsHandler, sizeHandler);
}

%end

%hook ACCMainShootPolicySnapshot

- (NSInteger)targetCaptureFPS {
    NSInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

%end

%hook ACCCameraSourceWriter

- (void)setWriteFps:(NSInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps >= 23 && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

%end

%hook AWEVideoRecordOutputParameter

+ (NSUInteger)editVideoDefaultFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

+ (NSUInteger)editVideoMaximumFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (NSUInteger)editVideoDefaultFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (NSUInteger)editVideoMaximumFrameRate {
    NSUInteger orig = %orig;
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && orig < 60) {
        return 60;
    }
    return orig;
}

- (void)setEditVideoDefaultFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

- (void)setEditVideoMaximumFrameRate:(NSUInteger)fps {
    if ([KyoTokSettings boolForKey:@"camera_60fps"] && fps < 60) {
        %orig(60);
        return;
    }
    %orig(fps);
}

%end

%hook AVCaptureDevice

- (void)setActiveFormat:(AVCaptureDeviceFormat *)format {
    if (!KyoTokUpgradingCameraDevice &&
        [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self hasMediaType:AVMediaTypeVideo] &&
        format != nil) {
        CMTime target = kCMTimeInvalid;
        AVCaptureDeviceFormat *best = KyoTokFindMatching60FPSFormat(self, format, &target);
        if (best && CMTIME_IS_VALID(target)) {
            KyoTokUpgradingCameraDevice = YES;
            @try {
                %orig(best);
                CMTime curMax = self.activeVideoMaxFrameDuration;
                if (CMTIME_IS_VALID(curMax) && curMax.value > 0 && CMTimeCompare(target, curMax) > 0) {
                    self.activeVideoMaxFrameDuration = target;
                    self.activeVideoMinFrameDuration = target;
                } else {
                    self.activeVideoMinFrameDuration = target;
                    self.activeVideoMaxFrameDuration = target;
                }
                CMVideoDimensions d = CMVideoFormatDescriptionGetDimensions(self.activeFormat.formatDescription);
                FourCharCode sub = CMFormatDescriptionGetMediaSubType(self.activeFormat.formatDescription);
                os_log(OS_LOG_DEFAULT, "KyoTok camera setActiveFormat->60fps: pos=%ld %dx%d(0x%x)",
                       (long)self.position, d.width, d.height, (unsigned int)sub);
                KyoTokUpgradingCameraDevice = NO;
                return;
            } @catch (NSException *exception) {
                os_log(OS_LOG_DEFAULT, "KyoTok camera setActiveFormat exception: %{public}@",
                       exception.reason ?: @"unknown");
                KyoTokUpgradingCameraDevice = NO;
            }
        }
    }
    %orig(format);
}

- (void)setActiveVideoMinFrameDuration:(CMTime)duration {
    if (!KyoTokUpgradingCameraDevice &&
        [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self hasMediaType:AVMediaTypeVideo] &&
        CMTIME_IS_VALID(duration) && duration.value > 0 && duration.timescale > 0) {
        double fps = (double)duration.timescale / (double)duration.value;
        if (fps >= 10.0 && fps < 59.0) {
            CMTime target = kCMTimeInvalid;
            AVCaptureDeviceFormat *best = KyoTokFindMatching60FPSFormat(self, self.activeFormat, &target);
            if (best && CMTIME_IS_VALID(target)) {
                KyoTokUpgradingCameraDevice = YES;
                @try {
                    if (best != self.activeFormat) {
                        self.activeFormat = best;
                    }
                    // Keep min <= max by updating both bounds together.
                    %orig(target);
                    self.activeVideoMaxFrameDuration = target;
                    KyoTokUpgradingCameraDevice = NO;
                    return;
                } @catch (NSException *exception) {
                    os_log(OS_LOG_DEFAULT, "KyoTok camera minDur exception: %{public}@",
                           exception.reason ?: @"unknown");
                    KyoTokUpgradingCameraDevice = NO;
                }
            }
        }
    }
    %orig(duration);
}

- (void)setActiveVideoMaxFrameDuration:(CMTime)duration {
    if (!KyoTokUpgradingCameraDevice &&
        [KyoTokSettings boolForKey:@"camera_60fps"] &&
        [self hasMediaType:AVMediaTypeVideo] &&
        CMTIME_IS_VALID(duration) && duration.value > 0 && duration.timescale > 0) {
        double fps = (double)duration.timescale / (double)duration.value;
        if (fps >= 10.0 && fps < 59.0) {
            CMTime target = kCMTimeInvalid;
            AVCaptureDeviceFormat *best = KyoTokFindMatching60FPSFormat(self, self.activeFormat, &target);
            if (best && CMTIME_IS_VALID(target)) {
                KyoTokUpgradingCameraDevice = YES;
                @try {
                    if (best != self.activeFormat) {
                        self.activeFormat = best;
                    }
                    // Set min first (1/60 <= 1/30) so min <= max always holds.
                    self.activeVideoMinFrameDuration = target;
                    %orig(target);
                    KyoTokUpgradingCameraDevice = NO;
                    return;
                } @catch (NSException *exception) {
                    os_log(OS_LOG_DEFAULT, "KyoTok camera maxDur exception: %{public}@",
                           exception.reason ?: @"unknown");
                    KyoTokUpgradingCameraDevice = NO;
                }
            }
        }
    }
    %orig(duration);
}

%end

%hook AVCaptureSession

- (void)setSessionPreset:(AVCaptureSessionPreset)sessionPreset {
    %orig(sessionPreset);
    KyoTokRefresh60FPSForCaptureSession(self, "setSessionPreset");
}

- (void)commitConfiguration {
    %orig;
    KyoTokRefresh60FPSForCaptureSession(self, "commitConfiguration");
}

- (void)startRunning {
    KyoTokRefresh60FPSForCaptureSession(self, "startRunning");
    %orig;
}

%end

%end



void KyoTokInitCameraHooks(void) {
    %init(CameraHooks);
}
