#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>

static float gainValue = 3.0f;

static void loadPrefs(void) {
    NSDictionary *prefs = [NSDictionary dictionaryWithContentsOfFile:@"/var/mobile/Library/Preferences/com.babatharki.loudmic.plist"];
    NSNumber *g = prefs[@"gain"];
    if (g) gainValue = [g floatValue];
    if (gainValue < 1.0f) gainValue = 1.0f;
    if (gainValue > 10.0f) gainValue = 10.0f;
}

static void prefsChanged(CFNotificationCenterRef center, void *observer, CFStringRef name, const void *object, CFDictionaryRef userInfo) {
    loadPrefs();
}

%hook AVAudioSession
- (BOOL)setActive:(BOOL)active error:(NSError **)error {
    BOOL r = %orig;
    if ([self isInputGainSettable]) {
        [self setInputGain:1.0 error:nil];
    }
    return r;
}

- (BOOL)setMode:(AVAudioSessionMode)mode error:(NSError **)error {
    return %orig(AVAudioSessionModeMeasurement, error);
}
%end

%hookf(OSStatus, AudioUnitRender, AudioUnit inUnit, AudioUnitRenderActionFlags *ioActionFlags, const AudioTimeStamp *inTimeStamp, UInt32 inOutputBusNumber, UInt32 inNumberFrames, AudioBufferList *ioData) {
    OSStatus r = %orig;
    if (r != noErr || inOutputBusNumber != 1 || !ioData || gainValue <= 1.0f) return r;

    AudioStreamBasicDescription fmt;
    UInt32 size = sizeof(fmt);
    BOOL isFloat = YES;
    if (AudioUnitGetProperty(inUnit, kAudioUnitProperty_StreamFormat, kAudioUnitScope_Output, 1, &fmt, &size) == noErr) {
        isFloat = (fmt.mFormatFlags & kAudioFormatFlagIsFloat) != 0;
    }

    for (UInt32 b = 0; b < ioData->mNumberBuffers; b++) {
        AudioBuffer *buf = &ioData->mBuffers[b];
        if (!buf->mData) continue;
        if (isFloat) {
            float *samples = (float *)buf->mData;
            UInt32 count = buf->mDataByteSize / sizeof(float);
            for (UInt32 i = 0; i < count; i++) {
                float v = samples[i] * gainValue;
                if (v > 1.0f) v = 1.0f;
                if (v < -1.0f) v = -1.0f;
                samples[i] = v;
            }
        } else {
            int16_t *samples = (int16_t *)buf->mData;
            UInt32 count = buf->mDataByteSize / sizeof(int16_t);
            for (UInt32 i = 0; i < count; i++) {
                int32_t v = (int32_t)(samples[i] * gainValue);
                if (v > 32767) v = 32767;
                if (v < -32768) v = -32768;
                samples[i] = (int16_t)v;
            }
        }
    }
    return r;
}

%ctor {
    loadPrefs();
    CFNotificationCenterAddObserver(CFNotificationCenterGetDarwinNotifyCenter(), NULL, prefsChanged, CFSTR("com.babatharki.loudmic/changed"), NULL, CFNotificationSuspensionBehaviorCoalesce);
    %init;
}
