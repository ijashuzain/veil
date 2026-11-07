# Global multi-audio embed and stream providers for Veil

## Which candidates have credible selectable-audio evidence?

### Takeaway

Research date: 2026-10-20. Ten candidates investigated. **No candidate achieved live verification of two selectable language tracks in this session.** VixSrc has the strongest repository-level evidence for actual alternate audio; Videasy has evidence of language-specific servers, a different capability. Remaining candidates are documented embed options or unresolved leads, not confirmed multi-audio providers.

Evidence labels: **Documented—primary** = provider's published documentation/site; **Documented—repository** = independent integration author's code/docs, not provider endorsement; **Live verified** = observation from isolated Chrome or HTTP fetch during this session; **Unverified** = not established. Ranking below is investigation priority for the audio requirement, not reliability or catalog size.

### Cited Findings

| Rank | Candidate and exact domain/docs | Movie / television inputs | Embed vs direct-stream evidence | Audio and regional evidence | Restrictions and observed availability |
|---|---|---|---|---|---|
| 1 | **VixSrc**: `https://vixsrc.to`; provider homepage/API fetch blocked. Independent [scraper docs](https://github.com/SimoneFelici/vixsrc-scraper), [integration code](https://github.com/Inside4ndroid/TMDB-Embed-API/blob/main/providers/vixsrc.js). | **Documented—repository:** TMDB movie `/api/movie/{id}`, TV `/api/tv/{id}/{season}/{episode}` returns an embed `src`; integration then retrieves that page. Direct `/movie/157336` was probed but did not establish route validity. IMDb input unverified. | Repository extracts tokenized HLS master from embed page. This is reverse-engineered access, not a verified public stream API contract. | **Strongest audio lead, still not live verified:** scraper documents `--audiolang` examples `ita`, `eng`, separately from `--sublang`; integration explicitly parses `#EXT-X-MEDIA:TYPE=AUDIO`, `LANGUAGE`, `NAME`. Parser capability alone does not prove a particular title contains two tracks. Italian/English lead; no Malayalam evidence. | **Live verified:** homepage/API HTTP 403; movie page Cloudflare verification. Repository uses Referer/User-Agent/Origin and expiring tokens. CDN CORS unverified. Important code limitation: `audioTracks` is parsed but never returned; master URL is retained. |
| 2 | **Videasy**: old `https://www.videasy.net`, `https://player.videasy.net`; independent repo points to `https://www.videasy.to/player` and `https://player.videasy.to/`. [Repository README](https://github.com/Trixjustbetter/videasy-nuvio), [extractor](https://github.com/Trixjustbetter/videasy-nuvio/blob/main/src/videasy/extractor.js). | **Documented—repository:** TMDB `getStreams(tmdbId, mediaType, season, episode)`, backend `tmdbId`, `seasonId`, `episodeId`. Probed `/movie/157336` on both player domains. Current primary movie/TV embed contract and IMDb acceptance unverified. | Repository resolves HLS/DASH/direct sources from `https://api.speedracelight.com`; encrypted source responses, short-lived seed. Not a supported public direct-stream API established by this research. | **Documented—repository:** Omen `/lamovie/sources-with-title` labeled Spanish; Raze `/superflix/sources-with-title` Portuguese; Neon prefers DASH. These are **server-language choices**, not evidence of multiple tracks in one manifest. No Malayalam evidence. | `.net` homepage/docs DNS/transport failures; `.to` homepage also failed. `.to` movie page returned “Videasy” via fetch, but isolated Chrome returned `ERR_HTTP_RESPONSE_CODE_FAILURE`; no manifest. Repository claims `.net` → `.to` migration and new Referer enforcement; another [integration](https://github.com/Inside4ndroid/TMDB-Embed-API/blob/main/providers/videasy.js) still sends `.net` headers. Conflict unresolved. |
| 3 | **VidNest**: `https://vidnest.fun`, inline [API documentation](https://vidnest.fun). | **Documented—primary:** TMDB `/movie/{id}`; `/tv/{id}/{season}/{episode}`. Anime uses AniList, `/anime/{id}/{episode}/{subOrDub}`. IMDb unverified. | Documented iframe embeds. Live playback exposed HLS, but no documented public direct-stream endpoint identified. | Primary anime example explicitly uses `/anime/154587/1/hindi`: **Hindi dub route**, not multi-track proof and not evidence for Hindi/Malayalam movie coverage. Interstellar default master had **zero alternate-audio declarations**. | **Live verified:** Interstellar master + media playlist HTTP 200 from `pwcloud.animanga.fun`, CORS allowed `https://vidnest.fun`. No API key in examples. Server selector documented: `lamda`, `primesrc`, `sigma`, `alfa`, `beta`, `gama`, `catflix`, `hexa`, `delta`; alternate servers not exhaustively tested. |
| 4 | **VidZee**: `https://vidzee.wtf/#api-docs`; embed host `https://player.vidzee.wtf`. [Primary docs](https://vidzee.wtf). | **Documented—primary:** TMDB `/embed/movie/{tmdb_id}`; `/embed/tv/{tmdb_id}/{season}/{episode}`; alternatives `/v2/embed/movie/...`, `/v2/embed/tv/...`. IMDb unverified. | Iframe player documented. “Media Data” and “Media Response” tabs are **watch-progress postMessage schema**, not stream URLs. Live HLS observed; no documented direct API found. | **Live verified:** Interstellar played; settings showed Server Dcloud, Speed, Subtitle style, Volume boost, Spatial audio, Video, Upscaler. Spatial audio is an effect, not language selection. Captured playlist was media-only, without `TYPE=AUDIO`; insufficient to prove no multi-audio elsewhere. No regional-audio evidence. | Captured HLS HTTP 200 from `cdn2.fastcloud.live`, `Access-Control-Allow-Origin: https://player.vidzee.wtf`. No auth in iframe examples. Homepage advertises minimal ads, not ad-free. Default source only tested; V2/other servers unverified. |
| 5 | **VidLink**: `https://vidlink.pro`, inline [documentation](https://vidlink.pro), [changelog](https://vidlink.pro/changelog). | **Documented—primary:** TMDB `/movie/{tmdbId}`; `/tv/{tmdbId}/{season}/{episode}`. Anime MyAnimeList `/anime/{MALid}/{number}/{subOrDub}`, optional `fallback=true`. IMDb unverified. | Iframe API; custom player or `player=jw`; public direct-stream API not identified. | Explicit sub/dub distinction is anime-source selection, **not proof of simultaneous selectable movie/TV language tracks**. No documented movie multi-audio parameter or Malayalam evidence found. | **Live verified:** `/movie/157336` displayed “We Couldn't Find This Content. Please check back another time.” No manifest captured. Docs include `fallback_url`, subtitle files, watch progress and player events. No API key in iframe examples; stream CORS unverified. |
| 6 | **VidFast**: `https://vidfast.pro/#docs`; current published embed domain **`https://vidfast.vc`**. Primary [site](https://vidfast.pro), [served documentation bundle](https://vidfast.pro/assets/index-DJ2HJMj7.js). | **Documented—primary bundle:** IMDb (with `tt` prefix) or TMDB `/movie/{id}`; `/tv/{id}/{season}/{episode}`. | Documented iframe API, server selection, progress/events. No supported direct-stream API identified. | No audio-language claim found in fetched docs bundle. `sub` means subtitle language. Multiple servers do not establish multiple audio tracks. Regional coverage unverified. | **Live verified:** static docs fetch succeeded, but Chrome homepage and `https://vidfast.vc/movie/157336` displayed Cloudflare “Sorry, you have been blocked.” No manifest. No API key in embed examples; CORS/auth details for underlying streams unknown. |
| 7 | **AutoEmbed**: verified documentation at **`https://autoembed.co`**; suggested `https://autoembed.cc` did not resolve. [Primary docs](https://autoembed.co). | **Documented—primary:** `/movie/imdb/{IMDB_ID}` or `/movie/tmdb/{TMDB_ID}`; `/tv/imdb/{IMDB_ID}-{season}-{episode}` or `/tv/tmdb/{TMDB_ID}-{season}-{episode}`. | All published “Direct Link” examples point to **HTML player/embed pages**, not media-file URLs. Aggregates third-party sources. | No genuine multi-audio claim or regional-language evidence found. | `.co` docs reachable; `.cc` Chrome `ERR_NAME_NOT_RESOLVED`. Shared ownership/current relationship between these domains unverified. No auth in examples. Actual playback, CORS and downstream availability unverified. |
| 8 | **2Embed**: `https://www.2embed.cc`, `https://www.2embed.skin` both listed as official by [primary page](https://2embed.cc). | **Documented—primary:** IMDb/TMDB `/embed/{id}`; TV `/embedtv/{id}&s={season}&e={episode}` (literal documented syntax); full-season `/embedtvfull/{id}`. | Iframe embeds; JSON `https://api.2embed.cc/movie`, `/tv`, `/season`, search/trending endpoints documented as **metadata**, not direct audio-bearing streams. | No multi-audio or Malayalam evidence found. Metadata language fields would not establish audio availability. | Homepage reachable; explicitly says it is “backing up all the movies and tv-series please bear with us.” Playback not tested; no API key in examples, CORS/auth of streams unknown. |
| 9 | **VidKing**: candidate `https://www.vidking.net` / `https://vidking.net`; attempted docs `https://vidking.net/docs`. Independent [Stremio integration README](https://github.com/MrrZed0/Stremio-Addon-With-VidKing-Player) corroborates provider name/domain. | Independent addon uses TMDB metadata; **current provider movie/TV embed routes and native IMDb support could not be verified**. Do not infer provider input support from addon metadata support. | Independent README describes links to VidKing, not a verified stable direct-stream API. | No citable genuine multi-audio evidence obtained. No language list or Malayalam evidence. | **Live verified:** homepage DNS failure in isolated Chrome; repeated HTTP transport failures. Third-party addon requires TMDB key for its metadata/search; that is not evidence VidKing itself requires a key. CORS/stream auth unknown. |
| 10 | **MultiEmbed**: candidate `https://multiembed.mov`. [Homepage](https://multiembed.mov), [attempted movie URL](https://multiembed.mov/?video_id=157336&tmdb=1), [attempted directstream route](https://multiembed.mov/directstream.php?video_id=157336&tmdb=1). | **Unverified:** `video_id` / `tmdb=1` routes were probes, not validated current documentation. TV syntax and IMDb support not established. | Whether `directstream.php` currently returns an iframe/player or raw media was not established. Do not label it a direct-media API based on its name. | No usable multi-audio or regional evidence; “Multi” in brand is not proof. | HTTP 403; isolated Chrome Cloudflare verification. No bypass attempted. Documentation, auth, CORS and title availability unresolved. |

### Inferences

- **Investigate VixSrc first** for genuine track switching: independent audio-language option plus actual HLS audio-tag parsing is stronger than generic “multi-language” advertising. Confidence remains repository-level until a master and two working tracks are captured.
- **Investigate Videasy second** if switching between dubbed sources is acceptable. Keep this capability separate from selecting alternate audio within the same stream.
- VidNest and VidZee are reachable playback candidates, but current evidence does not justify labeling either “multi-audio.”
- None of these findings establishes a full movie catalog, Malayalam availability, or title-level availability beyond the observations below.

### Gaps

- No two language tracks were selected and audibly verified. No Malayalam movie/TV audio track established for any candidate.
- VixSrc's independent parser collects audio metadata but drops it from output. A future Veil integration would need to inspect/preserve the master, not assume returned source objects expose audio choices.
- VidKing and MultiEmbed remain unresolved candidates rather than verified integrations. Current docs/routes could not be established within accessible sources.
- Public search was constrained: Google produced a JS shell, DuckDuckGo a challenge, Bing returned unrelated results. Unrelated search results were discarded. Direct provider pages and public GitHub repositories supplied the useful evidence.

## What did live stream and manifest checks establish?

### Takeaway

Existing installed Playwright and isolated, headless Chrome in `server/web-player` were sufficient for public-page/network checks. Only VidNest and VidZee yielded playlists; neither yielded affirmative alternate-language evidence in the sampled default source.

### Cited Findings

| Probe | Live observation | Audio interpretation |
|---|---|---|
| [VidNest / movie / 157336](https://vidnest.fun/movie/157336) | HTTP 200 master and media playlist from `pwcloud.animanga.fun`. Master detected by `#EXT-X-STREAM-INF`. Both had no `TYPE=AUDIO` / `AUDIO=` lines. CORS allowed `https://vidnest.fun`. | Negative result for this sampled default master only; other servers/titles untested. |
| [VidZee / embed / movie / 157336](https://player.vidzee.wtf/embed/movie/157336) | Interstellar playback advanced approximately 4–7 seconds, duration 2:49:03. HTTP 200 media playlist from `cdn2.fastcloud.live`; CORS allowed `https://player.vidzee.wtf`. Settings named Dcloud server. | No master was captured, so absence of alternate-audio declarations in this media playlist is weak negative evidence. No language menu was visible in inspected settings. |
| [VidLink / movie / 157336](https://vidlink.pro/movie/157336) | Content-not-found message; no playlist. | Availability failure, not proof of absent multi-audio. |
| [VidFast / movie / 157336](https://vidfast.vc/movie/157336) | Cloudflare blocked page; no playlist. | Inconclusive. |
| [Videasy .net / movie / 157336](https://player.videasy.net/movie/157336), [Videasy .to counterpart](https://player.videasy.to/movie/157336) | Chrome `ERR_HTTP_RESPONSE_CODE_FAILURE`; no playlist. `.to` HTTP fetch produced a page titled Videasy. | Browser and fetch differ; no playback or audio confirmation. |
| [VixSrc / movie / 157336](https://vixsrc.to/movie/157336) | Cloudflare verification page; no playlist. | Inconclusive; independent repo describes newer API-to-embed discovery path. |
| [MultiEmbed homepage](https://multiembed.mov) | HTTP 403 / Chrome verification. | Inconclusive. |

Method: public pages opened in fresh browser contexts; 12–18 second post-navigation observation windows; response bodies inspected when URL/content type indicated HLS or DASH. Recorded host, response status, CORS header, master detection, and audio declarations. No dependencies installed, signed-in browser used, or app files edited. Initial VidZee settings click failed because hidden controls intercepted pointer events; later DOM click successfully exposed settings. No media downloads or full-film playback performed. These observations are task-run evidence associated with cited probe URLs, not reproducible guarantees of current CDN behavior.

### Inferences

- Provider-origin-specific CORS on VidNest/VidZee means the observed CDN responses **do not establish browser playback permission from Veil's origin**. Iframe embedding and native/direct playback have different requirements.
- Source extraction is not synonymous with a supported direct API. Tokens, referrers, cookies, source rotation and CORS need source-specific testing before choosing direct playback.
- A media playlist without `TYPE=AUDIO` is not equivalent to a master without alternate tracks. Likewise, no HLS audio tags does not rule out muxed audio, DASH adaptation sets, or another server with alternate languages.

### Gaps

- No audio-segment fetch, alternate-track switch, language listening test, DASH adaptation-set validation, TV episode playback, or cross-origin test from Veil was completed.
- CORS observations cover captured playlists only, not every segment, key, subtitle, or fallback host. Origin/referrer enforcement was not actively varied.
- **User-supplied prior evidence, not repeated here:** nine default streams across Hope (2026; TMDB 1058424), Interstellar (157336), Avatar (19995) and CineSrc/VidSrc/VidRock yielded masters without `EXT-X-MEDIA TYPE=AUDIO`. Preserve this as a sampled result, never a provider-wide negative conclusion. Hope in that prior sample is not evidence of Malayalam coverage.

## What should Veil prioritize next?

### Takeaway

Keep an evidence-gated shortlist: VixSrc for true track selection; Videasy for dubbed-server selection; VidNest/VidZee for reachable embed fallbacks. No provider currently earns a verified global or Malayalam multi-audio badge from this research.

### Cited Findings

- VixSrc's independent [scraper](https://github.com/SimoneFelici/vixsrc-scraper) distinguishes audio language from subtitle language; its [other integration](https://github.com/Inside4ndroid/TMDB-Embed-API/blob/main/providers/vixsrc.js) retains a tokenized master and parses audio tags. This is the best concrete next validation target.
- Videasy's [extractor](https://github.com/Trixjustbetter/videasy-nuvio/blob/main/src/videasy/extractor.js) labels Spanish and Portuguese sources and supplies headers. Its language labels identify servers; they are not a track inventory.
- VidNest's [official docs](https://vidnest.fun) explicitly expose server choice and a Hindi anime route, giving concrete follow-up targets without implying movie-language coverage.
- VidZee's [official integration docs](https://vidzee.wtf/#api-docs) offer original and V2 embed paths; inspected progress schema is not a stream API.

### Inferences

- Suggested validation record per title/server: provider domain; TMDB/IMDb; movie or season/episode; source name; master vs media playlist; distinct language codes and labels; switch success; segment/key status; CORS/referrer requirements; timestamp. Mark same-language commentary/descriptive audio separately from dubbed language tracks.
- For genuine multi-audio, require a manifest/container with at least two distinct audio languages plus successful selection/playback. For alternate dubbed servers, label “dubbed sources” instead. Subtitle lists, UI translations, spatial audio, generic player-library audio support and catalog posters should never satisfy this requirement.
- Preserve master URLs and alternate-audio URI references if evaluating direct-stream integration; choosing only the first video child can discard the information needed for track selection.
- Use a mixed validation set: widely dubbed Hollywood movie, non-English series episode, Malayalam-original film, and a film with independently known multiple regional dubs. Exact-title results matter more than provider-wide language claims.

### Gaps

- No current provider-level SLA, exhaustive catalog, public direct-stream guarantee, Malayalam coverage, or cross-platform audio-switch behavior was established.
- Domain migration and anti-bot issues materially limit readiness. VixSrc/Videasy recommendations are **next research targets**, not recommendations to ship immediately.
