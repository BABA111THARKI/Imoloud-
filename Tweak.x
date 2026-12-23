#import <AVFoundation/AVFoundation.h>
#import <AudioToolbox/AudioToolbox.h>
#import <math.h>

static float gainValue = 4.0f;

%hook AVAudioSession
- (BOOL)setMode:(AVAudioSessionMode)mode error:(NSError **)error {
    return %orig(AVAudioSessionModeMeasurement, error);
}
- (BOOL)setActive:(BOOL)active error:(NSError **)error {
    BOOL r = %orig;
    if ([self isInputGainSettable]) {
        [self setInputGain:1.0 error:nil];
    }
    return r;
}
%end

%hookf(OSStatus, AudioUnitSetProperty, AudioUnit inUnit, AudioUnitPropertyID inID, AudioUnitScope inScope, AudioUnitElement inElement, const void *inData, UInt32 inDataSize) {
    if (inID == kAUVoiceIOProperty_BypassVoiceProcessing) {
        UInt32 bypass = 1;
        return %orig(inUnit, inID, inScope, inElement, &bypass, sizeof(bypass));
    }
    return %orig;
}

%hookf(OSStatus, AudioUnitRender, AudioUnit inUnit, AudioUnitRenderActionFlags *ioActionFlags, const AudioTimeStamp *inTimeStamp, UInt32 inOutputBusNumber, UInt32 inNumberFrames, AudioBufferList *ioData) {
    OSStatus r = %orig;
    if (r != noErr || inOutputBusNumber != 1 || !ioData) return r;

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
                samples[i] = tanhf(samples[i] * gainValue);
            }
        } else {
            int16_t *samples = (int16_t *)buf->mData;
            UInt32 count = buf->mDataByteSize / sizeof(int16_t);
            for (UInt32 i = 0; i < count; i++) {
                float v = tanhf((samples[i] / 32768.0f) * gainValue);
                samples[i] = (int16_t)(v * 32767.0f);
            }
        }
    }
    return r;
}

%ctor {
    %init;
}
