#import <AVFoundation/AVFoundation.h>

%hook AVAudioSession

- (BOOL)setCategory:(AVAudioSessionCategory)category
               mode:(AVAudioSessionMode)mode
            options:(AVAudioSessionCategoryOptions)options
              error:(NSError **)outError {
    return %orig(category, AVAudioSessionModeMeasurement, options, outError);
}

- (BOOL)setMode:(AVAudioSessionMode)mode error:(NSError **)outError {
    return %orig(AVAudioSessionModeMeasurement, outError);
}

- (BOOL)setActive:(BOOL)active error:(NSError **)outError {
    BOOL result = %orig;
    if (active && self.inputGainSettable) {
        [self setInputGain:1.0 error:nil];
    }
    return result;
}

%end
