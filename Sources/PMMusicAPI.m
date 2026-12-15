#import "PMMusicAPI.h"
#import "PMHTTPClient.h"
#import "PMSettings.h"
#import "PMCacheManager.h"

@implementation PMMusicAPI

+ (PMMusicAPI *)sharedAPI {
    static PMMusicAPI *instance = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        instance = [[PMMusicAPI alloc] init];
    });
    return instance;
}

- (NSDictionary *)neteaseHeaders {
    return [NSDictionary dictionaryWithObjectsAndKeys:
            @"http://music.163.com/", @"Referer",
            @"appver=2.0.2", @"Cookie",
            nil];
}

- (NSString *)cleanString:(id)val {
    if (!val || [val isKindOfClass:[NSNull class]]) return @"";
    if ([val isKindOfClass:[NSString class]]) return val;
    if ([val isKindOfClass:[NSNumber class]]) return [val stringValue];
    return @"";
}

#pragma mark - Search Tracks

- (void)searchTracks:(NSString *)keyword
                page:(NSInteger)page
              source:(PMAPISource)source
          completion:(void (^)(NSArray *tracks, NSError *error))completion {
    NSString *kw = PMURLEncode(keyword);
    if (source == PMAPISourceKuwo) {
        NSString *base = [PMSettings sharedSettings].kuwoBaseURL;
        NSString *url = [NSString stringWithFormat:@"%@/kuwo/search/searchMusicBykeyWord?key=%@&pn=%ld&rn=20",
                         base, kw, (long)page];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *data = [json objectForKey:@"data"];
                NSArray *list = [data isKindOfClass:[NSDictionary class]] ? [data objectForKey:@"list"] : nil;
                if ([list isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in list) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceKuwo;
                        t.trackId = [self cleanString:[item objectForKey:@"rid"]];
                        t.kuwoRid = t.trackId;
                        t.title = [self cleanString:[item objectForKey:@"name"]];
                        t.artist = [self cleanString:[item objectForKey:@"artist"]];
                        t.artistId = [self cleanString:[item objectForKey:@"artistid"]];
                        t.album = [self cleanString:[item objectForKey:@"album"]];
                        t.albumId = [self cleanString:[item objectForKey:@"albumid"]];
                        t.coverURL = PMToHTTPURL([self cleanString:[item objectForKey:@"pic"]]);
                        id dur = [item objectForKey:@"duration"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? [dur doubleValue] : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    } else if (source == PMAPISourceNetease) {
        NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
        NSInteger offset = (page - 1) * 20;
        NSString *url = [NSString stringWithFormat:@"%@/api/search/get?s=%@&type=1&limit=20&offset=%ld",
                         base, kw, (long)offset];
        [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *result = [json objectForKey:@"result"];
                NSArray *songs = [result isKindOfClass:[NSDictionary class]] ? [result objectForKey:@"songs"] : nil;
                if ([songs isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *s in songs) {
                        if (![s isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceNetease;
                        t.trackId = [self cleanString:[s objectForKey:@"id"]];
                        t.title = [self cleanString:[s objectForKey:@"name"]];
                        NSArray *artists = [s objectForKey:@"artists"];
                        if ([artists isKindOfClass:[NSArray class]] && artists.count > 0) {
                            NSDictionary *a0 = [artists objectAtIndex:0];
                            t.artist = [self cleanString:[a0 objectForKey:@"name"]];
                            t.artistId = [self cleanString:[a0 objectForKey:@"id"]];
                        }
                        NSDictionary *alb = [s objectForKey:@"album"];
                        if ([alb isKindOfClass:[NSDictionary class]]) {
                            t.album = [self cleanString:[alb objectForKey:@"name"]];
                            t.albumId = [self cleanString:[alb objectForKey:@"id"]];
                            NSString *pic = [self cleanString:[alb objectForKey:@"picUrl"]];
                            if (pic.length == 0) {
                                NSDictionary *a0 = ([artists isKindOfClass:[NSArray class]] && artists.count > 0) ? [artists objectAtIndex:0] : nil;
                                pic = [self cleanString:[a0 objectForKey:@"img1v1Url"]];
                            }
                            t.coverURL = PMToHTTPURL(pic);
                        }
                        id dur = [s objectForKey:@"duration"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    } else if (source == PMAPISourceKugou) {
        NSString *url = [NSString stringWithFormat:@"http://mobilecdn.kugou.com/api/v3/search/song?format=json&keyword=%@&page=%ld&pagesize=20&showtype=1",
                         kw, (long)page];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *data = [json objectForKey:@"data"];
                NSArray *info = [data isKindOfClass:[NSDictionary class]] ? [data objectForKey:@"info"] : nil;
                if ([info isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in info) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceKugou;
                        t.kugouHash = [self cleanString:[item objectForKey:@"hash"]];
                        t.trackId = t.kugouHash;
                        t.title = [self cleanString:[item objectForKey:@"songname"]];
                        t.artist = [self cleanString:[item objectForKey:@"singername"]];
                        t.album = [self cleanString:[item objectForKey:@"album_name"]];
                        t.albumId = [self cleanString:[item objectForKey:@"album_id"]];
                        id dur = [item objectForKey:@"duration"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? [dur doubleValue] : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    } else {
        // iTunes CN Storefront (China mainland CDN friendly)
        NSString *url = [NSString stringWithFormat:@"http://itunes.apple.com/search?term=%@&country=cn&media=music&entity=song&limit=25", kw];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *results = [json objectForKey:@"results"];
                if ([results isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in results) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceITunes;
                        t.trackId = [self cleanString:[item objectForKey:@"trackId"]];
                        t.title = [self cleanString:[item objectForKey:@"trackName"]];
                        t.artist = [self cleanString:[item objectForKey:@"artistName"]];
                        t.artistId = [self cleanString:[item objectForKey:@"artistId"]];
                        t.album = [self cleanString:[item objectForKey:@"collectionName"]];
                        t.albumId = [self cleanString:[item objectForKey:@"collectionId"]];
                        NSString *art = [self cleanString:[item objectForKey:@"artworkUrl100"]];
                        art = [art stringByReplacingOccurrencesOfString:@"100x100bb" withString:@"300x300bb"];
                        t.coverURL = PMToHTTPURL(art);
                        id dur = [item objectForKey:@"trackTimeMillis"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    }
}

#pragma mark - Search Artists

- (void)searchArtists:(NSString *)keyword
                 page:(NSInteger)page
               source:(PMAPISource)source
           completion:(void (^)(NSArray *artists, NSError *error))completion {
    NSString *kw = PMURLEncode(keyword);
    if (source == PMAPISourceNetease) {
        NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
        NSInteger offset = (page - 1) * 20;
        NSString *url = [NSString stringWithFormat:@"%@/api/search/get?s=%@&type=100&limit=20&offset=%ld",
                         base, kw, (long)offset];
        [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *res = [json objectForKey:@"result"];
                NSArray *arr = [res isKindOfClass:[NSDictionary class]] ? [res objectForKey:@"artists"] : nil;
                if ([arr isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in arr) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMArtist *a = [[PMArtist alloc] init];
                        a.source = PMAPISourceNetease;
                        a.artistId = [self cleanString:[item objectForKey:@"id"]];
                        a.name = [self cleanString:[item objectForKey:@"name"]];
                        a.avatarURL = PMToHTTPURL([self cleanString:[item objectForKey:@"picUrl"]]);
                        if (a.avatarURL.length == 0) a.avatarURL = PMToHTTPURL([self cleanString:[item objectForKey:@"img1v1Url"]]);
                        a.albumCount = [[item objectForKey:@"albumSize"] integerValue];
                        if (a.name.length > 0) [list addObject:a];
                    }
                }
            }
            if (completion) completion(list, error);
        }];
    } else if (source == PMAPISourceITunes) {
        NSString *url = [NSString stringWithFormat:@"http://itunes.apple.com/search?term=%@&country=cn&media=music&entity=musicArtist&limit=20", kw];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *arr = [json objectForKey:@"results"];
                if ([arr isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in arr) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMArtist *a = [[PMArtist alloc] init];
                        a.source = PMAPISourceITunes;
                        a.artistId = [self cleanString:[item objectForKey:@"artistId"]];
                        a.name = [self cleanString:[item objectForKey:@"artistName"]];
                        a.bio = [self cleanString:[item objectForKey:@"primaryGenreName"]];
                        if (a.name.length > 0) [list addObject:a];
                    }
                }
            }
            if (completion) completion(list, error);
        }];
    } else {
        // Kuwo & Kugou: derive distinct artists from track search so it always works cleanly
        [self searchTracks:keyword page:1 source:source completion:^(NSArray *tracks, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            NSMutableSet *seen = [NSMutableSet set];
            for (PMTrack *t in tracks) {
                if (t.artist.length == 0 || [seen containsObject:t.artist]) continue;
                [seen addObject:t.artist];
                PMArtist *a = [[PMArtist alloc] init];
                a.source = source;
                a.artistId = t.artistId.length > 0 ? t.artistId : t.artist;
                a.name = t.artist;
                a.avatarURL = t.coverURL;
                [list addObject:a];
            }
            if (completion) completion(list, error);
        }];
    }
}

#pragma mark - Search Albums

- (void)searchAlbums:(NSString *)keyword
                page:(NSInteger)page
              source:(PMAPISource)source
          completion:(void (^)(NSArray *albums, NSError *error))completion {
    NSString *kw = PMURLEncode(keyword);
    if (source == PMAPISourceNetease) {
        NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
        NSInteger offset = (page - 1) * 20;
        NSString *url = [NSString stringWithFormat:@"%@/api/search/get?s=%@&type=10&limit=20&offset=%ld",
                         base, kw, (long)offset];
        [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *res = [json objectForKey:@"result"];
                NSArray *arr = [res isKindOfClass:[NSDictionary class]] ? [res objectForKey:@"albums"] : nil;
                if ([arr isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in arr) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMAlbum *al = [[PMAlbum alloc] init];
                        al.source = PMAPISourceNetease;
                        al.albumId = [self cleanString:[item objectForKey:@"id"]];
                        al.title = [self cleanString:[item objectForKey:@"name"]];
                        NSDictionary *art = [item objectForKey:@"artist"];
                        if ([art isKindOfClass:[NSDictionary class]]) {
                            al.artist = [self cleanString:[art objectForKey:@"name"]];
                            al.artistId = [self cleanString:[art objectForKey:@"id"]];
                        }
                        al.coverURL = PMToHTTPURL([self cleanString:[item objectForKey:@"picUrl"]]);
                        al.trackCount = [[item objectForKey:@"size"] integerValue];
                        if (al.title.length > 0) [list addObject:al];
                    }
                }
            }
            if (completion) completion(list, error);
        }];
    } else if (source == PMAPISourceITunes) {
        NSString *url = [NSString stringWithFormat:@"http://itunes.apple.com/search?term=%@&country=cn&media=music&entity=album&limit=20", kw];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *arr = [json objectForKey:@"results"];
                if ([arr isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in arr) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        PMAlbum *al = [[PMAlbum alloc] init];
                        al.source = PMAPISourceITunes;
                        al.albumId = [self cleanString:[item objectForKey:@"collectionId"]];
                        al.title = [self cleanString:[item objectForKey:@"collectionName"]];
                        al.artist = [self cleanString:[item objectForKey:@"artistName"]];
                        al.artistId = [self cleanString:[item objectForKey:@"artistId"]];
                        NSString *art = [self cleanString:[item objectForKey:@"artworkUrl100"]];
                        al.coverURL = PMToHTTPURL([art stringByReplacingOccurrencesOfString:@"100x100bb" withString:@"300x300bb"]);
                        al.trackCount = [[item objectForKey:@"trackCount"] integerValue];
                        NSString *rel = [self cleanString:[item objectForKey:@"releaseDate"]];
                        al.publishDate = rel.length >= 10 ? [rel substringToIndex:10] : rel;
                        if (al.title.length > 0) [list addObject:al];
                    }
                }
            }
            if (completion) completion(list, error);
        }];
    } else {
        [self searchTracks:keyword page:1 source:source completion:^(NSArray *tracks, NSError *error) {
            NSMutableArray *list = [NSMutableArray array];
            NSMutableSet *seen = [NSMutableSet set];
            for (PMTrack *t in tracks) {
                if (t.album.length == 0 || [seen containsObject:t.album]) continue;
                [seen addObject:t.album];
                PMAlbum *al = [[PMAlbum alloc] init];
                al.source = source;
                al.albumId = t.albumId.length > 0 ? t.albumId : t.album;
                al.title = t.album;
                al.artist = t.artist;
                al.artistId = t.artistId;
                al.coverURL = t.coverURL;
                [list addObject:al];
            }
            if (completion) completion(list, error);
        }];
    }
}

#pragma mark - Primary Kuwo Playback Bridge

- (void)fetchKuwoStreamURLForRid:(NSString *)rid completion:(void (^)(NSString *url, NSError *error))completion {
    NSString *base = [PMSettings sharedSettings].kuwoBaseURL;
    NSString *br = [PMSettings sharedSettings].bitrate ?: @"128kmp3";
    NSString *url = [NSString stringWithFormat:@"%@/kuwo/url?mid=%@&type=music&br=%@", base, PMURLEncode(rid), br];
    [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
        NSString *realURL = nil;
        if ([json isKindOfClass:[NSDictionary class]]) {
            NSDictionary *data = [json objectForKey:@"data"];
            if ([data isKindOfClass:[NSDictionary class]]) {
                realURL = PMToHTTPURL([self cleanString:[data objectForKey:@"url"]]);
            } else if ([[json objectForKey:@"url"] isKindOfClass:[NSString class]]) {
                realURL = PMToHTTPURL([json objectForKey:@"url"]);
            }
        }
        if (completion) completion(realURL, error);
    }];
}

- (void)resolvePlayURLForTrack:(PMTrack *)track
                    completion:(void (^)(NSString *playURL, BOOL isLocalFile, NSError *error))completion {
    if (!track) {
        if (completion) completion(nil, NO, nil);
        return;
    }

    // 1. Offline local MP3 cache takes top priority (zero network, maximum battery savings)
    if ([[PMCacheManager sharedManager] isTrackCached:track]) {
        NSString *localPath = [[PMCacheManager sharedManager] cachedAudioPathForTrack:track];
        if (completion) completion(localPath, YES, nil);
        return;
    }

    // 2. Direct Kuwo RID or previously bridged RID
    NSString *rid = track.kuwoRid;
    if (rid.length == 0) {
        rid = [[PMCacheManager sharedManager] bridgedKuwoRidForTrackKey:[track uniqueKey]];
        if (rid.length > 0) track.kuwoRid = rid;
    }

    if (rid.length > 0) {
        [self fetchKuwoStreamURLForRid:rid completion:^(NSString *url, NSError *error) {
            if (url.length > 0) {
                track.playURL = url;
                if (completion) completion(url, NO, nil);
            } else {
                if (completion) completion(nil, NO, error);
            }
        }];
        return;
    }

    // 3. Bridge non-Kuwo track (NetEase / Kugou / iTunes) to primary Kuwo playback API
    NSString *query = [NSString stringWithFormat:@"%@ %@", track.title ?: @"", track.artist ?: @""];
    [self searchTracks:query page:1 source:PMAPISourceKuwo completion:^(NSArray *candidates, NSError *error) {
        if (candidates.count == 0) {
            if (completion) completion(nil, NO, error);
            return;
        }
        PMTrack *best = [candidates objectAtIndex:0];
        NSString *targetTitle = [track.title lowercaseString] ?: @"";
        NSString *targetArtist = [track.artist lowercaseString] ?: @"";
        NSInteger bestScore = -1;
        for (PMTrack *cand in candidates) {
            NSInteger score = 0;
            NSString *ct = [cand.title lowercaseString] ?: @"";
            NSString *ca = [cand.artist lowercaseString] ?: @"";
            if ([ct isEqualToString:targetTitle]) score += 10;
            else if ([ct rangeOfString:targetTitle].location != NSNotFound) score += 5;
            if (targetArtist.length > 0 && [ca rangeOfString:targetArtist].location != NSNotFound) score += 6;
            if (score > bestScore) {
                bestScore = score;
                best = cand;
            }
        }
        track.kuwoRid = best.kuwoRid;
        if (track.coverURL.length == 0 && best.coverURL.length > 0) {
            track.coverURL = best.coverURL;
        }
        [[PMCacheManager sharedManager] saveBridgedKuwoRid:best.kuwoRid forTrackKey:[track uniqueKey]];
        [self fetchKuwoStreamURLForRid:best.kuwoRid completion:^(NSString *url, NSError *err) {
            track.playURL = url;
            if (completion) completion(url, NO, err);
        }];
    }];
}

#pragma mark - Lyrics + Translation API

- (void)fetchNeteaseLyricsForId:(NSString *)songId completion:(void (^)(NSArray *lines))completion {
    NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
    NSString *url = [NSString stringWithFormat:@"%@/api/song/lyric?id=%@&lv=1&tv=1", base, PMURLEncode(songId)];
    [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
        if (![json isKindOfClass:[NSDictionary class]]) {
            if (completion) completion(nil);
            return;
        }
        NSDictionary *lrcDict = [json objectForKey:@"lrc"];
        NSDictionary *tlrcDict = [json objectForKey:@"tlyric"];
        NSString *lrc = [lrcDict isKindOfClass:[NSDictionary class]] ? [self cleanString:[lrcDict objectForKey:@"lyric"]] : @"";
        NSString *tlrc = [tlrcDict isKindOfClass:[NSDictionary class]] ? [self cleanString:[tlrcDict objectForKey:@"lyric"]] : @"";
        NSArray *parsed = [PMMusicAPI parseLRC:lrc translationLRC:tlrc];
        if (completion) completion(parsed);
    }];
}

- (void)fetchKuwoLyricsForRid:(NSString *)rid completion:(void (^)(NSArray *lines))completion {
    NSString *url = [NSString stringWithFormat:@"http://m.kuwo.cn/newh5/singles/songinfoandlrc?musicId=%@", PMURLEncode(rid)];
    [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
        NSMutableArray *lines = [NSMutableArray array];
        if ([json isKindOfClass:[NSDictionary class]]) {
            NSDictionary *data = [json objectForKey:@"data"];
            NSArray *lrclist = [data isKindOfClass:[NSDictionary class]] ? [data objectForKey:@"lrclist"] : nil;
            if ([lrclist isKindOfClass:[NSArray class]]) {
                for (NSDictionary *item in lrclist) {
                    if (![item isKindOfClass:[NSDictionary class]]) continue;
                    PMLyricLine *l = [[PMLyricLine alloc] init];
                    l.time = [[self cleanString:[item objectForKey:@"time"]] doubleValue];
                    l.text = [self cleanString:[item objectForKey:@"lineLyric"]];
                    if (l.text.length > 0) [lines addObject:l];
                }
            }
        }
        if (completion) completion(lines.count > 0 ? lines : nil);
    }];
}

- (void)fetchKugouLyricsForTrack:(PMTrack *)track completion:(void (^)(NSArray *lines))completion {
    NSString *kw = PMURLEncode([NSString stringWithFormat:@"%@-%@", track.title ?: @"", track.artist ?: @""]);
    NSString *searchURL = [NSString stringWithFormat:@"http://krcs.kugou.com/search?ver=1&man=yes&client=mobi&keyword=%@", kw];
    [[PMHTTPClient sharedClient] GETJSON:searchURL headers:nil completion:^(id json, NSError *error) {
        if (![json isKindOfClass:[NSDictionary class]]) {
            if (completion) completion(nil);
            return;
        }
        NSArray *cands = [json objectForKey:@"candidates"];
        if (![cands isKindOfClass:[NSArray class]] || cands.count == 0) {
            if (completion) completion(nil);
            return;
        }
        NSDictionary *first = [cands objectAtIndex:0];
        NSString *cid = [self cleanString:[first objectForKey:@"id"]];
        NSString *key = [self cleanString:[first objectForKey:@"accesskey"]];
        NSString *dlURL = [NSString stringWithFormat:@"http://lyrics.kugou.com/download?ver=1&client=pc&id=%@&accesskey=%@&fmt=lrc&charset=utf8", cid, key];
        [[PMHTTPClient sharedClient] GETJSON:dlURL headers:nil completion:^(id dlJson, NSError *err) {
            if (![dlJson isKindOfClass:[NSDictionary class]]) {
                if (completion) completion(nil);
                return;
            }
            NSString *b64 = [self cleanString:[dlJson objectForKey:@"content"]];
            NSData *raw = PMBase64Decode(b64);
            NSString *lrcText = raw ? [[NSString alloc] initWithData:raw encoding:NSUTF8StringEncoding] : @"";
            NSArray *parsed = [PMMusicAPI parseLRC:lrcText translationLRC:nil];
            if (completion) completion(parsed);
        }];
    }];
}

- (void)fetchLyricsForTrack:(PMTrack *)track
                 completion:(void (^)(NSArray *lyricLines, NSError *error))completion {
    if (!track) {
        if (completion) completion(nil, nil);
        return;
    }

    // 1. Offline lyrics cache
    NSArray *cached = [[PMCacheManager sharedManager] cachedLyricsForTrack:track];
    if (cached.count > 0) {
        if (completion) completion(cached, nil);
        return;
    }

    PMAPISource lyricSrc = [PMSettings sharedSettings].lyricSource;
    void (^finishBlock)(NSArray *) = ^(NSArray *lines) {
        if (lines.count > 0) {
            [[PMCacheManager sharedManager] saveLyrics:lines forTrack:track];
            if (completion) completion(lines, nil);
            return;
        }
        // Automatic fallback to Kuwo lyrics if primary lyric source returned empty
        if (lyricSrc != PMAPISourceKuwo && track.kuwoRid.length > 0) {
            [self fetchKuwoLyricsForRid:track.kuwoRid completion:^(NSArray *fallbackLines) {
                if (fallbackLines.count > 0) {
                    [[PMCacheManager sharedManager] saveLyrics:fallbackLines forTrack:track];
                }
                if (completion) completion(fallbackLines, nil);
            }];
        } else {
            if (completion) completion(nil, nil);
        }
    };

    if (lyricSrc == PMAPISourceNetease) {
        if (track.source == PMAPISourceNetease && track.trackId.length > 0) {
            [self fetchNeteaseLyricsForId:track.trackId completion:finishBlock];
        } else {
            // Cross-match on NetEase to get synced original + Chinese translation (tlyric)
            NSString *q = [NSString stringWithFormat:@"%@ %@", track.title ?: @"", track.artist ?: @""];
            [self searchTracks:q page:1 source:PMAPISourceNetease completion:^(NSArray *tracks, NSError *error) {
                if (tracks.count > 0) {
                    PMTrack *match = [tracks objectAtIndex:0];
                    [self fetchNeteaseLyricsForId:match.trackId completion:finishBlock];
                } else {
                    finishBlock(nil);
                }
            }];
        }
    } else if (lyricSrc == PMAPISourceKugou) {
        [self fetchKugouLyricsForTrack:track completion:finishBlock];
    } else {
        if (track.kuwoRid.length > 0) {
            [self fetchKuwoLyricsForRid:track.kuwoRid completion:finishBlock];
        } else {
            NSString *q = [NSString stringWithFormat:@"%@ %@", track.title ?: @"", track.artist ?: @""];
            [self searchTracks:q page:1 source:PMAPISourceKuwo completion:^(NSArray *tracks, NSError *error) {
                if (tracks.count > 0) {
                    PMTrack *m = [tracks objectAtIndex:0];
                    [self fetchKuwoLyricsForRid:m.kuwoRid completion:finishBlock];
                } else {
                    finishBlock(nil);
                }
            }];
        }
    }
}

#pragma mark - Artist Works Page (歌手作品主页)

- (void)fetchArtistWorks:(PMArtist *)artist
              completion:(void (^)(PMArtist *updatedArtist, NSArray *topTracks, NSArray *albums, NSError *error))completion {
    if (!artist) {
        if (completion) completion(nil, nil, nil, nil);
        return;
    }

    PMAPISource targetSrc = artist.source;
    // If artist came from a track with no artistId, route via user's preferred Artist Source
    if (artist.artistId.length == 0) {
        targetSrc = [PMSettings sharedSettings].artistSource;
    }

    if (targetSrc == PMAPISourceNetease && artist.artistId.length > 0) {
        NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
        NSString *url = [NSString stringWithFormat:@"%@/api/artist/%@", base, PMURLEncode(artist.artistId)];
        [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *artDict = [json objectForKey:@"artist"];
                if ([artDict isKindOfClass:[NSDictionary class]]) {
                    NSString *pic = PMToHTTPURL([self cleanString:[artDict objectForKey:@"picUrl"]]);
                    if (pic.length > 0) artist.avatarURL = pic;
                    artist.bio = [self cleanString:[artDict objectForKey:@"briefDesc"]];
                    artist.albumCount = [[artDict objectForKey:@"albumSize"] integerValue];
                    artist.songCount = [[artDict objectForKey:@"musicSize"] integerValue];
                }
                NSArray *hot = [json objectForKey:@"hotSongs"];
                if ([hot isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *s in hot) {
                        if (![s isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceNetease;
                        t.trackId = [self cleanString:[s objectForKey:@"id"]];
                        t.title = [self cleanString:[s objectForKey:@"name"]];
                        t.artist = artist.name;
                        t.artistId = artist.artistId;
                        NSDictionary *alb = [s objectForKey:@"album"];
                        if ([alb isKindOfClass:[NSDictionary class]]) {
                            t.album = [self cleanString:[alb objectForKey:@"name"]];
                            t.albumId = [self cleanString:[alb objectForKey:@"id"]];
                            t.coverURL = PMToHTTPURL([self cleanString:[alb objectForKey:@"picUrl"]]);
                        }
                        id dur = [s objectForKey:@"duration"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            // Also fetch artist albums
            NSString *albURL = [NSString stringWithFormat:@"%@/api/artist/albums/%@?limit=20&offset=0", base, PMURLEncode(artist.artistId)];
            [[PMHTTPClient sharedClient] GETJSON:albURL headers:[self neteaseHeaders] completion:^(id aJson, NSError *aErr) {
                NSMutableArray *albums = [NSMutableArray array];
                if ([aJson isKindOfClass:[NSDictionary class]]) {
                    NSArray *hotAlbums = [aJson objectForKey:@"hotAlbums"];
                    if ([hotAlbums isKindOfClass:[NSArray class]]) {
                        for (NSDictionary *item in hotAlbums) {
                            if (![item isKindOfClass:[NSDictionary class]]) continue;
                            PMAlbum *al = [[PMAlbum alloc] init];
                            al.source = PMAPISourceNetease;
                            al.albumId = [self cleanString:[item objectForKey:@"id"]];
                            al.title = [self cleanString:[item objectForKey:@"name"]];
                            al.artist = artist.name;
                            al.artistId = artist.artistId;
                            al.coverURL = PMToHTTPURL([self cleanString:[item objectForKey:@"picUrl"]]);
                            al.trackCount = [[item objectForKey:@"size"] integerValue];
                            if (al.title.length > 0) [albums addObject:al];
                        }
                    }
                }
                if (completion) completion(artist, tracks, albums, error);
            }];
        }];
    } else if (targetSrc == PMAPISourceITunes && artist.artistId.length > 0) {
        NSString *url = [NSString stringWithFormat:@"http://itunes.apple.com/lookup?id=%@&country=cn&entity=song&limit=30", PMURLEncode(artist.artistId)];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            NSMutableArray *albums = [NSMutableArray array];
            NSMutableSet *seenAlb = [NSMutableSet set];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *res = [json objectForKey:@"results"];
                if ([res isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in res) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        NSString *kind = [self cleanString:[item objectForKey:@"wrapperType"]];
                        if ([kind isEqualToString:@"track"]) {
                            PMTrack *t = [[PMTrack alloc] init];
                            t.source = PMAPISourceITunes;
                            t.trackId = [self cleanString:[item objectForKey:@"trackId"]];
                            t.title = [self cleanString:[item objectForKey:@"trackName"]];
                            t.artist = [self cleanString:[item objectForKey:@"artistName"]];
                            t.artistId = artist.artistId;
                            t.album = [self cleanString:[item objectForKey:@"collectionName"]];
                            t.albumId = [self cleanString:[item objectForKey:@"collectionId"]];
                            NSString *art = [self cleanString:[item objectForKey:@"artworkUrl100"]];
                            t.coverURL = PMToHTTPURL([art stringByReplacingOccurrencesOfString:@"100x100bb" withString:@"300x300bb"]);
                            if (artist.avatarURL.length == 0) artist.avatarURL = t.coverURL;
                            id dur = [item objectForKey:@"trackTimeMillis"];
                            t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                            if (t.title.length > 0) [tracks addObject:t];

                            if (t.albumId.length > 0 && ![seenAlb containsObject:t.albumId]) {
                                [seenAlb addObject:t.albumId];
                                PMAlbum *al = [[PMAlbum alloc] init];
                                al.source = PMAPISourceITunes;
                                al.albumId = t.albumId;
                                al.title = t.album;
                                al.artist = t.artist;
                                al.artistId = artist.artistId;
                                al.coverURL = t.coverURL;
                                [albums addObject:al];
                            }
                        }
                    }
                }
            }
            if (completion) completion(artist, tracks, albums, error);
        }];
    } else {
        // Fallback: Search artist works by name on preferred Artist Source (Kuwo / Kugou / NetEase / iTunes)
        PMAPISource fallbackSrc = [PMSettings sharedSettings].artistSource;
        [self searchTracks:artist.name page:1 source:fallbackSrc completion:^(NSArray *tracks, NSError *error) {
            NSMutableArray *albums = [NSMutableArray array];
            NSMutableSet *seen = [NSMutableSet set];
            for (PMTrack *t in tracks) {
                if (artist.avatarURL.length == 0 && t.coverURL.length > 0) artist.avatarURL = t.coverURL;
                if (t.album.length > 0 && ![seen containsObject:t.album]) {
                    [seen addObject:t.album];
                    PMAlbum *al = [[PMAlbum alloc] init];
                    al.source = fallbackSrc;
                    al.albumId = t.albumId.length > 0 ? t.albumId : t.album;
                    al.title = t.album;
                    al.artist = t.artist;
                    al.coverURL = t.coverURL;
                    [albums addObject:al];
                }
            }
            if (completion) completion(artist, tracks, albums, error);
        }];
    }
}

#pragma mark - Album Tracks

- (void)fetchAlbumTracks:(PMAlbum *)album
              completion:(void (^)(NSArray *tracks, NSError *error))completion {
    if (!album) {
        if (completion) completion(nil, nil);
        return;
    }

    if (album.source == PMAPISourceNetease && album.albumId.length > 0) {
        NSString *base = [PMSettings sharedSettings].neteaseBaseURL;
        NSString *url = [NSString stringWithFormat:@"%@/api/album/%@", base, PMURLEncode(album.albumId)];
        [[PMHTTPClient sharedClient] GETJSON:url headers:[self neteaseHeaders] completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSDictionary *alb = [json objectForKey:@"album"];
                NSArray *songs = [alb isKindOfClass:[NSDictionary class]] ? [alb objectForKey:@"songs"] : nil;
                if ([songs isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *s in songs) {
                        if (![s isKindOfClass:[NSDictionary class]]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceNetease;
                        t.trackId = [self cleanString:[s objectForKey:@"id"]];
                        t.title = [self cleanString:[s objectForKey:@"name"]];
                        t.artist = album.artist;
                        t.artistId = album.artistId;
                        t.album = album.title;
                        t.albumId = album.albumId;
                        t.coverURL = album.coverURL;
                        id dur = [s objectForKey:@"duration"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    } else if (album.source == PMAPISourceITunes && album.albumId.length > 0) {
        NSString *url = [NSString stringWithFormat:@"http://itunes.apple.com/lookup?id=%@&country=cn&entity=song", PMURLEncode(album.albumId)];
        [[PMHTTPClient sharedClient] GETJSON:url headers:nil completion:^(id json, NSError *error) {
            NSMutableArray *tracks = [NSMutableArray array];
            if ([json isKindOfClass:[NSDictionary class]]) {
                NSArray *res = [json objectForKey:@"results"];
                if ([res isKindOfClass:[NSArray class]]) {
                    for (NSDictionary *item in res) {
                        if (![item isKindOfClass:[NSDictionary class]]) continue;
                        if (![[self cleanString:[item objectForKey:@"wrapperType"]] isEqualToString:@"track"]) continue;
                        PMTrack *t = [[PMTrack alloc] init];
                        t.source = PMAPISourceITunes;
                        t.trackId = [self cleanString:[item objectForKey:@"trackId"]];
                        t.title = [self cleanString:[item objectForKey:@"trackName"]];
                        t.artist = [self cleanString:[item objectForKey:@"artistName"]];
                        t.artistId = [self cleanString:[item objectForKey:@"artistId"]];
                        t.album = album.title;
                        t.albumId = album.albumId;
                        t.coverURL = album.coverURL;
                        id dur = [item objectForKey:@"trackTimeMillis"];
                        t.duration = [dur respondsToSelector:@selector(doubleValue)] ? ([dur doubleValue] / 1000.0) : 0;
                        if (t.title.length > 0) [tracks addObject:t];
                    }
                }
            }
            if (completion) completion(tracks, error);
        }];
    } else {
        NSString *q = [NSString stringWithFormat:@"%@ %@", album.title ?: @"", album.artist ?: @""];
        [self searchTracks:q page:1 source:album.source completion:completion];
    }
}

#pragma mark - LRC Parser (Original + Translation timestamp alignment)

+ (NSDictionary *)parseSingleLRCMap:(NSString *)lrcText {
    NSMutableDictionary *map = [NSMutableDictionary dictionary];
    if (!lrcText.length) return map;
    NSArray *rawLines = [lrcText componentsSeparatedByCharactersInSet:[NSCharacterSet newlineCharacterSet]];
    for (NSString *raw in rawLines) {
        NSString *line = [raw stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
        if (line.length < 7 || [line characterAtIndex:0] != '[') continue;
        NSRange closeRange = [line rangeOfString:@"]"];
        if (closeRange.location == NSNotFound) continue;
        NSString *tag = [line substringWithRange:NSMakeRange(1, closeRange.location - 1)];
        NSArray *parts = [tag componentsSeparatedByString:@":"];
        if (parts.count != 2) continue;
        NSString *minStr = [parts objectAtIndex:0];
        NSString *secStr = [parts objectAtIndex:1];
        if (minStr.length == 0 || !isdigit([minStr characterAtIndex:0])) continue;
        double time = [minStr doubleValue] * 60.0 + [secStr doubleValue];
        NSString *content = [[line substringFromIndex:closeRange.location + 1] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
        if (content.length == 0) continue;
        // Key rounded to 0.1s bucket for clean original/translation alignment
        NSNumber *bucket = [NSNumber numberWithInteger:(NSInteger)round(time * 10.0)];
        [map setObject:[NSArray arrayWithObjects:[NSNumber numberWithDouble:time], content, nil] forKey:bucket];
    }
    return map;
}

+ (NSArray *)parseLRC:(NSString *)lrcText translationLRC:(NSString *)transLRC {
    NSDictionary *origMap = [self parseSingleLRCMap:lrcText];
    NSDictionary *transMap = [self parseSingleLRCMap:transLRC];
    if (origMap.count == 0) return nil;

    NSArray *sortedKeys = [[origMap allKeys] sortedArrayUsingSelector:@selector(compare:)];
    NSMutableArray *result = [NSMutableArray arrayWithCapacity:sortedKeys.count];
    for (NSNumber *key in sortedKeys) {
        NSArray *pair = [origMap objectForKey:key];
        PMLyricLine *l = [[PMLyricLine alloc] init];
        l.time = [[pair objectAtIndex:0] doubleValue];
        l.text = [pair objectAtIndex:1];

        NSArray *trPair = [transMap objectForKey:key];
        if (!trPair) {
            // Try +/- 0.1s tolerance for slightly offset translation timestamps
            trPair = [transMap objectForKey:[NSNumber numberWithInteger:[key integerValue] + 1]];
            if (!trPair) trPair = [transMap objectForKey:[NSNumber numberWithInteger:[key integerValue] - 1]];
        }
        if (trPair) {
            l.translation = [trPair objectAtIndex:1];
        }
        [result addObject:l];
    }
    return result;
}

@end
