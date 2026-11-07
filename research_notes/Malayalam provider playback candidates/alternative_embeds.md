# Malayalam playback candidates: VidNest and VidZee

## Which requested titles produced actual media?

### Takeaway

**2026-10-21 live probes: VidZee delivered short embedded playback for all six requested titles; VidNest produced one HLS result and one brief direct-video result, with unstable page behavior.** These are title-specific media observations, not verification that the delivered soundtracks are Malayalam.

### Cited Findings

Canonical IDs were resolved through the existing public TMDB proxy. Selection used title and release year, not merely the first search hit. All selected catalog records report `original_language: ml`; that describes the original work, not the provider's file.

| Title | Selected TMDB ID / year | Catalog lookup |
|---|---|---|
| Aavesham | 1084812 / 2024 | [Movie search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/movie?query=Aavesham); also returned different 1979 Malayalam and 1994 Telugu films |
| Manjummel Boys | 1069945 / 2024 | [Movie search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/movie?query=Manjummel%20Boys) |
| Kerala Crime Files S1E1 | 228658 / 2023 | [TV search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/tv?query=Kerala%20Crime%20Files); ignored undated duplicate 297700 |
| 1000 Babies S1E1 | 261576 / 2024 | [TV search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/tv?query=1000%20Babies) |
| Premalu | 1149791 / 2024 | [Movie search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/movie?query=Premalu); excluded sequel |
| Marco | 1186350 / 2024 | [Movie search](https://verlsbmdqggejpfmvzue.supabase.co/functions/v1/tmdb/3/search/movie?query=Marco); excluded unrelated same-name works |

The following links identify the exact public probe pages. Measurements are observations from this run, not assertions that those pages will always return the same source.

| Title | VidNest observation | VidZee observation |
|---|---|---|
| Aavesham | [Probe](https://vidnest.fun/movie/1084812): `s1.streamflixserver.site` video responses HTTP 206; HTML video reached **1.648 s**, readyState 4, duration **9334.025 s**. No HLS captured. Page subsequently lost player; follow-up ended blank. | [Probe](https://player.vidzee.wtf/embed/movie/1084812): HTTP 200 HLS media playlist, `cdn2.fastcloud.live`, **1023 segments**; `nexcloud.live` media HTTP 200. Played **5.687 s**, duration **9334.010 s**. Follow-up reached **9.370 s**, decoded audio bytes and video frames increased. |
| Manjummel Boys | [Probe](https://vidnest.fun/movie/1069945): no video or manifest within initial window; blank final body, `new.vidnest.fun` network failure. | [Probe](https://player.vidzee.wtf/embed/movie/1069945): HTTP 200 HLS media playlist, `cdn2.fastcloud.live`, **857 segments**; `nexcloud.live` media HTTP 200. Played **6.410 s**, duration **8062.787 s**. |
| Kerala Crime Files S1E1 | [Probe](https://vidnest.fun/tv/228658/1/1): no video or manifest; blank final body, `new.vidnest.fun` failure. | [Probe](https://player.vidzee.wtf/embed/tv/228658/1/1): HTTP 200 HLS media playlist, `cdn.fastcloud.live`, **410 segments**. Played **5.963 s**, duration **1683.667 s**. Follow-up selected a different chain, `cdn30092.krico443jez.com` master + children; played **8.478 s**, duration **1683.583 s**, audio and video decoding confirmed. |
| 1000 Babies S1E1 | [Probe](https://vidnest.fun/tv/261576/1/1): no video or manifest; blank final body, `new.vidnest.fun` failures. | [Probe](https://player.vidzee.wtf/embed/tv/261576/1/1): HTTP 200 HLS media playlist, `img1.fcxmb.com`, **469 segments**. Played **5.220 s**, duration **2410.125 s**. Follow-up reached **6.768 s**, audio and video decoding confirmed. |
| Premalu | [Probe](https://vidnest.fun/movie/1149791): `pwcloud.animanga.fun` master + media playlist HTTP 200; **one variant**, **929 segments**. Video duration **9286.208 s**, but observed currentTime remained **0**, readyState 0 before page became blank. **Manifest verified; playback not established.** Follow-up blank. | [Probe](https://player.vidzee.wtf/embed/movie/1149791): HTTP 200 HLS media playlist, `cdn2.fastcloud.live`, **686 segments**; `nexcloud.live` media HTTP 200. Played **6.240 s**, duration **9286.155 s**. |
| Marco | [Probe](https://vidnest.fun/movie/1186350): no video or manifest; blank final body, `new.vidnest.fun` failure. | [Probe](https://player.vidzee.wtf/embed/movie/1186350): HTTP 200 HLS media playlist, `cdn2.fastcloud.live`, **755 segments**; `nexcloud.live` media HTTP 200. Played **6.101 s**, duration **8494.739 s**. |

Current primary docs still publish VidNest `/movie/{tmdb}` and `/tv/{tmdb}/{season}/{episode}`, with server query choices `lamda`, `primesrc`, `sigma`, `alfa`, `beta`, `gama`, `catflix`, `hexa`, `delta`. VidZee's rendered current docs publish `/embed/movie/{tmdb_id}`, `/embed/tv/{tmdb_id}/{season}/{episode}`, plus corresponding `/v2/embed/...` alternatives. These are **embed endpoints**, not documented raw-media endpoints. — [VidNest docs](https://vidnest.fun), [VidZee docs](https://vidzee.wtf/#api-docs)

### Inferences

- VidZee has substantially stronger observed coverage for this six-title sample. VidNest's negative results are browser-path failures, **not proof titles are missing from its inventory**.
- Matching player titles, plausible durations, and actual decoded media establish more than title shells, but no scene-level verification was performed to independently exclude mislabelled content.

### Gaps

- No listening/transcription verification of Malayalam. No provider audio-language label was captured. `video.audioTracks` was unavailable in these Chrome observations; this does not imply absent audio.
- No exhaustive server sweep. Only automatic/default selection tested; VidZee V2 untested. Settings click in follow-up did not expose readable server/language menu, so do not assign current streams the earlier study's “Dcloud” label.

## Can the observed sources transfer to Veil's native player?

### Takeaway

**VidZee is the better next extraction/native-playback experiment, particularly its two TV episodes, but neither provider is integration-ready on this evidence.** Browser playback worked; fresh-client requests revealed source-specific headers, source rotation, and unusual segment content types.

### Cited Findings

Fresh-client checks used Node HTTP fetch outside browser context, without copied cookies or signed-in state. URLs stayed in memory; only hostnames/statuses were retained.

| Captured source | Transfer observation | Limit |
|---|---|---|
| VidZee four movie playlists: `cdn2.fastcloud.live` | All four returned **403** without Origin/Referer/cookies. Browser playlist responses allowed CORS origin `https://player.vidzee.wtf`. Aavesham follow-up returned **200 + valid playlist** when **both** Referer `https://player.vidzee.wtf/` and Origin `https://player.vidzee.wtf` were supplied. | Combined-header experiment does not isolate which header is required. Aavesham `nexcloud.live` first segment/range returned **404** bare, versus browser media **200** (`video/webm`). Header-bearing segment retry/native decoding not tested. [Aavesham](https://player.vidzee.wtf/embed/movie/1084812), [Manjummel Boys](https://player.vidzee.wtf/embed/movie/1069945), [Premalu](https://player.vidzee.wtf/embed/movie/1149791), [Marco](https://player.vidzee.wtf/embed/movie/1186350) |
| VidZee Kerala Crime Files, initial `cdn.fastcloud.live` | Bare playlist **200 + valid HLS**, CORS `*` on fresh fetch; browser response had provider-specific CORS. | Initial segment transfer not checked. [Probe](https://player.vidzee.wtf/embed/tv/228658/1/1) |
| Same episode, follow-up `cdn30092.krico443jez.com` | Master and child playlists **404 bare**, **200 + valid HLS with combined provider Origin/Referer**. First child segments on `i-arch-400.krico443jez.com` accepted bare **1024-byte Range**, HTTP **206**, `video/mp2t`. | Automatic selection changed source between fresh contexts; stable resolver and header propagation needed. [Probe](https://player.vidzee.wtf/embed/tv/228658/1/1) |
| VidZee 1000 Babies, `img1.fcxmb.com` | Playlist **200 + valid HLS**, both bare and with provider headers; CORS `*`. First segment on `img.fcxmb.com` accepted bare **1024-byte Range**, HTTP **206**, reported **`image/jpeg`**. Browser nevertheless decoded audio and video. | Range success is not proof a native demuxer accepts these bytes. Misleading content type or player-specific handling remains unresolved; byte/container transformation not inspected. [Probe](https://player.vidzee.wtf/embed/tv/261576/1/1) |
| VidNest Premalu, `pwcloud.animanga.fun` | Master and media playlist both **200 + valid HLS** with no Origin/Referer/cookies; no ACAO on those fresh responses. Browser responses allowed `https://vidnest.fun`. | No working segment/native playback validation; follow-up page blank. [Probe](https://vidnest.fun/movie/1149791) |
| VidNest Aavesham, `s1.streamflixserver.site` | Browser direct-video HTTP **206** plus brief playback. | URL could not be reacquired in follow-up; fresh-client direct-video transfer untested. [Probe](https://vidnest.fun/movie/1084812) |

All initially captured HLS playlists lacked `EXT-X-KEY` and `TYPE=AUDIO` declarations. VidNest Premalu's captured master and VidZee Kerala Crime Files' follow-up master likewise had no alternate-audio entries. Most VidZee initial captures were **media playlists only**, so no alternate-language conclusion follows from missing master tags. — Exact title probe links above.

### Inferences

- Native clients are not governed by browser CORS, but CDN header checks still apply. A successful bare playlist alone does not validate segments, expiry, codecs, seeking, or direct native playback.
- Kerala Crime Files' follow-up chain has the strongest conventional HLS transfer evidence: header-bearing playlists and bare MPEG-TS segment ranges, alongside actual browser audio/video decoding.
- 1000 Babies has the least restrictive observed HTTP access, but `image/jpeg` segments require inspection before claiming native compatibility.
- Missing language labels are **unknown language**, not missing audio. Increasing decoded-audio byte counts affirm audio presence for Aavesham and both episodes, not its language.

### Gaps

- No actual Veil/native-player invocation, authenticated/public extraction contract, expiry measurement, IP binding test, seek test, or complete segment/header matrix.
- No audio-language verification, language switching, or multi-audio claim established. Lack of HLS key declarations is not a provider-wide DRM claim.
- No Veil-origin browser CORS check. Browser requests can differ from fresh fetch by headers/User-Agent; combined Origin/Referer success narrows the problem without proving either header independently necessary.

## How much source overlap exists, and what should Veil prioritize?

### Takeaway

**Prioritize VidZee for a bounded native-source proof of concept; retain VidNest as a secondary lead.** VidZee's four movies share one observed CDN family, while its episodes expose additional source families. There is no demonstrated identical cross-provider stream in this sample.

### Cited Findings

- VidZee Aavesham, Manjummel Boys, Premalu and Marco all used **`cdn2.fastcloud.live` → `nexcloud.live`**. Kerala Crime Files initially used **`cdn.fastcloud.live`**, then switched to **`cdn30092.krico443jez.com` / `i-arch-400.krico443jez.com`**. 1000 Babies used **`img1.fcxmb.com` → `img.fcxmb.com`**. — [Aavesham](https://player.vidzee.wtf/embed/movie/1084812), [Manjummel Boys](https://player.vidzee.wtf/embed/movie/1069945), [Premalu](https://player.vidzee.wtf/embed/movie/1149791), [Marco](https://player.vidzee.wtf/embed/movie/1186350), [Kerala Crime Files](https://player.vidzee.wtf/embed/tv/228658/1/1), [1000 Babies](https://player.vidzee.wtf/embed/tv/261576/1/1)
- VidNest positive observations used **`s1.streamflixserver.site`** for Aavesham and **`pwcloud.animanga.fun`** for Premalu, distinct from the observed VidZee media hosts. — [Aavesham](https://vidnest.fun/movie/1084812), [Premalu](https://vidnest.fun/movie/1149791)
- Earlier Interstellar results also used VidNest `pwcloud.animanga.fun` and VidZee `cdn2.fastcloud.live`; this run expands title evidence, not evidence of independent upstream ownership. — [Earlier local study](../Regional%20and%20multi%20audio%20providers/multi_audio.md), [VidNest Interstellar](https://vidnest.fun/movie/157336), [VidZee Interstellar](https://player.vidzee.wtf/embed/movie/157336)

### Inferences

1. **Next native experiment: VidZee Kerala Crime Files S1E1.** Preserve source-specific Origin/Referer through master/child fetches, validate MPEG-TS playback and seeking in a disposable native harness, then verify spoken Malayalam separately.
2. **Second: VidZee 1000 Babies S1E1.** Inspect a bounded segment for actual container bytes and whether the browser player transforms data before passing it to the decoder.
3. **Movies: VidZee Aavesham first.** Playlist header recovery already demonstrated; next missing gate is segment delivery with matching headers and native decode, then soundtrack identification.
4. **VidNest: secondary candidate.** Premalu's bare-fetchable HLS is promising, but unstable page resolution and unconfirmed segment playback place it behind VidZee.
5. Shared CDN families imply correlated failure risk for VidZee's four movies. Different hostnames between providers do not prove independent upstream copies. Nearly matching Aavesham/Premalu durations are insufficient to establish byte-identical media.

### Gaps

- No exact source-URL equality or media hashes compared across providers; no upstream ownership conclusion.
- Method: existing installed Playwright from `server/web-player`, `channel: chrome`, `headless: true`, fresh contexts; normal Play interactions and response inspection. Initial page observation window approximately 38 seconds per title/provider, stopping early after >5 seconds playback when possible; targeted follow-ups used shorter windows. HTTP checks used 3–3.5-second timeouts. Playback observation and follow-up requests were separately bounded, not a guarantee that every whole multi-request probe finished within 40 seconds wall-clock.
- Popups were closed; some VidNest main pages ended blank and their cause was not established. No challenge solving, signed-in profiles, installs, DRM handling, torrents, or full-movie downloads. Browser playback necessarily fetched buffered media; explicit segment transfer checks requested only bytes 0–1023 and canceled response bodies.
- Sanitization: no signed source URLs, credentials, cookies, raw response bodies, or media files saved. Temporary scripts contain public embed routes only. App code unchanged. Findings apply to this run, region/network, and default automatic source choices.
