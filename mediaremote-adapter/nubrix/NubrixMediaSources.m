// Nubrix additions to MediaRemoteAdapter.framework.
//
// Lists every MediaRemote now-playing player, not only the system's current
// one. Built into the same dylib as the upstream ungive/mediaremote-adapter
// sources by scripts/build-mediaremote-adapter.sh and called from
// Nubrix/Features/MediaSources/nubrix-media-sources.pl, which has to run in
// /usr/bin/perl because MediaRemote only answers entitled processes.
//
// nubrix_sources_stream_env: prints {"sources":[...]} snapshots, one JSON
// object per line, on start, after MediaRemote notifications (debounced) and
// on a 2 s re-poll, only when the snapshot changed. Exits when stdout closes
// or the parent process exits.
//
// There is deliberately no per-source command: mediaremoted drops the target
// player path of commands sent from this process and delivers them to the
// system's now-playing app (see ungive/mediaremote-adapter#41).

#import <AppKit/AppKit.h>
#import <Foundation/Foundation.h>
#import <ImageIO/ImageIO.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#import <objc/message.h>

#include <dlfcn.h>
#include <math.h>
#include <signal.h>
#include <stdio.h>
#include <unistd.h>

#pragma mark MediaRemote

typedef void (^NMSArrayBlock)(NSArray *);
typedef void (^NMSObjectBlock)(id);
typedef void (^NMSInfoBlock)(NSDictionary *);

static struct {
    id (*getLocalOrigin)(void);
    void (*getClients)(dispatch_queue_t, NMSArrayBlock);
    void (*getPlayersForClient)(id client, id origin, dispatch_queue_t,
                                NMSArrayBlock);
    void (*getNowPlayingClient)(dispatch_queue_t, NMSObjectBlock);
    void (*getInfoForPlayer)(id path, long options, dispatch_queue_t,
                             NMSInfoBlock);
    void (*registerForNotifications)(dispatch_queue_t);
    Class playerPathClass;
} MR;

static void nms_fail(NSString *message) {
    fprintf(stderr, "nubrix-media-sources: %s\n", message.UTF8String);
    exit(1);
}

static void *nms_symbol(void *handle, const char *name) {
    void *symbol = dlsym(handle, name);
    if (symbol == NULL)
        nms_fail([NSString
            stringWithFormat:@"missing MediaRemote symbol %s", name]);
    return symbol;
}

static void nms_load(void) {
    void *handle =
        dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/"
               "MediaRemote",
               RTLD_NOW);
    if (handle == NULL)
        nms_fail(@"cannot load MediaRemote.framework");
    MR.getLocalOrigin = nms_symbol(handle, "MRMediaRemoteGetLocalOrigin");
    MR.getClients = nms_symbol(handle, "MRMediaRemoteGetNowPlayingClients");
    MR.getPlayersForClient =
        nms_symbol(handle, "MRMediaRemoteGetPlayersForClient");
    MR.getNowPlayingClient =
        nms_symbol(handle, "MRMediaRemoteGetNowPlayingClient");
    MR.getInfoForPlayer =
        nms_symbol(handle, "MRMediaRemoteGetNowPlayingInfoForPlayer");
    MR.registerForNotifications =
        nms_symbol(handle, "MRMediaRemoteRegisterForNowPlayingNotifications");
    MR.playerPathClass = NSClassFromString(@"MRPlayerPath");
    if (MR.playerPathClass == Nil)
        nms_fail(@"missing MRPlayerPath class");
}

#pragma mark Enumeration

static const int64_t kCallTimeout = 2 * NSEC_PER_SEC;

// MediaRemote callbacks land here, never on the queue that waits for them.
static dispatch_queue_t g_callbackQueue;

static id nms_value(id object, NSString *key) {
    if (object == nil)
        return nil;
    @try {
        return [object valueForKey:key];
    } @catch (NSException *exception) {
        return nil;
    }
}

static NSString *nms_string(id value) {
    return [value isKindOfClass:NSString.class] ? value : nil;
}

static id nms_playerPath(id client, id player) {
    return ((id(*)(id, SEL, id, id, id))objc_msgSend)(
        [MR.playerPathClass alloc], @selector(initWithOrigin:client:player:),
        MR.getLocalOrigin(), client, player);
}

// "<client pid>:<client bundle id>", plus ":<player id>" for players other
// than the client's default one.
static NSString *nms_sourceId(id client, id player) {
    NSString *bundleId =
        nms_string(nms_value(client, @"bundleIdentifier")) ?: @"";
    int pid = [nms_value(client, @"processIdentifier") intValue];
    NSString *playerId = nms_string(nms_value(player, @"identifier"));
    if (playerId.length == 0 || [nms_value(player, @"defaultPlayer") boolValue])
        return [NSString stringWithFormat:@"%d:%@", pid, bundleId];
    return [NSString stringWithFormat:@"%d:%@:%@", pid, bundleId, playerId];
}

// One MediaRemote player: its client, player object and full path.
@interface NMSPlayer : NSObject
@property(nonatomic, strong) id client;
@property(nonatomic, strong) id path;
@property(nonatomic, copy) NSString *sourceId;
@end
@implementation NMSPlayer
@end

// Lists all players of all now-playing clients. Blocks the calling queue
// (which must not be g_callbackQueue) for at most two MediaRemote round trips.
static NSArray<NMSPlayer *> *nms_players(void) {
    dispatch_semaphore_t done = dispatch_semaphore_create(0);
    __block NSArray *clients = nil;
    MR.getClients(g_callbackQueue, ^(NSArray *result) {
      clients = [result copy];
      dispatch_semaphore_signal(done);
    });
    if (dispatch_semaphore_wait(
            done, dispatch_time(DISPATCH_TIME_NOW, kCallTimeout)) != 0)
        return @[];

    NSMutableArray<NMSPlayer *> *players = [NSMutableArray array];
    dispatch_group_t group = dispatch_group_create();
    id origin = MR.getLocalOrigin();
    for (id client in clients) {
        dispatch_group_enter(group);
        MR.getPlayersForClient(client, origin, g_callbackQueue, ^(NSArray *list) {
          NSArray *entries = list.count > 0 ? list : @[ NSNull.null ];
          for (id entry in entries) {
              id player = entry == NSNull.null ? nil : entry;
              NMSPlayer *item = [NMSPlayer new];
              item.client = client;
              item.path = nms_playerPath(client, player);
              item.sourceId = nms_sourceId(client, player);
              [players addObject:item];
          }
          dispatch_group_leave(group);
        });
    }
    dispatch_group_wait(group, dispatch_time(DISPATCH_TIME_NOW, kCallTimeout));
    __block NSArray *result = nil;
    dispatch_sync(g_callbackQueue, ^{
      result = [players copy];
    });
    return result;
}

// Whether `client` is the system's now-playing client. Helper clients count
// as their parent app: when Kaset plays through com.apple.WebKit.GPU, the
// elected client can be com.sertacozercan.Kaset while the info sits on the
// WebKit.GPU client (and the other way round).
static BOOL nms_isNowPlaying(id nowPlaying, id client) {
    if (nowPlaying == nil || client == nil)
        return NO;
    if ([nowPlaying isEqual:client])
        return YES;
    NSString *nowId = nms_string(nms_value(nowPlaying, @"bundleIdentifier"));
    NSString *nowParent =
        nms_string(nms_value(nowPlaying, @"parentApplicationBundleIdentifier"));
    NSString *clientId = nms_string(nms_value(client, @"bundleIdentifier"));
    NSString *clientParent =
        nms_string(nms_value(client, @"parentApplicationBundleIdentifier"));
    return (nowId.length > 0 && [nowId isEqualToString:clientParent]) ||
           (clientId.length > 0 && [clientId isEqualToString:nowParent]);
}

#pragma mark Snapshot

static id nms_info(NSDictionary *info, NSString *suffix) {
    return info[[@"kMRMediaRemoteNowPlayingInfo" stringByAppendingString:suffix]];
}

static NSString *nms_infoString(NSDictionary *info, NSString *suffix) {
    return nms_string(nms_info(info, suffix)) ?: @"";
}

static NSNumber *nms_infoNumber(NSDictionary *info, NSString *suffix) {
    id value = nms_info(info, suffix);
    if (![value isKindOfClass:NSNumber.class] || !isfinite([value doubleValue]))
        return nil;
    return value;
}

static NSData *nms_scaleArtwork(NSData *original) {
    NSData *scaled = nil;
    CGImageSourceRef source =
        CGImageSourceCreateWithData((__bridge CFDataRef)original, NULL);
    if (source == NULL)
        return nil;
    NSDictionary *options = @{
        (id)kCGImageSourceCreateThumbnailFromImageAlways : @YES,
        (id)kCGImageSourceCreateThumbnailWithTransform : @YES,
        (id)kCGImageSourceThumbnailMaxPixelSize : @96,
    };
    CGImageRef image = CGImageSourceCreateThumbnailAtIndex(
        source, 0, (__bridge CFDictionaryRef)options);
    if (image != NULL) {
        NSMutableData *data = [NSMutableData data];
        CGImageDestinationRef destination = CGImageDestinationCreateWithData(
            (__bridge CFMutableDataRef)data,
            (__bridge CFStringRef)UTTypeJPEG.identifier, 1, NULL);
        if (destination != NULL) {
            NSDictionary *properties =
                @{(id)kCGImageDestinationLossyCompressionQuality : @0.8};
            CGImageDestinationAddImage(destination, image,
                                       (__bridge CFDictionaryRef)properties);
            if (CGImageDestinationFinalize(destination))
                scaled = data;
            CFRelease(destination);
        }
        CGImageRelease(image);
    }
    CFRelease(source);
    return scaled;
}

// Artwork of one source. Info requests that include artwork go to the app and
// some (WebKit/Chrome media sessions) answer late or never, so artwork is
// fetched separately from the snapshot, once per artwork identifier, and the
// snapshot is re-emitted when it arrives.
@interface NMSArtwork : NSObject
@property(nonatomic, copy) NSString *identifier;
@property(nonatomic, copy) NSString *base64;
@property(nonatomic, strong) NSDate *requestedAt;
@end
@implementation NMSArtwork
@end

static const NSTimeInterval kArtworkRetryInterval = 30;

// Accessed on the stream's work queue only.
static dispatch_queue_t g_workQueue;
static NSMutableDictionary<NSString *, NMSArtwork *> *g_artwork;
static void nms_scheduleSnapshot(void);

static void nms_requestArtwork(NMSPlayer *player, NMSArtwork *artwork) {
    artwork.requestedAt = [NSDate date];
    NSString *sourceId = player.sourceId;
    NSString *identifier = artwork.identifier;
    MR.getInfoForPlayer(player.path, 1, g_callbackQueue, ^(NSDictionary *info) {
      id data = nms_info(info, @"ArtworkData");
      if (![data isKindOfClass:NSData.class] || [data length] == 0)
          return;
      dispatch_async(g_workQueue, ^{
        NMSArtwork *current = g_artwork[sourceId];
        if (![current.identifier isEqualToString:identifier])
            return;
        current.base64 =
            [nms_scaleArtwork(data) base64EncodedStringWithOptions:0];
        if (current.base64 != nil)
            nms_scheduleSnapshot();
      });
    });
}

// Base64 artwork for the source, or nil while it is unknown.
static NSString *nms_artwork(NMSPlayer *player, NSDictionary *info) {
    id identifier = nms_info(info, @"ArtworkIdentifier");
    if (![identifier isKindOfClass:NSString.class])
        identifier = [nms_info(info, @"ArtworkMIMEType") description];
    if (identifier == nil)
        return nil;
    identifier = [NSString stringWithFormat:@"%@|%@|%@", identifier,
                                            nms_infoString(info, @"Title"),
                                            nms_infoString(info, @"Artist")];

    NMSArtwork *artwork = g_artwork[player.sourceId];
    if (![artwork.identifier isEqualToString:identifier]) {
        artwork = [NMSArtwork new];
        artwork.identifier = identifier;
        g_artwork[player.sourceId] = artwork;
        id data = nms_info(info, @"ArtworkData");
        if ([data isKindOfClass:NSData.class] && [data length] > 0)
            artwork.base64 =
                [nms_scaleArtwork(data) base64EncodedStringWithOptions:0];
    }
    if (artwork.base64 == nil &&
        (artwork.requestedAt == nil ||
         -artwork.requestedAt.timeIntervalSinceNow > kArtworkRetryInterval))
        nms_requestArtwork(player, artwork);
    return artwork.base64;
}

// The app the user sees for a client: the parent app for helpers such as
// com.apple.WebKit.GPU, else the client itself.
static void nms_addApp(id client, NSMutableDictionary *source) {
    NSString *bundleId =
        nms_string(nms_value(client, @"bundleIdentifier")) ?: @"";
    NSString *parentId =
        nms_string(nms_value(client, @"parentApplicationBundleIdentifier"));
    NSString *displayName = nms_string(nms_value(client, @"displayName"));
    int pid = [nms_value(client, @"processIdentifier") intValue];

    NSRunningApplication *app = nil;
    if (parentId.length > 0)
        app = [NSRunningApplication
                  runningApplicationsWithBundleIdentifier:parentId]
                  .firstObject;
    else if (pid > 0)
        app = [NSRunningApplication
            runningApplicationWithProcessIdentifier:pid];

    NSString *appId = parentId.length > 0 ? parentId : bundleId;
    source[@"bundleIdentifier"] = bundleId;
    source[@"appBundleIdentifier"] = appId;
    source[@"appName"] = displayName.length > 0         ? displayName
                         : app.localizedName.length > 0 ? app.localizedName
                                                        : appId;
    source[@"pid"] = @(app != nil ? app.processIdentifier : pid);
}

static NSString *g_lastSnapshot;

// Builds the snapshot and prints it if it differs from the last one printed.
// Runs on the stream's work queue only.
static void nms_emitSnapshot(void) {
    NSArray<NMSPlayer *> *players = nms_players();

    dispatch_semaphore_t gotClient = dispatch_semaphore_create(0);
    __block id nowPlayingClient = nil;
    MR.getNowPlayingClient(g_callbackQueue, ^(id client) {
      nowPlayingClient = client;
      dispatch_semaphore_signal(gotClient);
    });

    NSMutableDictionary<NSString *, NSDictionary *> *infos =
        [NSMutableDictionary dictionary];
    dispatch_group_t group = dispatch_group_create();
    for (NMSPlayer *player in players) {
        dispatch_group_enter(group);
        MR.getInfoForPlayer(
            player.path, 0, g_callbackQueue, ^(NSDictionary *info) {
              if (info != nil)
                  infos[player.sourceId] = [info copy];
              dispatch_group_leave(group);
            });
    }
    dispatch_group_wait(group, dispatch_time(DISPATCH_TIME_NOW, kCallTimeout));
    dispatch_semaphore_wait(gotClient,
                            dispatch_time(DISPATCH_TIME_NOW, kCallTimeout));
    __block NSDictionary *infoSnapshot = nil;
    __block id currentClient = nil;
    dispatch_sync(g_callbackQueue, ^{
      infoSnapshot = [infos copy];
      currentClient = nowPlayingClient;
    });

    NSMutableArray<NSDictionary *> *sources = [NSMutableArray array];
    NSMutableSet<NSString *> *liveIds = [NSMutableSet set];
    for (NMSPlayer *player in players) {
        NSDictionary *info = infoSnapshot[player.sourceId];
        NSString *title = nms_infoString(info, @"Title");
        if (title.length == 0)
            continue;
        [liveIds addObject:player.sourceId];

        NSMutableDictionary *source = [NSMutableDictionary dictionary];
        source[@"id"] = player.sourceId;
        nms_addApp(player.client, source);
        source[@"title"] = title;
        source[@"artist"] = nms_infoString(info, @"Artist");
        source[@"album"] = nms_infoString(info, @"Album");
        NSNumber *rate = nms_infoNumber(info, @"PlaybackRate") ?: @0;
        source[@"playbackRate"] = rate;
        source[@"isPlaying"] = rate.doubleValue > 0 ? @YES : @NO;
        NSNumber *duration = nms_infoNumber(info, @"Duration");
        if (duration != nil)
            source[@"duration"] = duration;
        NSNumber *elapsed = nms_infoNumber(info, @"ElapsedTime");
        if (elapsed != nil) {
            source[@"elapsedTime"] = elapsed;
            id timestamp = nms_info(info, @"Timestamp");
            if ([timestamp isKindOfClass:NSDate.class])
                source[@"timestamp"] = @([timestamp timeIntervalSince1970]);
        }
        NSString *artwork = nms_artwork(player, info);
        if (artwork != nil)
            source[@"artworkData"] = artwork;
        BOOL isNowPlaying = nms_isNowPlaying(currentClient, player.client);
        source[@"isNowPlaying"] = isNowPlaying ? @YES : @NO;
        [sources addObject:source];
    }
    for (NSString *key in g_artwork.allKeys)
        if (![liveIds containsObject:key])
            [g_artwork removeObjectForKey:key];

    [sources sortUsingComparator:^NSComparisonResult(NSDictionary *a,
                                                     NSDictionary *b) {
      BOOL aNow = [a[@"isNowPlaying"] boolValue];
      BOOL bNow = [b[@"isNowPlaying"] boolValue];
      if (aNow != bNow)
          return aNow ? NSOrderedAscending : NSOrderedDescending;
      return [a[@"id"] compare:b[@"id"]];
    }];

    NSData *json = [NSJSONSerialization
        dataWithJSONObject:@{@"sources" : sources}
                   options:NSJSONWritingSortedKeys |
                           NSJSONWritingWithoutEscapingSlashes
                     error:nil];
    NSString *line = [[NSString alloc] initWithData:json
                                           encoding:NSUTF8StringEncoding];
    if (line == nil || [line isEqualToString:g_lastSnapshot])
        return;
    g_lastSnapshot = line;
    if (fprintf(stdout, "%s\n", line.UTF8String) < 0 || fflush(stdout) != 0)
        exit(0);
}

#pragma mark Stream

static const int64_t kDebounce = 150 * NSEC_PER_MSEC;
static const int64_t kPollInterval = 2 * NSEC_PER_SEC;

static dispatch_source_t g_debounce;

static void nms_scheduleSnapshot(void) {
    dispatch_source_set_timer(g_debounce,
                              dispatch_time(DISPATCH_TIME_NOW, kDebounce),
                              DISPATCH_TIME_FOREVER, 10 * NSEC_PER_MSEC);
}

void nubrix_sources_stream(void) {
    nms_load();
    // Upstream stream.m installs SIGINT/SIGTERM handlers that stop a run loop
    // this function does not run; restore default termination.
    signal(SIGINT, SIG_DFL);
    signal(SIGTERM, SIG_DFL);
    signal(SIGPIPE, SIG_DFL);

    pid_t parent = getppid();
    if (parent == 1)
        exit(0);

    g_callbackQueue = dispatch_queue_create("nubrix.media-sources.callbacks",
                                            DISPATCH_QUEUE_SERIAL);
    g_workQueue = dispatch_queue_create("nubrix.media-sources.work",
                                        DISPATCH_QUEUE_SERIAL);
    g_artwork = [NSMutableDictionary dictionary];

    dispatch_source_t parentExit = dispatch_source_create(
        DISPATCH_SOURCE_TYPE_PROC, (uintptr_t)parent, DISPATCH_PROC_EXIT,
        g_workQueue);
    dispatch_source_set_event_handler(parentExit, ^{
      exit(0);
    });
    dispatch_resume(parentExit);
    // The parent may have exited before the source was armed.
    if (getppid() != parent)
        exit(0);

    g_debounce =
        dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, g_workQueue);
    dispatch_source_set_event_handler(g_debounce, ^{
      dispatch_source_set_timer(g_debounce, DISPATCH_TIME_FOREVER, 0, 0);
      nms_emitSnapshot();
    });
    dispatch_source_set_timer(g_debounce, DISPATCH_TIME_FOREVER, 0, 0);
    dispatch_resume(g_debounce);

    dispatch_source_t poll =
        dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER, 0, 0, g_workQueue);
    dispatch_source_set_event_handler(poll, ^{
      nms_emitSnapshot();
    });
    dispatch_source_set_timer(poll, DISPATCH_TIME_NOW, kPollInterval,
                              100 * NSEC_PER_MSEC);
    dispatch_resume(poll);

    void (^changed)(NSNotification *) = ^(NSNotification *note) {
      nms_scheduleSnapshot();
    };
    NSArray<NSString *> *names = @[
        @"kMRMediaRemoteNowPlayingInfoDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationIsPlayingDidChangeNotification",
        @"kMRMediaRemoteNowPlayingApplicationClientStateDidChange",
        @"kMRMediaRemoteNowPlayingPlayerDidChange",
        @"kMRMediaRemoteActivePlayerPathsDidChange",
        @"kMRMediaRemotePlayerNowPlayingInfoDidChangeNotification",
        @"kMRMediaRemotePlayerIsPlayingDidChangeNotification",
        @"kMRMediaRemotePlayerStateDidChange",
    ];
    for (NSString *name in names)
        [NSNotificationCenter.defaultCenter addObserverForName:name
                                                        object:nil
                                                         queue:nil
                                                    usingBlock:changed];
    MR.registerForNotifications(g_callbackQueue);

    dispatch_main();
}

void nubrix_sources_stream_env(void) { nubrix_sources_stream(); }
