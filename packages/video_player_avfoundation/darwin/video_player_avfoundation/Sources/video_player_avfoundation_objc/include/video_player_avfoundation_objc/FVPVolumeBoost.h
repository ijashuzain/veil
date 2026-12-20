// Veil fork: amplifies AVPlayer output above 100% with an MTAudioProcessingTap.

@import AVFoundation;

NS_ASSUME_NONNULL_BEGIN

/// Applies linear gain above 1.0 to an AVPlayerItem's audio.
///
/// HLS items are supported on iOS 27+ (mix-level taps). On older systems only file-based
/// items with discrete audio tracks (for example MP4) can be boosted. When boosting is
/// unavailable the player simply stays at 100%.
@interface FVPVolumeBoost : NSObject

/// Sets the gain applied on top of AVPlayer volume. Values <= 1 disable boosting.
/// Installs the audio tap on `item` the first time a gain above 1 is requested.
- (void)setGain:(float)gain forItem:(nullable AVPlayerItem *)item;

@end

NS_ASSUME_NONNULL_END
