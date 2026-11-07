# Additional movie streaming providers

Research date: 2026-10-17. Read-only application inspection; HTTP retrieval of public documentation and documentation text bundled in official homepages. No browser playback, title availability, stream extraction, or DRM testing performed. “Reachable” below means documentation/site response only, not working playback.

## 1. What do Player 1 and Player 2 actually use?

### Takeaway
Visible Player 1 is CineSrc; Player 2 is VidSrc at `vsembed.ru`. These are native-resolution selections, not enum values `one` and `two`, and they do not automatically fail over between providers.

### Cited Findings
- UI labels bind Player 1 to server five and Player 2 to server six. Native view maps five to `NativeProvider.cinesrc`, six to `NativeProvider.vidsrc`. — [UI lines 95–113](../../lib/src/features/detail/widgets/detail_playback_server_sheet.dart#L95), [native mapping lines 117–120](../../lib/src/features/native_player/view/native_player_view.dart#L117)
- Both targets initially carry a CineSrc identity URL and require a positive TMDB ID. Actual Player 2 entry is rewritten to `https://vsembed.ru/embed/movie/{tmdb}` or `/embed/tv/{tmdb}/{season}/{episode}`. Player 1 uses `https://cinesrc.st/embed/movie/{tmdb}` or `/embed/tv/{tmdb}?s={season}&e={episode}`. — [targets lines 66–79](../../lib/src/features/embeded_player/utils/playback_target.dart#L66), [provider rewriting](../../lib/src/features/native_player/repository/provider_stream_resolver.dart#L7), [URL builders](../../lib/src/features/detail/utils/playback_entry_url.dart#L28)
- Android/iOS resolution uses a headless WebView with injected stream-capture code, then hands the resolved stream to `VideoPlayerController.networkUrl`; default resolution timeout is 25 seconds, initialization another 25 seconds. This differs from simply displaying the provider iframe. — [resolver lines 12–23, 59–110](../../lib/src/features/native_player/repository/cinesrc_stream_resolver.dart#L12), [native handoff lines 185–236](../../lib/src/features/native_player/view/native_player_view.dart#L185)
- Web Player 1 calls authenticated `https://api.vexellab.com/veil-player/resolve`, explicitly requesting `cinesrc`; returned HLS must belong to that service's `/session/` path. Player 2 is blocked on web. — [web resolver](../../lib/src/features/native_player/repository/web_stream_resolver.dart#L23), [launcher lines 23–32](../../lib/src/features/embeded_player/utils/playback_launcher.dart#L23)
- Resolver asserts exactly one provider and throws after failure. “Open embedded player” opens the **same selected provider**, not another catalog. No `PlaybackTarget` branch supplies `fallbackUrls`. — [resolver lines 34–71](../../lib/src/features/native_player/repository/provider_stream_resolver.dart#L34), [embedded fallback lines 356–365](../../lib/src/features/native_player/view/native_player_view.dart#L356), [targets](../../lib/src/features/embeded_player/utils/playback_target.dart)
- Other coded mappings: enum one → VidSrc; two → CineJoy; three → CineSrc embed; four → VidLink. Thus CineJoy/VidLink are already coded, not newly discovered providers. A generic launch checker only skips HTTP 404 or several unavailable-body phrases; other statuses/empty bodies are not proof of playable media. — [targets](../../lib/src/features/embeded_player/utils/playback_target.dart#L25), [checker lines 166–195](../../lib/src/features/detail/utils/playback_entry_url.dart#L166)

### Inferences
- Adding provider iframe URLs could offer alternative embedded playback, but would not automatically extend current native resolution or web backend support.
- A failed native resolution does not establish missing catalog coverage: timeout, changed page behavior, or playback failure can produce similar symptoms.

### Gaps
- No failing title IDs, device logs, or backend diagnostics supplied; root cause and actual coverage differences remain unmeasured.

## 2. Which additional providers have verifiable public integration information?

### Takeaway
Six candidate groups checked. VidFast, VidRock, and 2Embed exposed usable first-party endpoint documentation. Videasy, VidPlus, and additional VidSrc domains could not be sufficiently verified from this environment. None was playback-tested or confirmed to provide a supported public direct-HLS API.

### Cited Findings

| Candidate | Documented IDs and embed endpoints | Events / error signals | Cost, ads, and observed public status |
|---|---|---|---|
| **VidFast — strongest documented candidate** | TMDB or IMDb (`tt` prefix), movies and TV. Current documentation explicitly recommends **`https://vidfast.vc/movie/{id}`** and **`https://vidfast.vc/tv/{id}/{season}/{episode}`**, despite documentation being served at `.pro`. Iframe examples; `startAt`, `autoPlay`, subtitles and server selection options. | `postMessage` type `PLAYER_EVENT`; `play`, `pause`, `seeked`, `ended`, `timeupdate`, `playerstatus`. `getStatus` returns time, duration, playing/muted/volume state. **Not a documented unavailable-content/error event.** | `.pro` homepage/documentation bundle and `.vc` homepage reachable. Public embed examples omit API keys. No pricing guarantee or ad-free commitment found in reviewed docs. [Official homepage/docs](https://vidfast.pro/#docs), [official documentation bundle](https://vidfast.pro/assets/index-DJ2HJMj7.js), [recommended host](https://vidfast.vc/) |
| **VidRock — second documented candidate** | TMDB and IMDb, movies and TV. **`https://vidrock.net/movie/{id}`**, **`https://vidrock.net/tv/{id}/{season}/{episode}`**. Documentation constructs URLs from current homepage origin. Iframe examples; autoplay, autonext, theme options. | Documented `PLAYER_EVENT` messages: `play`, `pause`, `seeked`, `ended`, `timeupdate`, with time/duration and content identity. No documented unavailable-content event found. | Homepage and documentation bundle reachable. Public examples omit API keys; pricing/ad-free terms not established. Homepage includes `aclib.js`; this alone does not establish ad frequency or behavior. [Official homepage](https://vidrock.net/), [official documentation bundle](https://vidrock.net/assets/index-BWWyXXb7.js) |
| **2Embed — additional documented alternative** | TMDB and IMDb. **`https://www.2embed.cc/embed/{id}`**; TV **`https://www.2embed.cc/embedtv/{id}&s={season}&e={episode}`**; full seasons `/embedtvfull/{id}`. TV's unusual `&s=` syntax is reproduced exactly from official page, not corrected or tested. | No parent-window event/error contract found on reviewed page. Separate JSON API is described as **metadata**, not direct playable HLS. | Homepage/documentation reachable; notice says it is “backing up all the movies and tv-series please bear with us.” Public embed examples omit keys; pricing, ads and limits unspecified. [Official endpoint/API page](https://www.2embed.cc/#api) |
| **Videasy — unverified lead** | No endpoint/ID-support assertions: official-site/doc retrieval failed. | Unknown. | `www.videasy.net`, `videasy.net`, `docs.videasy.net` and docs `/llms.txt` timed out. Cannot determine current public service availability, pricing or ads. [Site checked](https://www.videasy.net/), [docs checked](https://docs.videasy.net/) |
| **VidPlus — unverified lead** | No endpoint/ID-support assertions without retrieved first-party docs. | Unknown. | Webfetch returned HTTP 522; independent curl request returned a Cloudflare challenge/403. This is not proof of universal downtime. Pricing/ads unknown. [Site checked](https://vidplus.to/) |
| **VidSrc variants — unverified, not presumed independent** | Existing app already uses `vsembed.ru`. No additional variant endpoint asserted from memory. | Unknown. | `.xyz`, `.me`, `.net`, and `www.vidsrc.to` timed out; `.cc` timed out via webfetch and returned Cloudflare block/403 via curl. Ownership, affiliation, catalog independence, pricing and ads unverified. [xyz](https://vidsrc.xyz/), [me](https://vidsrc.me/), [net](https://vidsrc.net/), [to](https://www.vidsrc.to/), [cc](https://vidsrc.cc/) |

### Inferences
- Prioritize an **embedded-playback evaluation** of VidFast and VidRock, then 2Embed. This ranking reflects documentation quality and fetchability, not measured coverage or reliability.
- Public, keyless embed examples suggest low integration friction, but do not prove unlimited free service, ad-free playback, or stable commercial terms.
- Provider-supplied progress events help measure playback starting; they do not constitute a catalog availability API. Direct HLS endpoints must not be inferred from iframe URLs or internal player code.

### Gaps
- No verified pricing schedules, ad frequency, quotas, service-level guarantees, or public direct-HLS contracts found for the three documented candidates. Their suitability as **free** ongoing services therefore remains conditional.
- Context7 lookup for VidFast returned no library; Videasy returned unrelated libraries. No relevant Context7 ID was available to query, so findings use first-party live pages and their published documentation bundles.
- Additional lead `https://multiembed.mov/` returned HTTP 403; not shortlisted as a verified option.

## 3. What would actually improve failed-title handling?

### Takeaway
Separate “native resolver failed” from “provider cannot play this title.” Evaluate documented embeds against specific failed titles before choosing another integration or promising more coverage.

### Cited Findings
- Current native fallback reuses the same provider and provider selection is deliberately single-source. This limits cross-provider recovery today. — [same-provider fallback](../../lib/src/features/native_player/view/native_player_view.dart#L356), [single-provider resolver](../../lib/src/features/native_player/repository/provider_stream_resolver.dart#L34)
- VidFast describes itself as an aggregator of third-party sources; 2Embed also says videos are hosted on third-party services. More brands therefore do not establish independent upstream catalogs. — [VidFast footer in official bundle](https://vidfast.pro/assets/index-DJ2HJMj7.js), [2Embed disclaimer](https://www.2embed.cc/)

### Inferences
- Suggested next evaluation: use user-reported failed TMDB IDs plus known-working controls; compare current provider's embedded result with VidFast/VidRock/2Embed on target devices. Record actual playback start, time to start, movie/episode correctness, subtitles, resume behavior and ads/popups.
- If integrating later, use explicit alternate-provider choices first. Automatic failover needs provider-specific, origin/source-validated events and bounded startup timeouts; neither iframe `load` nor HTTP 200 proves playback. Lack of progress may also mean paused/autoplay-blocked playback, not absent content.
- Keep unsupported native resolution separate from embedded support. No extraction or DRM circumvention is required for evaluating these documented iframe interfaces.

### Gaps
- Larger coverage, independent sources, working playback, and permanent free availability are **not established**. No app files changed by this research.
