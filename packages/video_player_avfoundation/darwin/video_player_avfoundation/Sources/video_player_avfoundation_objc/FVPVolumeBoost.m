// Veil fork: amplifies AVPlayer output above 100% with an MTAudioProcessingTap.

#import "./include/video_player_avfoundation_objc/FVPVolumeBoost.h"

@import MediaToolbox;
#include <math.h>
#include <stdatomic.h>
#include <stdlib.h>

/// Gain shared between the Objective-C owner and any taps (which may outlive the owner).
typedef struct {
  _Atomic float gain;
  _Atomic int refs;
} FVPGainShared;

/// Per-tap state, created in the tap init callback and freed in finalize.
typedef struct {
  FVPGainShared *shared;
  float currentGain;
  bool supported;
  bool isFloat;
} FVPTapStorage;

static void FVPGainSharedRelease(FVPGainShared *shared) {
  if (atomic_fetch_sub(&shared->refs, 1) == 1) {
    free(shared);
  }
}

/// Soft limiter: transparent below the knee, smoothly saturates towards +/-1 above it.
static inline float FVPLimit(float sample) {
  const float knee = 0.8f;
  float magnitude = fabsf(sample);
  if (magnitude <= knee) return sample;
  float limited = knee + (1.0f - knee) * tanhf((magnitude - knee) / (1.0f - knee));
  return sample < 0 ? -limited : limited;
}

static void FVPTapInit(MTAudioProcessingTapRef tap, void *clientInfo, void **tapStorageOut) {
  FVPTapStorage *storage = calloc(1, sizeof(FVPTapStorage));
  FVPGainShared *shared = (FVPGainShared *)clientInfo;
  atomic_fetch_add(&shared->refs, 1);
  storage->shared = shared;
  storage->currentGain = 1.0f;
  *tapStorageOut = storage;
}

static void FVPTapFinalize(MTAudioProcessingTapRef tap) {
  FVPTapStorage *storage = (FVPTapStorage *)MTAudioProcessingTapGetStorage(tap);
  if (!storage) return;
  FVPGainSharedRelease(storage->shared);
  free(storage);
}

static void FVPTapPrepare(MTAudioProcessingTapRef tap, CMItemCount maxFrames,
                          const AudioStreamBasicDescription *format) {
  FVPTapStorage *storage = (FVPTapStorage *)MTAudioProcessingTapGetStorage(tap);
  bool linear = format->mFormatID == kAudioFormatLinearPCM;
  bool isFloat = (format->mFormatFlags & kAudioFormatFlagIsFloat) && format->mBitsPerChannel == 32;
  bool isInt16 = !(format->mFormatFlags & kAudioFormatFlagIsFloat) &&
                 (format->mFormatFlags & kAudioFormatFlagIsSignedInteger) &&
                 format->mBitsPerChannel == 16;
  storage->isFloat = isFloat;
  storage->supported = linear && (isFloat || isInt16);
  storage->currentGain = 1.0f;
}

static void FVPTapProcess(MTAudioProcessingTapRef tap, CMItemCount numberFrames,
                          MTAudioProcessingTapFlags flags, AudioBufferList *bufferList,
                          CMItemCount *numberFramesOut, MTAudioProcessingTapFlags *flagsOut) {
  OSStatus status = MTAudioProcessingTapGetSourceAudio(tap, numberFrames, bufferList, flagsOut,
                                                       NULL, numberFramesOut);
  if (status != noErr) return;
  FVPTapStorage *storage = (FVPTapStorage *)MTAudioProcessingTapGetStorage(tap);
  if (!storage || !storage->supported) return;

  float target = atomic_load_explicit(&storage->shared->gain, memory_order_relaxed);
  float start = storage->currentGain;
  if (target <= 1.0f && start <= 1.0f) return;
  storage->currentGain = target;

  for (UInt32 b = 0; b < bufferList->mNumberBuffers; b++) {
    AudioBuffer *buffer = &bufferList->mBuffers[b];
    if (!buffer->mData) continue;
    UInt32 count = buffer->mDataByteSize / (storage->isFloat ? sizeof(float) : sizeof(SInt16));
    if (count == 0) continue;
    // Ramp across the buffer when the gain changes to avoid clicks.
    float step = (target - start) / (float)count;
    float gain = start;
    if (storage->isFloat) {
      float *samples = (float *)buffer->mData;
      for (UInt32 i = 0; i < count; i++, gain += step) {
        samples[i] = FVPLimit(samples[i] * gain);
      }
    } else {
      SInt16 *samples = (SInt16 *)buffer->mData;
      for (UInt32 i = 0; i < count; i++, gain += step) {
        float value = FVPLimit(((float)samples[i] / 32768.0f) * gain);
        samples[i] = (SInt16)lrintf(fmaxf(-32768.0f, fminf(32767.0f, value * 32768.0f)));
      }
    }
  }
}

@implementation FVPVolumeBoost {
  FVPGainShared *_shared;
  __weak AVPlayerItem *_attemptedItem;
}

- (instancetype)init {
  self = [super init];
  if (self) {
    _shared = calloc(1, sizeof(FVPGainShared));
    atomic_store(&_shared->gain, 1.0f);
    atomic_store(&_shared->refs, 1);
  }
  return self;
}

- (void)dealloc {
  atomic_store(&_shared->gain, 1.0f);
  FVPGainSharedRelease(_shared);
}

- (void)setGain:(float)gain forItem:(AVPlayerItem *)item {
  float clamped = isfinite(gain) ? fmaxf(1.0f, gain) : 1.0f;
  atomic_store(&_shared->gain, clamped);
  if (clamped <= 1.0f || !item || _attemptedItem == item) return;
  // Install once per item. If installation fails the item keeps playing at 100%.
  _attemptedItem = item;
  [self installOnItem:item];
}

- (nullable MTAudioProcessingTapRef)createTapForMix:(BOOL)mix CF_RETURNS_RETAINED {
  MTAudioProcessingTapCallbacks callbacks = {
      .version = kMTAudioProcessingTapCallbacksVersion_0,
      .clientInfo = _shared,
      .init = FVPTapInit,
      .finalize = FVPTapFinalize,
      .prepare = FVPTapPrepare,
      .unprepare = NULL,
      .process = FVPTapProcess,
  };
  MTAudioProcessingTapRef tap = NULL;
  OSStatus status = noErr;
  if (mix) {
    if (@available(iOS 27.0, macOS 27.0, *)) {
      status = MTAudioProcessingTapCreateWithPreferredFormat(
          kCFAllocatorDefault, &callbacks, kMTAudioProcessingTapCreationFlag_PostEffects, NULL,
          &tap);
    } else {
      return NULL;
    }
  } else {
    status = MTAudioProcessingTapCreate(kCFAllocatorDefault, &callbacks,
                                        kMTAudioProcessingTapCreationFlag_PostEffects, &tap);
  }
  if (status != noErr) {
    if (tap) CFRelease(tap);
    return NULL;
  }
  return tap;
}

- (BOOL)installOnItem:(AVPlayerItem *)item {
  NSMutableArray<AVAudioMixInputParameters *> *inputs = [NSMutableArray array];
  if (@available(iOS 27.0, macOS 27.0, *)) {
    MTAudioProcessingTapRef tap = [self createTapForMix:YES];
    if (tap) {
      AVMutableAudioMixInputParameters *params =
          [AVMutableAudioMixInputParameters audioMixInputParameters];
      params.trackID = AVAudioMixInputParametersTrackMixID;
      params.audioTapProcessor = tap;
      CFRelease(tap);
      [inputs addObject:params];
    }
  } else {
#pragma clang diagnostic push
#pragma clang diagnostic ignored "-Wdeprecated-declarations"
    NSArray<AVAssetTrack *> *tracks = [item.asset tracksWithMediaType:AVMediaTypeAudio];
#pragma clang diagnostic pop
    for (AVAssetTrack *track in tracks) {
      MTAudioProcessingTapRef tap = [self createTapForMix:NO];
      if (!tap) continue;
      AVMutableAudioMixInputParameters *params =
          [AVMutableAudioMixInputParameters audioMixInputParametersWithTrack:track];
      params.audioTapProcessor = tap;
      CFRelease(tap);
      [inputs addObject:params];
    }
  }
  if (inputs.count == 0) return NO;
  AVMutableAudioMix *audioMix = [AVMutableAudioMix audioMix];
  audioMix.inputParameters = inputs;
  item.audioMix = audioMix;
  return YES;
}

@end
