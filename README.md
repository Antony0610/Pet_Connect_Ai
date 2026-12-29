# 🐾 PetConnect AI — Clinical Health & Companion Care Ecosystem

[![Release](https://img.shields.io/badge/Release-v1.0.4-0F4C3A?style=for-the-badge&logo=github&logoColor=white)](https://github.com/Antony0610/Pet_Connect_Ai/releases/tag/v1.0.4)
[![Web Portal](https://img.shields.io/badge/Web%20Portal-petconnectai.vercel.app-9A6F22?style=for-the-badge&logo=vercel&logoColor=white)](https://petconnectai.vercel.app)
[![Flutter](https://img.shields.io/badge/Flutter-3.44.9-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.12.2-0175C2?logo=dart)](https://dart.dev)
[![React](https://img.shields.io/badge/Web%20Portal-React%2019%20%2B%20Vite-61DAFB?logo=react)](web_portal)
[![Supabase](https://img.shields.io/badge/Supabase-Postgres%20%2B%20Auth%20%2B%20Edge%20Functions-3ECF8E?logo=supabase)](https://supabase.com)
[![Gemini](https://img.shields.io/badge/Google%20Gemini-Flash--Lite%20%7C%20Helium%20%7C%203.8%20Flash-8E75B2?logo=google)](https://deepmind.google/technologies/gemini/)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

**PetConnect AI** is a multi-portal companion health, safety, and veterinary care ecosystem built with **Flutter**, **React 19 + Vite**, and **Supabase**. It pairs a **Clinical Herbarium** design system (**Warm Bone** light + **Obsidian Pine** dark) across 4 role-scoped Android portals and a zero-install public web portal for emergency QR passes, vaccine verification, lost-pet recovery, adoptions, and cross-device password resets.

---

## 📱 Android App & Web Portal

| Surface | Link / Identifier | Notes |
| :--- | :--- | :--- |
| **Latest Release** | [**GitHub Release v1.0.4**](https://github.com/Antony0610/Pet_Connect_Ai/releases/tag/v1.0.4) | `PetConnectAI-v1.0.4.apk` (Android 5.0+) |
| **Public Web Portal** | [**petconnectai.vercel.app**](https://petconnectai.vercel.app) | QR passes, registry checks, adoptions, password reset |
| **Android Package** | `com.petconnect.ai.petconnect_ai` | HTTPS App Links for `/emergency`, `/missing`, `/adopt`, `/verify`, `/reset-password` |

> [!NOTE]
> Compiled `.apk` / `.aab` binaries and `config.prod.json` are excluded from Git tracking. Download releases from [**GitHub Releases**](https://github.com/Antony0610/Pet_Connect_Ai/releases) or compile locally using `--dart-define-from-file`.

---

## ✨ Key Platform Features

### 1. 🤖 AI Care Assistant & Hardened Gemini Cascade
- **Speed-Ordered Edge Function Cascade** (JWT-verified, server-side `GEMINI_API_KEY`, rate-limited, returns active `model` + `latency_ms`):
  1. `gemini-3.5-flash-lite` *(Primary default — fastest TTFT, highest free-tier RPM)*
  2. `gemini-3.1-flash-lite` *(Fast backup)*
  3. `gemini-helium` *(Balanced everyday reasoning)*
  4. `gemini-3.8-flash` *(Deep complex veterinary triage)*
- **Chat-Scoped Context Switcher:** Choose **General / Common**, **All Pets**, or a **Specific Pet** independently of the global selected pet.
- **Modern Streaming UI & Composer:** Newline-preserving Markdown rendering (headings, nested lists, tables, blockquotes, horizontal rules, inline code, links), taller multi-line composer with `Enter`-to-send on desktop, clear button, character counter, and smooth 60fps `ValueNotifier`-driven voice waveform.
- **Visual Symptom Scanner & Bilingual Voice Input:** Camera/gallery symptom checks saved to health scans, plus speech recognition (`en_IN` & `ml_IN`).

### 2. 🧸 Sculpted 3D Mascot Companions & 360° Studio
- **4 Procedural Ceramic-3D Guides:** **Aero Bot**, **Neko Companion**, **Pup Companion**, and **Astral Explorer**.
- **Single-Page 360° Studio:** Drag freely to rotate 360° with velocity inertia and preview **Wave**, **360°**, **Celebrate**, and **Peek** emotes on a single screen.
- **Autonomous Dashboard Reactions:** Tab-weighted ambient reactions (`Home`, `Community`, `Collar`, `Profile`) on jittered 10–18s timers with zero `setState` spam and 6 battery/UX pause gates (`TickerMode`, Studio open, reduced motion, app lifecycle, active route, active drag/emote).

### 3. 🎨 Clinical Herbarium Light & Dark Parity + Smooth Performance
- **Warm Bone** light (`#F6F3EC`) and lifted **Obsidian Pine** dark (`#0E1210` / `#161D19` / `#1C2420`) themes with warm translucent chalk hairlines.
- **WCAG-Verified Quick Action Tiles:** 8 mineral-pigment token pairs (`Pine`, `Slate`, `Teal`, `Plum`, `Indigo`, `Brass`, `Terracotta`, `Sage Iron`) with `constraints.maxWidth`-driven responsive grids (2×2 on compact phones, 4-col on tablets).
- **Performance Optimizations:** `cached_network_image` disk + memory caching with DPR decode bounds across feeds, stories, messages, and avatars; off-tab `TickerMode` & GPS stream pausing; zero `BackdropFilter` inside scrolling cards; crisp `180–200ms` transitions; and one-shot community pull-to-refresh cache invalidation.

### 4. 🛰️ Smart Collar Tracking & Honest Empty States
- **OpenStreetMap Live Map:** Real GPS waypoints, configurable geofence rings, recenter control, and location history sheet powered by live Supabase records.
- **Zero Fake Telemetry:** When no collar hardware is paired or no activity is logged, dashboards display honest empty states instead of hardcoded vitals.

### 5. 🏥 Health Passport, Document Vault & Veterinary EMR
- **Real Computed Health Summary:** Shared `petHealthSummaryProvider` across Home, My Pets, and Health Passport driven by vaccinations, treatments, and upcoming appointments.
- **Document Vault:** In-app preview, download, share, and delete for prescriptions, bills, and clinical PDFs.
- **Veterinarian Portal (`/vet`):** Triage queue, appointment scheduling, SOAP clinical notes, pharmacy inventory, and verifiable PDF prescription generation.

### 6. 💬 Community Hub, Nearby Companions & Realtime Messaging
- **Real Location-Aware Nearby Pets:** Distance-based companion matching excluding the signed-in owner's own pets.
- **Portal-Aware Messaging & Feeds:** Direct messages, comments, likes, bookmarks, and adoption listings routed cleanly across Owner, Vet, and Rescue portals.

### 7. 🔐 Auth, Cross-Device Password Reset & Email Templates
- **3-Step In-App Password Recovery:** `Email → 6-Digit OTP → New Password` inside Flutter (eliminates cross-device PKCE verifier mismatches) with live password strength meter and safe `canPop()` navigation.
- **Prefetch-Safe Web Reset (`/reset-password`):** Supports `?token_hash=...&type=recovery` with an explicit confirmation button (prevents corporate mail scanners from burning single-use tokens), manual 6-digit OTP entry, explicit expired-link error banners, and local session cleanup after update.
- **Version-Controlled Email Templates (`supabase/templates/`):** Clinical Herbarium HTML templates for **Confirm signup**, **Reset password**, **Magic link / OTP**, and **Password changed** security notifications.

### 8. 🌐 Public Emergency Web Portal (React 19 + Vite)
- `/` — Overview, live showcase & APK download card synced with GitHub Releases
- `/emergency` — First responder emergency health dossier
- `/missing` — Lost pet radar & sighting submission
- `/adopt` — Community adoption directory
- `/verify` — Immunization & rabies certificate verification (SHA-256 registry digest)
- `/reset-password` — Cross-device password recovery

---

## 🏛️ Multi-Portal Architecture

```text
┌───────────────────────────────────────────────────────────────┐
│                         PetConnect AI                         │
├───────────────┬───────────────┬───────────────┬───────────────┤
│   Pet Owner   │ Veterinarian  │   Volunteer   │ Administrator │
│    (/owner)   │    (/vet)     │   (/rescue)   │   (/admin)    │
├───────────────┴───────────────┴───────────────┴───────────────┤
│                 Public Web Portal (React SPA)                 │
│  /emergency · /missing · /adopt · /verify · /reset-password   │
└───────────────────────────────────────────────────────────────┘
```

### Project Layout

```text
Pet_Connect_Ai/
└── petconnect_ai/
    ├── android/               # Native Android runner + verified HTTPS App Links
    ├── assets/                # Brand icons, illustrations, and mascot assets
    ├── lib/
    │   ├── core/              # Env config, design tokens, theme, secure storage
    │   ├── features/          # Clean Architecture feature modules (4 portals, AI, Collar, Storage, Realtime)
    │   ├── router/            # GoRouter shell branches, transitions & fail-closed RouteGuard
    │   └── shared/            # Reusable tiles, cards, avatars, cached images, motion primitives
    ├── supabase/
    │   ├── functions/         # Hardened Deno Edge Functions (ai-assistant, ai-symptom-scan, ai-report-generator)
    │   ├── migrations/        # PostgreSQL schema, RPCs & RLS policies
    │   └── templates/         # Brand-matched Auth email HTML templates
    ├── test/                  # Unit & widget tests (auth, router, AI chat, mascot, contrast, perf)
    ├── web_portal/            # React 19 + TypeScript + Vite SPA (deployed on Vercel)
    └── config.example.json    # Compile-time configuration template
```

---

## 🔒 Security & Configuration

- **Zero Secrets in Git:** Keep `config.prod.json`, `android/key.properties`, `.env`, and compiled APKs out of version control.
- **Hardware-Backed Session Storage:** Persists Supabase sessions using `FlutterSecureStorage` (`encryptedSharedPreferences`).
- **Fail-Closed Route Guards & RLS:** Privileged routes (`/admin`, `/vet`, `/rescue`) fail closed until server profile verification finishes; PostgreSQL RLS enforces row ownership and privileged column protection.
- **Server-Side AI Secrets:** Configure `GEMINI_API_KEY` in **Supabase → Edge Functions → Secrets** (never shipped in client bundles). All AI Edge Functions enforce `verify_jwt: true`, `x-goog-api-key` headers, strict CORS origins, SSRF host checks, and rate limiting.

---

## 🛠️ Local Development & Release Build

### 1. Flutter Mobile App

```bash
cd petconnect_ai
flutter pub get

# Copy and fill compile-time public config (never commit config.prod.json)
cp config.example.json config.prod.json

# Run tests & static analysis
flutter test --no-pub
dart analyze lib test

# Run locally
flutter run --dart-define-from-file=config.prod.json

# Build release APK (configure android/key.properties for production signing)
flutter build apk --release --dart-define-from-file=config.prod.json
```

### 2. Web Portal

```bash
cd petconnect_ai/web_portal
npm install
npm run dev      # Local dev server
npm run build    # Type-check (tsc) + production build (dist/)
```

### 3. Supabase Auth Email Templates

1. In **Supabase Dashboard → Authentication → URL Configuration**, set **Site URL** to `https://petconnectai.vercel.app` and add `https://petconnectai.vercel.app/reset-password` + `https://petconnectai.vercel.app/**` to Redirect URLs.
2. In **Authentication → Emails**, paste the 4 HTML files from `supabase/templates/` (`confirm_signup.html`, `reset_password.html`, `magic_link.html`, `password_changed.html`).
3. Confirm **Email OTP Length** is set to **`6`** under **Authentication → Sign In / Providers → Email**.

---

## 📄 License

This project is licensed under the MIT License — see [LICENSE](LICENSE) for details.
