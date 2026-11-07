# VidSrc.pk Malayalam playback candidate for Veil

Research/probe date: **2026-10-21 (session date)**. Scope: VidSrc.pk only, distinct from Veil's existing vsembed.ru integration. Six explicitly requested titles tested; the seventh title from earlier research, Perilloor Premier League, was **not tested**.

Method: installed Playwright imported from `server/web-player/node_modules/playwright/index.mjs`; `chromium.launch({channel:'chrome',headless:true})`; fresh isolated browser context per title. Ordinary navigation and one visible Play-button click where available; default source selection and the player's own automatic fallback. Approximately 39 seconds per title (first Aavesham run approximately 42 seconds including final polling interval). Observed response status/content type, resolver payloads, DOM controls, video readiness/currentTime and text-track labels. No installations, credentials, signed-in profiles, challenge bypass, direct upstream replay, or full-film download operation. Contexts and browsers closed afterward. No audio listening or visual content-identity verification was performed. App code was not changed.

Temporary probe scripts: `/var/folders/n4/h6n7qt9x4hl3d8f7rtw9zxy80000gn/T/opencode/vidsrc-pk-probe.mjs` and `vidsrc-pk-contract.mjs`. Citations below identify first-party pages/endpoints where observations were made; transient playback findings are this session's measurements, not promises made by those pages. Signed media URLs are deliberately omitted from these durable notes.

## 1. What is the current published versus live player contract?

### Takeaway

**The documented metadata endpoints remain broken, but the actual frontend resolves sources successfully through a different contract.** The earlier seven 404s did not establish seven missing streams.

### Cited Findings

- Homepage still documents `/movie/{id}`, `/tv/{id}/{season}/{episode}`, `/__stream/providers`, `/__stream/mediaInfo`, and `/__stream/getSeasonList`. It claims original-language films, source-dependent audio, and iframe embedding without a key. These are provider claims. — [Published documentation](https://vidsrc.pk/#api), [FAQ](https://vidsrc.pk/#faqs).
- Rechecked `/__stream/providers` and Aavesham's documented `mediaInfo` query: both **HTTP 404**. Other historical metadata queries were not redundantly re-probed. — [Providers](https://embed.vidsrc.pk/__stream/providers), [Aavesham metadata](https://embed.vidsrc.pk/__stream/mediaInfo?id=tt26660021&type=movie).
- Movie routes redirect **301** from `/movie/{id}` to `/movies/{id}`; tested TV slash-separated S1E1 routes return 200 directly. — [Aavesham](https://embed.vidsrc.pk/movie/tt26660021), [Kerala Crime Files](https://embed.vidsrc.pk/tv/tt27128638/1/1).
- Actual player calls **`/api/providers`**, returning HTTP 200 and precisely these entries during the probe:

  | ID | Label | Hint | Reported healthy |
  |---|---|---|---|
  | `auto` | Auto | best available | true |
  | `netmirror` | NetMirror — dubbed | dubbed · language not selectable | true |
  | `vsembed` | Primary (1080p) | default HLS | true |

  Health flags are provider-wide assertions, not per-title playback evidence. — [Live provider endpoint](https://embed.vidsrc.pk/api/providers).
- Episode UI calls **`/api/season-list?id={id}&type=tv`**. Kerala Crime Files returned two season records, each six episodes, each `lang:["English"]`; 1000 Babies returned season 1/seven episodes and season 2/one episode, also English. These records do not verify episode inventory or spoken audio. — [Kerala season endpoint](https://embed.vidsrc.pk/api/season-list?id=tt27128638&type=tv), [1000 Babies season endpoint](https://embed.vidsrc.pk/api/season-list?id=tt33131120&type=tv).
- Resolver results arrive as **Next.js Flight `text/x-component` responses on the current movie/episode route**, with `success`, `data.link`, `links`, `qualities`, `subtitles`, `audioTracks`, `title`, `provider`, and `availableLang` fields where returned. Public frontend calls movie resolver `(imdb, language, provider)` and episode resolver `(imdb, season, episode, language, provider)`. This is an observed frontend contract, not a newly documented stable public JSON API. — [Player bundle](https://embed.vidsrc.pk/_next/static/chunks/86-a656f47f83c5ad80.js), [Aavesham player](https://embed.vidsrc.pk/movies/tt26660021).
- Frontend accepts `p` or `provider`, defaulting to `auto`, and reads `lang`. Its bundled fallback list contains more providers than the live endpoint, including `vidsrcpm`. It automatically tries NetMirror after roughly five seconds without video dimensions, then further fallbacks after roughly fifteen seconds. Marco actually reached `?p=vidsrcpm` automatically. Static provider names and language-menu code are not verified working catalogs. — [Player bundle](https://embed.vidsrc.pk/_next/static/chunks/86-a656f47f83c5ad80.js), [Marco player](https://embed.vidsrc.pk/movies/tt29383379).
- Successful runs initially received `/__stream/hls2?...` links whose responses were **`video/mp4`, not HLS manifests**. Player subsequently selected NetMirror explicitly and used `/__stream/mp4?...`, receiving **206 `video/mp4`**. Do not classify a stream as HLS from its proxy pathname. — [Aavesham](https://embed.vidsrc.pk/movies/tt26660021), [Premalu](https://embed.vidsrc.pk/movies/tt28288786), [Kerala Crime Files](https://embed.vidsrc.pk/tv/tt27128638/1/1), [1000 Babies](https://embed.vidsrc.pk/tv/tt33131120/1/1).

### Inferences

- Documentation/deployment mismatch explains why ordinary playback can work despite historical metadata 404s.
- Bundled language defaults and provider labels are insufficient to build Malayalam availability badges.
- Live provider ID `vsembed` establishes potential upstream overlap, not proof of the precise same backend as Veil's vsembed.ru. Successful NetMirror attribution likewise does not establish an independent catalog.

### Gaps

- Stable external resolver API, supported native-player contract, URL lifetimes, origin/header requirements, and actual backend ownership remain unverified.
- No manual provider sweep or language override was attempted; results describe default navigation plus automatic fallback only.
- Context7 lookup produced no VidSrc.pk-specific documentation; an unrelated `vidsrc.ts` extractor was excluded.

## 2. What actually played, and what audio/subtitle evidence exists?

### Takeaway

**Four of six requested pages reached measurable playback; none established Malayalam audio.** This is stronger than title-shell evidence, but does not yet meet Veil's original-Malayalam requirement.

### Cited Findings

Playback-start criterion: video `currentTime > 0`, `readyState=4`, `paused=false`. This confirms media-element playback, not correct film identity, intelligible sound, language, or long-session stability. Quality entries below are resolver labels, not independently measured decoded resolution.

| Title / tested page | Source and transport evidence | Playback result within budget | Audio evidence | Subtitle labels observed |
|---|---|---|---|---|
| [Aavesham — tt26660021](https://embed.vidsrc.pk/movie/tt26660021) | `provider:netmirror`; MP4 proxy 206; 360p quality label | **STARTED**: ~3.99s media time at 32s wall time, ~9.00s at 37s | Resolver `availableLang:["English"]`, `audioTracks:[]`; no exposed audio-track labels. Malayalam **unverified** | Empty resolver list and no text tracks |
| [Manjummel Boys — tt26458038](https://embed.vidsrc.pk/movie/tt26458038) | Resolver `success:false`, `error:"No stream url found"` at ~13s | **FAILED TO RESOLVE**: UI “This title will not play”; no video element through ~39s | No source/audio evidence | None returned |
| [Premalu — tt28288786](https://embed.vidsrc.pk/movie/tt28288786) | `provider:netmirror`; MP4 proxy 206; 480p/360p quality labels | **STARTED**: ~3.41s media time at 37s wall time | Resolver `availableLang:["English"]`, `audioTracks:[]`; no exposed audio-track labels. Malayalam **unverified** | Arabic (`ar`), Bengali (`bn`), English (`en`) |
| [Marco — tt29383379](https://embed.vidsrc.pk/movie/tt29383379) | NetMirror-selected MP4 proxy **430 `text/plain`**; initial hls2 proxy also 430; quality labels 1080p/480p/360p | **SOURCE RETURNED, PLAYBACK FAILED**: `MEDIA_ELEMENT_ERROR: Format error`, media time 0; automatic `vidsrcpm` fallback ultimately “No stream url found” | No exposed audio-track labels; spoken language **unverified** | Arabic, Bengali, English, Filipino, French, Indonesian (`in_id`), **Malay (`ms`)**, Russian, Urdu |
| [Kerala Crime Files — tt27128638 S1E1](https://embed.vidsrc.pk/tv/tt27128638/1/1) | Selected `netmirror`; MP4 proxy 206; 1080p/480p/360p quality labels; UI “Day 1 - Crime Scene” | **STARTED**: ~1.71s media time at 16s wall time; ~21.73s at 36s | No exposed audio-track labels. Season metadata says English, not proof of spoken language. Malayalam **unverified** | Arabic, Bengali, English, Filipino, French, Indonesian (`in_id`), Punjabi (`pa`), Portuguese, Russian, Urdu |
| [1000 Babies — tt33131120 S1E1](https://embed.vidsrc.pk/tv/tt33131120/1/1) | `provider:netmirror`; MP4 proxy 206; 1080p/720p/360p quality labels; UI “Prequel” | **STARTED**: ~2.99s media time at 16s wall time; ~23.01s at 36s | Resolver `availableLang:["English"]`, `audioTracks:[]`; no exposed audio-track labels. Malayalam **unverified** | English (`en`) |

- Subtitle entries were observed in resolver metadata and/or the browser's `textTracks` with `kind:"subtitles"`; their listed languages are **not audio tracks**. Subtitle rendering, retrieval success, translation quality and synchronization were not tested. In particular, Marco's **Malay (`ms`) is neither Malayalam (`ml`) nor audio**. — [Marco player](https://embed.vidsrc.pk/movies/tt29383379), [Premalu player](https://embed.vidsrc.pk/movies/tt28288786).
- The provider list explicitly describes NetMirror as “dubbed · language not selectable.” The generic resolver English label does not establish that English was actually spoken, and the word “dubbed” does not identify a dub language. — [Live provider metadata](https://embed.vidsrc.pk/api/providers), [Aavesham player](https://embed.vidsrc.pk/movies/tt26660021).
- All successful playback paths were same-origin VidSrc.pk MP4 proxy URLs; their encoded upstream URL fields identified `bcdnxw.hakunaymatata.com`. Subtitle URL metadata included `net27.cc` proxy paths. These were observations of returned URLs, not separately probed providers or proof of independent ownership. — [Premalu resolver/player](https://embed.vidsrc.pk/movies/tt28288786), [1000 Babies resolver/player](https://embed.vidsrc.pk/tv/tt33131120/1/1).

### Inferences

- “Four playback starts” must not become “four Malayalam titles verified.” Correct title text can coexist with a dub or wrong source.
- Empty audio-track metadata does not mean silent video, nor conclusively prove exactly one encoded audio track. It means this pass exposed no trustworthy audio labels or selectable-language evidence.
- Original Malayalam with one audio track would satisfy the stated user preference; absence of multi-audio is not itself a rejection reason. Missing language confirmation is the blocker.
- Marco's HTTP 430 precedes the format error; this result should not be diagnosed as a proven codec incompatibility.

### Gaps

- Audible Malayalam versus Hindi/other dub remains unresolved for all six. No human listening or speech-language classification was performed.
- Perilloor Premier League (`tt27349179`) **UNTESTED**. All episodes beyond the two specified S1E1s, alternative qualities, manual source choices and repeat/cross-region reliability **UNTESTED**.
- Probe ran embed URLs as top-level browser pages. Actual embedding inside a Veil iframe/WebView, iframe permissions and mobile playback were **UNTESTED**.

## 3. Go/no-go for Veil, and what is separate from browser playback?

### Takeaway

**NO-GO for promoting VidSrc.pk as a verified Malayalam playback provider or native handoff integration. Conditional GO only as a follow-up research candidate:** four real browser playback starts justify further language checks, not production claims.

### Cited Findings

- Homepage publicly offers iframe integration, but inspected live resolver behavior is coupled to the frontend and same-origin proxy URLs. A public embed invitation does not document native handoff. — [Published integration contract](https://vidsrc.pk/#api), [Actual player implementation](https://embed.vidsrc.pk/_next/static/chunks/86-a656f47f83c5ad80.js).
- Live catalog routing includes both `netmirror` and `vsembed`; this pass established four NetMirror browser playback starts and two failures, not independent Malayalam inventory. — [Provider endpoint](https://embed.vidsrc.pk/api/providers), [Aavesham](https://embed.vidsrc.pk/movie/tt26660021), [Premalu](https://embed.vidsrc.pk/movie/tt28288786), [Kerala Crime Files](https://embed.vidsrc.pk/tv/tt27128638/1/1), [1000 Babies](https://embed.vidsrc.pk/tv/tt33131120/1/1), [Manjummel Boys](https://embed.vidsrc.pk/movie/tt26458038), [Marco](https://embed.vidsrc.pk/movie/tt29383379).

### Inferences

- Next useful gate: confirm spoken Malayalam on one started film and one started episode, accepting single original-language audio. Then test actual Veil iframe behavior and repeatability.
- Keep native handoff as an independent evaluation: supported URL acquisition, expiration, required headers/session state, seeking/ranges, codecs and platform playback need explicit tests. Browser MP4 206 alone proves none of those outside the provider page.
- Do not add a Malayalam badge, claim additional independent coverage, or substitute VidSrc.pk metadata for source-specific audio verification based on this pass.

### Gaps

- Native playback/handoff **UNTESTED**; no verified direct-HLS manifest obtained in these six flows.
- No provider-wide outage or universal title absence inferred from the bounded failures.
- No app implementation or integration decision was executed; this deliverable is research evidence and recommendation only.
