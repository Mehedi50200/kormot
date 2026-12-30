# kormot — landing page

> **kormot** (Bengali: *hard work*) — a premium landing page for a software studio that builds SaaS products and custom software.

A single-page, Awwwards-style marketing site built with vanilla HTML/CSS/JS, **GSAP** (scroll-triggered storytelling) and **Three.js** (an interactive shader-driven particle hero).

## Highlights

- **Interactive 3D hero** — a 22k-point sphere morphed by a custom simplex-noise vertex shader, reacting to the pointer. Pauses off-screen, caps pixel ratio, and downgrades on mobile.
- **GSAP storytelling** — preloader, masked headline reveals, per-character title splits, scrubbed word-brightening intro, pinned horizontal "process" scroll, animated counters, parallax footer wordmark.
- **Distinctive identity** — Syne display type + Manrope body + JetBrains Mono details, on a dark canvas with an electric-lime accent and film grain.
- **Premium micro-interactions** — custom cursor, magnetic buttons, card tilt + cursor-follow glow.
- **Accessible & resilient** — semantic landmarks, `aria` labels, full `prefers-reduced-motion` support, graceful fallback if CDNs fail, keyboard-friendly nav, mobile menu.
- **Responsive** — fluid `clamp()` type and layouts from large desktop down to small phones.

## Sections

Hero · Marquee · Intro/value · SaaS products · Custom software services · Selected work (case studies) · Process · Tech stack · Testimonials & clients · CTA / contact · Footer.

## Run locally

No dependencies. ES modules require http, not `file://`. Same preview path as the ayahora and kpp sites:

```bash
node web/build.mjs
firebase emulators:start --only hosting:web
# open http://localhost:5050
```

The emulator serves the last build from `web/public/`, so rebuild after each change. Restart the emulator when Hosting headers in `firebase.json` change.

## Version

The site version lives in `web/VERSION`. Bump it before a release:

```bash
./scripts/update-version.sh --web --patch
```

`--minor` and `--major` work the same way. The script only edits the file; commit the bump yourself. After a successful Hosting deploy, the matching tag is `web/v<version>`.

## Deploy

Firebase Hosting target `web` on project `kormot-web`.

| URL | Role |
| --- | --- |
| https://kormot.com | Canonical site |
| https://www.kormot.com | Redirects to `kormot.com` |
| https://kormot-web.web.app | Firebase default URL |

From the repo root, after a local preview, on a commit that is in `origin/prod`:

```bash
./scripts/deploy-web.sh
```

Firebase `predeploy` builds the site with `node web/build.mjs`. That tags `web/v<version>` and creates the GitHub Release after the deploy. Raw `firebase deploy --only hosting:web` still works but does not tag. The wrapper refuses to deploy unless `HEAD` is in `origin/prod` and web sources are committed, so merge into `prod` and check out `prod` first.

### Namecheap (`kormot.com`)

Both hostnames are attached on the `kormot-web` Hosting site. `www.kormot.com` 301s to `https://kormot.com`. Add these records and leave the existing `ayahora` / `kpp` CNAMEs alone:

| Host | Type | Value |
| --- | --- | --- |
| `@` | A | `199.36.158.100` |
| `@` | TXT | `hosting-site=kormot-web` |
| `_acme-challenge` | TXT | `61y6WC_NYB2Ux-PuYFqvaKwXmx6X_Z2pP2G2e4_zTVo` |
| `www` | CNAME | `kormot-web.web.app` |
| `_acme-challenge.www` | TXT | `FmxPbp6GTcVObb8s9HFATyPf-kRp1tTrRxTMwheiBYw` |

## Branches

Same as ayahora and kpp: feature branches merge into `dev`. `dev` merges into `prod`. There is no `stage` branch.

| Branch | Deploys the site? |
| --- | --- |
| `dev` | No. Pull requests into `dev` or `prod` only run `node web/build.mjs` and check that the site files exist and that `web/VERSION` is `X.Y.Z`. |
| `prod` | Yes, only when `web/`, `firebase.json`, or `.firebaserc` changed. A merge that does not touch those files does not deploy. |

Push to `prod` tags and releases via CI only after that Hosting deploy succeeds. The same web version is not tagged twice. To deploy when web files did not change: **Actions → Web hosting → Run workflow**, branch **`prod`**, tick **Deploy web**.

The repo secret `FIREBASE_SERVICE_ACCOUNT` must be a Google service-account JSON key that can deploy Hosting on `kormot-web`. The workflow is [`.github/workflows/web-hosting.yml`](.github/workflows/web-hosting.yml).

## Structure

```
kormot/
├── web/
│   ├── VERSION         # site version, X.Y.Z
│   ├── build.mjs       # copies the site into web/public (git-ignored)
│   ├── index.html      # markup + CDN imports (GSAP UMD, three via importmap)
│   ├── css/styles.css  # design system + all section styles
│   ├── js/
│   │   ├── main.js     # preloader, cursor, GSAP animations, interactions
│   │   ├── i18n.js
│   │   └── three-hero.js
│   └── img/work/       # selected-work captures
├── scripts/
│   ├── update-version.sh
│   ├── deploy-web.sh
│   └── tag-web-release.sh
├── firebase.json
├── .firebaserc
└── README.md
```

## Notes

- GSAP and Three.js load from CDNs; an internet connection is needed for the full experience. If they fail to load, content is revealed via a fallback so the page stays usable.
- All copy, products, and case studies are illustrative placeholders for the fictional **kormot** studio.
