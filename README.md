# Unscroll

Instagram with only your people: stories, messages, and posts from accounts you follow. There's no Reels tab, no suggested posts, no ads (in the feed or in stories) and no "get the app" popups. A session timer runs at the top, and the app locks when you hit your limit. A reel a friend sends you in a DM still opens, but only that reel. Swiping to the next one is blocked.

## How it works

Instagram has no public API for the feed, stories or DMs, so Unscroll is a native shell around Instagram's mobile website (`instagram.com`). It works like a content-blocking browser extension. You log in on Instagram's own page, and the session lives in the app's web storage.

Two scripts are injected into every page before Instagram's own code runs:

- **`rules.js`**: pure routing rules, unit-tested.
  - `/reels/` is always blocked.
  - `/reel/<id>` is allowed only when opened from `/direct/…`.
  - Moving from an allowed reel to a different reel bounces back.
  - A post page (`/p/<id>`, `/reel/<id>`) that moves to a different post without a tap or Back is a swipe viewer moving along, so it bounces back too.
  - Opening and closing a post's comments (`/p/<id>/comments/`) keeps the post you were allowed to open.
  - Your own reels open from your profile, and your profile keeps its Reels tab. Your username is read from the profile button in Instagram's tab bar (or the "Edit profile" link on your profile).
  - The swipeable `/reels/<id>` viewer is rewritten to the single-post `/reel/<id>` page.
  - Optionally, Home is sent to Instagram's separate Following view (`/?variant=following`). This is off by default; Home itself is filtered.
  - Explore opens in place with its grid hidden, keeping the search box.
- **`filter.js`**: applies those rules. It only examines content as it appears (new posts, new popups) rather than rescanning the whole page, so it stays out of Instagram's way while pages load.
  - Watches `pushState`, `replaceState` and `popstate`, and cancels taps on blocked links.
  - Hides the page during a redirect.
  - Removes feed posts that show a **Follow** button (you don't follow that account) or are labeled **Sponsored**. New posts are checked before the browser paints them, Instagram's re-rendered copies of a removed post are hidden from memory, and removing a post above you scrolls by the same amount, so the feed doesn't jump while you scroll.
  - Freezes any vertical swipe viewer that holds video, and on a single post page snaps you back if a different video takes over the screen. This catches swiping even when Instagram doesn't change the address.
  - Removes the "Suggested for you" blocks, feed reels, and the Reels tab, then spaces the remaining tabs evenly. A suggestions block is hidden on its own; the profile header, tabs, stories and forms around it never are, so short profiles stay visible.
  - When every post on Home was hidden (an account that follows no one), shows a short note saying why instead of a blank page.
  - Hiding a post you've already scrolled past waits until scrolling stops, so the page never jumps mid-flick.
  - Pinch a post photo or a profile photo to zoom it. It springs back when you let go.
  - Presses "Not now" on "get the app" popups and hides app banners. Text inside DMs is never touched.
  - Blacks out sponsored stories and skips to the next story.
  - Reports the page's background color, so the areas around the page match it exactly.

## Run it on your iPhone

1. Open `Gram.xcodeproj` in Xcode.
2. Select the **Unscroll** target → **Signing & Capabilities** → choose your **Team** (a free Apple ID works). Change the bundle ID if Xcode says it's taken.
3. Select your iPhone and press **Run**. First time only: trust your developer certificate in Settings → General → VPN & Device Management.

## Layout

- The web view handles the keyboard itself, like Safari, so message bars stay put when you type.
- Pages with Instagram's tab bar (Home, Search, profiles) reach slightly into the home-indicator area, so the tab bar sits lower.
- Chats and stories keep the full bottom margin, so their message bar is clear of the home indicator's gesture zone.

## Settings

Open Settings by **tapping the timer at the top** (it has a gear icon). You can also tap anywhere with two fingers twice, or long-press the app icon and choose **Settings**. Settings can't be opened during a lockout.

| Setting | Default |
| --- | --- |
| Show timer at the top (today's total) | On |
| Time limit (Off, 5 min–2 hr) | 10 min |
| Limit counts (per session / per day) | Per session |
| Locked out for, per-session limit only (don't lock, 5 min–2 hr) | 15 min |
| Open the Following view instead of Home | Off |
| Hide suggested posts & accounts | On |
| Hide ads in feed & stories | On |
| Hide reels in feed & profiles | On |
| Open reels sent in messages | On |
| Hide Explore grid (search still works) | On |
| Hide "Open app" prompts | On |
| Reels tab | Always hidden |

## Screen time

- The timer at the top shows your total time in the app today. It keeps counting across closes and reopens, and resets at midnight.
- **Per session** limit: when one session passes the limit, a "Time's up" screen shows and playback stops. It stays locked for the lockout time. Short trips out of the app don't reset a session; being away for 5 minutes does.
- **Per day** limit: once today's total passes the limit, the app stays locked until midnight.
- While locked, reopening the app shows a countdown instead of Instagram.

## Limitations

- Everything is limited to what Instagram's mobile website supports. That covers the feed, stories, DMs, profiles, search, likes, comments and posting photos. It does not include push notifications, posting stories, or going live.
- When Instagram changes its website, the routing rules keep working because they depend only on URLs. Some cosmetic hiding, which depends on page text such as "Suggested for you" and "Sponsored", may need updating.

## Privacy and the App Store

Unscroll collects nothing; see [PRIVACY.md](PRIVACY.md). Before submitting to the App Store, read [APP_STORE.md](APP_STORE.md): what's handled, what to enter in App Store Connect, review notes, and the review risk that's left.

## Tests

```sh
npm install      # once, installs jsdom
npm test         # routing rules, page cleanup, DM reels, popups, story ads, feed scrolling, swipe bypasses
npm run bench    # filter CPU cost on a large, changing feed
```

Debug builds also accept `-mockPage /path/to/page.html`, which renders a local page as instagram.com so the filters run on it (add `-mockURL https://www.instagram.com/direct/t/1/` to choose the address), and `-limitSeconds 20` to shorten the session limit.

The project is generated with [XcodeGen](https://github.com/yonaskolb/XcodeGen) from `project.yml`.

## Native Instagram posting windows

Settings → **Post with purpose** adds optional Screen Time protection for the separate native Instagram app. Your Unscroll login remains independent, so you can keep your personal account here and your professional account in Instagram.

1. Tap **Choose Instagram**, allow Screen Time access if prompted, expand the app category and select **only Instagram**, then tap **Done**. Protection turns on when you save.
2. Choose a posting window (default **5 minutes**) and cooldown (default **180 minutes**).
3. Tap **Unlock Instagram**. The window counts wall-clock time, including time outside Instagram. Finish early to immediately re-lock it.
4. Once the window ends, Instagram stays blocked and hidden. After the cooldown you can manually start another window; it does not open automatically. Settings, app selection, and disabling protection are frozen until the original cooldown expires. Unused minutes do not accumulate.

This blocks an entire native app using `application.blockedApplications`, without supplying website tokens; it cannot enforce a particular account or a posting-only interface. Apple's picker uses private tokens, so Unscroll cannot verify the selected app is Instagram. Permission revocation, deleting Unscroll, and changes to the device clock are outside this self-control feature's guarantees. No tamper-proof or permanent lock is promised.

### Screen Time signing and verification

Both targets need a paid Apple Developer team, the Family Controls entitlement, and the same App Group (`group.com.marshallz.unscroll`). If changing bundle IDs, update the App Group in both entitlements files and `Shared/PostingGate.swift`. The original free-account instructions above apply to the previous version without these capabilities. App Store/TestFlight distribution needs Apple's Family Controls distribution approval for **both** `com.marshallz.unscroll` and `com.marshallz.unscroll.PostingMonitor`.

The monitor runs in a Device Activity extension, independently of Unscroll. Apple requires monitoring intervals of at least 15 minutes, so short windows use a longer schedule with an end warning at the intended deadline. App foreground/Settings also reconcile the native app block. Instagram is hidden from the Home Screen while blocked and restored for posting windows. Existing shield overlays are cleared during migration; cooldown deadlines are preserved. Screen Time callbacks are system-managed and are not a hard real-time guarantee; the later interval-end callback is a fallback. **Verify timing on a signed physical iPhone before relying on the block.** A simulator build cannot verify shielding, entitlements, or callbacks.

Physical-device checklist:

- Select Instagram, enable protection, and confirm Instagram is blocked while Unscroll still works.
- Unlock for 1 minute; leave/force-quit Unscroll and keep Instagram foregrounded. Check the end-warning blocks Instagram again near the deadline.
- Repeat with the phone locked, across midnight, and after restarting the phone. Check the native app block and stored cooldown after reopening.
- Finish early; verify the original cooldown remains and relaunching cannot start another window or change settings.
- Deny/revoke Screen Time permission; verify the authorization prompt returns. Re-authorize during a cooldown and verify it is preserved.
- At cooldown expiry, confirm Instagram remains blocked until a new manual window starts.

Pure deadline checks: `swiftc Shared/PostingWindow.swift Tests/PostingWindow/main.swift -o /tmp/unscroll-window-tests && /tmp/unscroll-window-tests`.
