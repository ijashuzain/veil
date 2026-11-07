# MovieBox: Malayalam film and series source probe

## 1. What do current public wrappers actually expose?

### Takeaway

MovieBox is a concrete **direct-MP4 native-player candidate**, not merely an embed shell. Its catalog exposes language-edition subject IDs, but these are not an inventory of audio tracks inside each file. **GO for a narrowly scoped native playback validation; NO-GO for claiming verified Malayalam playback or shipping as a dependable next player yet.**

Research session date: 2026-10-21 in workspace context. Actual probe clock reported **2026-10-20 19:05–19:08 UTC**; timestamps below use that observed UTC clock. Scope: MovieBox only; public source inspection and ordinary fresh-guest HTTP requests. No third-party wrapper code executed, dependencies installed, user cookies used, browser launched, full media downloaded, or app code edited. Temporary handwritten probe scripts live under `/var/folders/n4/h6n7qt9x4hl3d8f7rtw9zxy80000gn/T/opencode/`.

### Cited Findings

- **Current inspected wrapper:** `faisaljs/Moviebox-API`, commit `b863d576980b04403395fc6c0658669a24395c2a`, commit timestamp 2026-10-20T18:38:18Z. README calls itself an unofficial wrapper over MovieBox's private JSON BFF, not a first-party supported developer API. Its advertised self-hosted REST routes are not public MovieBox URLs. [Pinned README](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/README.md)
- **Actual acquisition sequence:** BFF `GET /home?host=moviebox.ph` obtains a fresh guest token from response header `x-user` or cookie; subsequent BFF requests use `Authorization`. Search is `POST /subject/search?host=moviebox.ph` with `keyword`, `page`, `perPage`, optionally `subjectType`; details are `GET /detail?detailPath={slug}&host=moviebox.ph`. `GET /media-player/get-domain` discovers the separate player origin. Playback metadata is `GET {playerOrigin}/wefeed-h5api-bff/subject/play?subjectId={id}&se={season}&ep={episode}&detailPath={slug}` with a player-page `Referer`. [Pinned upstream implementation](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/upstream.py), [routes](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/routes.py), [config](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/config.py)
- **Source shape:** upstream `streams[]` contains `format`, `url`, `resolutions`, `size`, `duration`, `codecName`; sibling `hls[]`, `dash[]`, `hasResource`, `limited`, `freeNum` are exposed. Normalized wrapper `sources[]` does **not** include transferable request headers, player referer, expiry, or audio language. Its MP4 proxy resolves internally and supplies player headers/referer, forwarding `Range`. Therefore copying only its normalized source JSON is insufficient to preserve the demonstrated request context. [Pinned routes](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/routes.py)
- **Older wrapper differs materially:** `script-hunter/moviebox-api` inspected HEAD is `841ec03df0218dd20e36fdaafe9e9bd24b942961`, dated 2025-08-18. Its stream implementation uses `/wefeed-h5-bff/web/subject/play`, cookie-aware requests, and a `/movies/{detailPath}` referer; comment warns that missing referer yields an empty response. Its `StreamFileMetadata` has no audio-language field; `CaptionFileMetadata.lan/lanName` describe subtitles. Do not mix this older route family with the current BFF/player contract. [Pinned stream source](https://github.com/script-hunter/moviebox-api/blob/841ec03df0218dd20e36fdaafe9e9bd24b942961/src/moviebox_api/stream.py), [models](https://github.com/script-hunter/moviebox-api/blob/841ec03df0218dd20e36fdaafe9e9bd24b942961/src/moviebox_api/models.py)
- Context7 indexed `/simatwa/moviebox-api` documents a newer v2 BFF alongside old v1 routes. It served as discovery background, not as proof of the inspected `script-hunter` branch or live availability. [Indexed reconnaissance source](https://github.com/simatwa/moviebox-api/blob/main/assets/recons1/COMBINED.md)
- **Wrapper correctness trap:** `resolve_stream()` can retry `(0,0)` after an unsuccessful nonzero episode and return that result; route response still echoes originally requested season/episode. A Veil adapter must not silently apply movie fallback to a TV request. This probe used `(0,0)` only for movies and `(1,1)` only for series. [Pinned upstream](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/upstream.py), [routes](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/routes.py)

### Inferences

- Best integration shape: explicit provider subject/edition identity → guest metadata resolver → fresh direct MP4 plus media-specific headers. Keep IDs as strings; these 19-digit IDs exceed JavaScript's exact integer range.
- Prefer original `ml` edition where available, without requiring multi-audio. Separate edition IDs should produce source switching, not fictitious selectable in-file tracks.
- Seven wrapper mirror names do not establish seven catalogs or independent supply. Its README says they share one backend. No mirror failover was exercised. [README](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/README.md)

### Gaps

- No supported first-party integration contract, service-level commitment, commercial permission, URL-expiry guarantee, or geographic coverage was established.
- Exact minimum headers, guest-token lifetime, IP binding, CDN portability, and long-paused playback remain unknown. Successful fresh requests do not answer those questions.

## 2. What happened for the six requested samples?

### Takeaway

**Four of six requested samples reached source-URL and MP4-byte evidence:** Manjummel Boys, Marco, Kerala Crime Files S1E1, and 1000 Babies S1E1. All four have provider-declared original Malayalam editions. **Zero samples reached short playback, audible-language verification, or complete audio-track inventory.** Aavesham (2024) and Premalu (2024) were not located in the bounded public searches.

### Cited Findings

#### Live procedure and evidence levels

Ordinary HTTP via system `curl`, invoked by handwritten Python standard-library scripts; no downloaded implementation executed. Fresh guest tokens were held in process memory only. Metadata response cap 1 MiB, request timeout 20 seconds. Search began with one unfiltered first page per title. Aavesham and Premalu each received a movie-filtered first page plus page 2 until upstream reported `hasMore=false`. Requested `perPage=50` was clamped to 30. Search results contained unrelated titles and music/trailers, so counts were not treated as exact-match availability. [Public search endpoint, POST](https://h5-api.aoneroom.com/wefeed-h5api-bff/subject/search?host=moviebox.ph)

Evidence ladder used: **catalog/detail → resolved source URL → container/manifest → playback → actual spoken language**. Provider `hasResource`, `dubs`, release year, and `lanCode` do not skip later stages.

| Requested sample | Catalog/identity observation | Source resolution | Container/range observation | Audio/playback conclusion |
|---|---|---|---|---|
| **Aavesham (2024)** | Exact-name result `4868131921823416880`, slug `aavesham-4ugvwrW5CN5`, reports **1979-01-01**, so rejected as target identity. Other hits include soundtrack/music clips. Movie-filtered pages 1–2 did not locate the 2024 film. [Search endpoint](https://h5-api.aoneroom.com/wefeed-h5api-bff/subject/search?host=moviebox.ph) | Not attempted without correct subject identity. | None. | **Inconclusive / not found in bounded search**, not proven globally absent. |
| **Manjummel Boys (2024)** | `1598882903289645752`, `manjummel-boys-oq9Cu8QT6U1`, release 2024-02-22. Detail has same subject in `dubs`: `Original Audio`, `lanCode=ml`, `original=true`, `type=0`. [Detail](https://h5-api.aoneroom.com/wefeed-h5api-bff/detail?detailPath=manjummel-boys-oq9Cu8QT6U1&host=moviebox.ph) | `(se,ep)=(0,0)` → HTTP 200, code 0, `hasResource=true`, `limited=false`; MP4 **360/480/1080**, `h264`, duration **8062 s**. `hls=[]`, `dash=[]`. [Play metadata](https://mzfi.me/wefeed-h5api-bff/subject/play?subjectId=1598882903289645752&se=0&ep=0&detailPath=manjummel-boys-oq9Cu8QT6U1) | 360p CDN request → **206**, `video/mp4`, 65,536 bytes; range `0-65535/691947413`; MP4 `ftyp` parsed. | Provider-declared original Malayalam; **no actual audio verification**. |
| **Premalu (2024)** | No exact film match in initial search or movie-filtered pages 1–2. Songs, `Prem`, `Premam`, and unrelated films rejected. [Search endpoint](https://h5-api.aoneroom.com/wefeed-h5api-bff/subject/search?host=moviebox.ph) | Not attempted without correct subject identity. | None. | **Inconclusive / not found in bounded search**, not proven globally absent. |
| **Marco (2024)** | `2858074956573852040`, `marco-ECLoLmQ08p3`, release 2024-12-20; same-subject original edition declares `ml`, `original=true`, `type=0`. [Detail](https://h5-api.aoneroom.com/wefeed-h5api-bff/detail?detailPath=marco-ECLoLmQ08p3&host=moviebox.ph) | `(0,0)` → HTTP 200, code 0, resource true, limited false; MP4 **360/480/1080**, `h264`, **8495 s**; HLS/DASH empty. [Play metadata](https://mzfi.me/wefeed-h5api-bff/subject/play?subjectId=2858074956573852040&se=0&ep=0&detailPath=marco-ECLoLmQ08p3) | 360p → **206**, `video/mp4`, 65,536 bytes; range `0-65535/463355630`; `ftyp` parsed. | Provider-declared original Malayalam; **no actual audio verification**. |
| **Kerala Crime Files S1E1** | `1399458706923865168`, `kerala-crime-files-UuL3fkdxnF1`; original edition declares `ml`. Resource lists seasons 1 and 2, each `maxEp=6`; these are metadata counts, not six-episode tests. [Detail](https://h5-api.aoneroom.com/wefeed-h5api-bff/detail?detailPath=kerala-crime-files-UuL3fkdxnF1&host=moviebox.ph) | Explicit `(1,1)` → HTTP 200, code 0, resource true, limited false; MP4 **360/480/1080**, `h264`, **1683 s**; HLS/DASH empty. [Play metadata](https://mzfi.me/wefeed-h5api-bff/subject/play?subjectId=1399458706923865168&se=1&ep=1&detailPath=kerala-crime-files-UuL3fkdxnF1) | 360p → **206**, `video/mp4`, range `0-65535/91844276`. Additional capped 512 KiB range also **206**, `0-524287/91844276`. | Provider-declared original Malayalam; **episode content and spoken language unverified**. |
| **1000 Babies S1E1** | `3393227048431879520`, `1000-babies-Y4VfY2Z0F24`; release 2024-10-18; original edition declares `ml`. Resource lists season 1, `maxEp=7`, not independently tested episode completeness. [Detail](https://h5-api.aoneroom.com/wefeed-h5api-bff/detail?detailPath=1000-babies-Y4VfY2Z0F24&host=moviebox.ph) | Explicit `(1,1)` → HTTP 200, code 0, resource true, limited false; MP4 **360/720/1080**, `h264`, **2410 s**; HLS/DASH empty. [Play metadata](https://mzfi.me/wefeed-h5api-bff/subject/play?subjectId=3393227048431879520&se=1&ep=1&detailPath=1000-babies-Y4VfY2Z0F24) | 360p → **206**, `video/mp4`, range `0-65535/113225787`. Additional capped 512 KiB range also **206**, `0-524287/113225787`. | Provider-declared original Malayalam; **episode content and spoken language unverified**. |

These links identify metadata requests; playback requests also need the observed player-page referer context. No media URL, signed query string, guest-token value, or cookie value is retained here. CDN host observed for all sources: **`bcdnxw.hakunaymatata.com`**. Discovery returned player origin **`mzfi.me`**. [Discovery endpoint](https://h5-api.aoneroom.com/wefeed-h5api-bff/media-player/get-domain?host=moviebox.ph)

#### Edition semantics: useful, but not track proof

| Work | Original `ml` subject tested | Additional “Malayalam dub” subject, untested | Hindi subject, untested |
|---|---|---|---|
| Manjummel Boys | `1598882903289645752` | `4906097375430804936` | `3707196351839699808` |
| Marco | `2858074956573852040` | `7918954701109297480` | `1825945936833429896` |
| Kerala Crime Files | `1399458706923865168` | `5643915977415868904` | `217509765705074152` |
| 1000 Babies | `3393227048431879520` | `5938060729692603544` | `5593535358198760832` |

All rows come from the four linked detail responses above. Same `dubs` array also contains labels such as “Arabic sub” with `type=1`, versus original/dub entries with `type=0`. Thus **even the array named `dubs` mixes audio and subtitle editions**. Additional “Malayalam dub” alongside “Original Audio” with the same language is ambiguous catalog organization, not proof of another soundtrack or better quality. Neither alternative edition was resolved.

#### Sanitized transport/session observations

- Home returned HTTP 200/code 0 plus `x-user` and `Set-Cookie`. BFF search/detail used the freshly issued guest bearer; cookies were **not replayed**. Token requirement was not tested by removing it. [Home](https://h5-api.aoneroom.com/wefeed-h5api-bff/home?host=moviebox.ph)
- Player metadata succeeded with player-page `Referer`, `User-Agent`, JSON request headers and `X-Request-Lang`; a fresh player response also supplied guest headers. Later range runs explicitly removed `Authorization` before each player metadata request, demonstrating those requests without a bearer or cookie. Exact minimum other headers remains untested. [Play contract](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/upstream.py)
- CDN byte-range requests sent only explicit **`Range`, `Referer`, `User-Agent`**, plus normal curl HTTP defaults; **no Cookie or Authorization**. All six range requests returned 206. This proves immediate HTTP media transfer in this environment, not long-lived native playback or that referer is mandatory. Evidence tied to the source results in the table above.
- Total media response body consumed: **1,310,720 bytes (1.25 MiB)**: four 64 KiB ranges plus two 512 KiB series ranges. Bytes remained in process memory. Small parser found complete `ftyp` boxes, but no complete `moov`/track inventory within these prefixes. Empty parsed track arrays therefore mean **unknown**, not silent/video-only media. No audio codec, `ml` container tag, or single-versus-multiple audio count was established.
- `1000 Babies` detail's provenance string names `kickasstorrents.to`; this is **catalog provenance**, not transport. Actual returned sources were HTTPS MP4. No torrent or magnet request was made. Other three details named `fzmovies.cms`. [1000 Babies detail](https://h5-api.aoneroom.com/wefeed-h5api-bff/detail?detailPath=1000-babies-Y4VfY2Z0F24&host=moviebox.ph)
- No explicit block, CAPTCHA, authentication rejection, or challenge occurred in the successful curl probe. No challenge-solving, mirror switching, DRM operation, or signed-in browser was used. Initial Python urllib requests failed locally with `URLError` before HTTP evidence; switching to system curl worked without disabling TLS verification. One handwritten probe initially concatenated a trailing slash into `//wefeed-h5api-bff/subject/play`, producing HTML 200; normalizing the discovered domain fixed that script error. Those HTML responses were not counted as source success.

### Inferences

- Evidence is stronger than title shells: two movies and two requested episode coordinates returned multiple concrete MP4 quality sources, and bytes could be retrieved with a fresh public session.
- Provider-specific original-edition `ml` metadata is more informative than TMDB original-language metadata. It is still **a provider claim about the edition**, not verification of delivered speech.
- A single-audio original-Malayalam file would satisfy this use case. Failure to establish multi-audio is not itself a rejection reason.

### Gaps

- No short playback, decoded frames, spoken dialogue verification, native track enumeration, full episode identity check, seek, or Android/iPhone test.
- No HLS or DASH manifests returned for these four subjects; no manifest fetch performed. Do not advertise HLS/DASH merely because wrapper schemas permit them.
- Aavesham's 1979 label might be a namesake or erroneous metadata; target identity was not established, so its source was not tested. Search ranking/filtering may hide valid entries. Premalu absence is likewise a bounded search result.
- Catalog response counts and returned entries did not align perfectly, with duplicates between filtered pages. Even `hasMore=false` does not prove exhaustive global catalog absence.

## 3. Is this practical for Veil's next native player?

### Takeaway

**Conditional GO for native validation; production integration NO-GO pending audible Malayalam and device playback.** MovieBox has a demonstrable MP4 handoff path for both films and series. It is worth a focused next experiment, but this pass cannot promise the user's actual Malayalam listening experience.

### Cited Findings

- Current Veil stream model already represents `mp4`, URL, header map and quality alternatives. It lacks audio-edition identity, language confidence, expiry/refresh state and explicit season/episode identity. [Current local model](../../lib/src/features/native_player/models/resolved_stream.dart#L1)
- Existing web resolver validates `format == 'hls'`; observed MovieBox progressive MP4s cannot be dropped into that HLS contract. This is a native-MP4 candidate, with any proxy path needing explicit Range support. [Current web resolver](../../lib/src/features/native_player/repository/web_stream_resolver.dart#L88), [MovieBox MP4 proxy implementation](https://github.com/faisaljs/Moviebox-API/blob/b863d576980b04403395fc6c0658669a24395c2a/routes.py)
- Earlier Veil integration notes document native `networkUrl` header handoff and the installed player's audio-track methods. These remain architectural background, not a MovieBox device test. [Background notes](../Regional%20and%20multi%20audio%20providers/integration.md)

### Inferences

Recommended next bounded validation, before implementation:

1. Use **Manjummel Boys original subject** and **Kerala Crime Files original subject S1E1** as film/series controls. Resolve fresh; pass MP4 URL and media-specific referer/user-agent to an isolated native player. Test Android and iPhone.
2. Enumerate audio tracks after initialization, but accept a single audio track. Have a Malayalam-competent listener verify a short dialogue passage. Record actual speech separately from provider label and track tag.
3. Verify episode identity, seek, pause/resume and fresh re-resolution after URL failure. Do not promote quality variants or alternate dubs until their own media paths work.
4. Keep provider subject IDs, original/dub flags, subtitle-edition type, requested episode and language confidence explicit. Avoid automatic selection of first search hit: Hindi entries ranked first in several searches.
5. Revisit Aavesham/Premalu identity only with a bounded catalog lookup or known public detail link. Do not synthesize provider IDs from TMDB IDs or count music clips as movies.

**Decision:** retain MovieBox as a promising, concretely resolved **native MP4** candidate. Do not mark it “verified Malayalam,” “multi-audio,” “six-of-six supported,” or “production ready.” Four source successes out of this six-item probe are not a general catalog success-rate estimate.

### Gaps

- Shipping decision still depends on actual Malayalam speech, native decoding/audio codec support, seeking, session lifetime, fresh URL recovery and reliable original-edition matching.
- No app edits or implementation were performed. Research notes are the only workspace deliverable.
