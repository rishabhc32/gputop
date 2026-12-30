// Declarations for libIOReport, which ships with macOS but has no public header.

#pragma once

#include <CoreFoundation/CoreFoundation.h>

CF_ASSUME_NONNULL_BEGIN
CF_IMPLICIT_BRIDGING_ENABLED

typedef struct IOReportSubscription *IOReportSubscriptionRef;

// Channels
CFMutableDictionaryRef _Nullable IOReportCopyChannelsInGroup(
    CFStringRef group, CFStringRef _Nullable subgroup, uint64_t, uint64_t, uint64_t);
void IOReportMergeChannels(
    CFMutableDictionaryRef destination, CFDictionaryRef source, CFTypeRef _Nullable);
CFStringRef _Nullable IOReportChannelGetGroup(CFDictionaryRef channel);
CFStringRef _Nullable IOReportChannelGetChannelName(CFDictionaryRef channel);
CFStringRef _Nullable IOReportChannelGetUnitLabel(CFDictionaryRef channel);

// Samples
IOReportSubscriptionRef _Nullable IOReportCreateSubscription(
    void *_Nullable, CFMutableDictionaryRef channels,
    CFMutableDictionaryRef _Nullable *_Nonnull CF_RETURNS_RETAINED subscribedChannels, uint64_t,
    CFTypeRef _Nullable);
CFDictionaryRef _Nullable IOReportCreateSamples(
    IOReportSubscriptionRef subscription, CFMutableDictionaryRef subscribedChannels,
    CFTypeRef _Nullable);
CFDictionaryRef _Nullable IOReportCreateSamplesDelta(
    CFDictionaryRef previous, CFDictionaryRef current, CFTypeRef _Nullable);

// Values
int64_t IOReportSimpleGetIntegerValue(CFDictionaryRef channel, int32_t);
int32_t IOReportStateGetCount(CFDictionaryRef channel);
CFStringRef _Nullable IOReportStateGetNameForIndex(CFDictionaryRef channel, int32_t index);
int64_t IOReportStateGetResidency(CFDictionaryRef channel, int32_t index);

CF_IMPLICIT_BRIDGING_DISABLED
CF_ASSUME_NONNULL_END
