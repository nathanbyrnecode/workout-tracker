# Decisions

Short records of settled questions, so they are not reopened in every session.
To change one, add a new entry that supersedes it; don't edit history.

Status is **Accepted** unless marked **Open**.

## 1. Supabase is the backend

Postgres with row level security, Supabase Auth (Google and Apple), and Deno
edge functions. No local database: the earlier on-device store was removed
(`lib/util/legacy_database_cleanup.dart` deletes what it left behind). All
access goes through `supabaseClientProvider`.

## 2. Riverpod 3 with code generation

State lives in `@Riverpod` notifier classes with record-typed state. Generated
`*.g.dart` files are committed so the app builds without running `build_runner`.
No other state management library.

## 3. No router package

Tabs are switched with `setState` in the app shell and other screens are pushed
with `Navigator`. The redesign has eight screens and no deep links, so a router
would add weight without solving a problem. Revisit only if deep links or web
are added.

## 4. Liquid glass: `liquid_glass_renderer`, with a `BackdropFilter` fallback

**Superseded by 15.** Kept for history.

Used on the tab bar and the Current/Previous toggle only. Where the package is
not supported (Android, older iOS), fall back to `BackdropFilter` (blur 24,
saturation about 1.9) with a translucent fill, a 1px light border and a top
inner highlight, as described in the design README. Both paths sit behind one
widget so screens don't branch on platform.

## 5. Fonts are bundled, not fetched

Geist and Geist Mono ship as assets and are used through `AppTypography`.
`google_fonts` fetches at runtime, which makes golden tests non-deterministic
and the first launch dependent on the network. `google_fonts` is no longer a
dependency.

## 6. Icons are Lucide

The design's line icons map onto Lucide. Use one icon package, not a mix with
Material icons.

## 7. Place search provider

**Settled by 16.** Kept for history.

The prototype mocks place search. The choice is between Google Places and
Apple MapKit search; it affects cost, API keys and Android support. Until it is
decided, place search sits behind an interface with a fake implementation, and
the real provider is its own task. Decide before starting that task.

## 8. `geolocator` for "Use current location"

Request location permission only when the user taps "Use current location",
never at launch.

## 9. Theme defaults to system

The app follows the system light/dark setting until the user picks one under
Profile → Appearance. The choice is stored on the device.

## 10. Redesign work integrates on the `redesign` branch

Task branches start from `redesign` and merge back into it. `main` stays
shippable to TestFlight throughout. `redesign` merges into `main` when the
redesign is complete, or earlier at a point where the app is coherent.

## 11. Golden tests run on Linux only

Text rendering differs between macOS and Linux, so goldens are generated and
compared on Linux only: in CI and in cloud agent sessions. Golden tests carry
the `golden` tag so they can be skipped locally on macOS.

## 12. Colours, radii and spacing come from `AppTokens`

A `ThemeExtension` with dark and light values taken from the design README's
token table. No `Color(0x…)` or `Colors.*` outside `lib/theme/`.
`tool/check_colours.sh` enforces this in CI, with no exceptions.

## 13. Internal docs live in `dev/`

Agent and contributor docs go in `dev/`. The public website and privacy policy
(<https://fittenup.app/privacy>) are not in this repo; they live in the
separate `fittenup-site` repo.

## 14. Flutter version is pinned in `pubspec.yaml`

`environment.flutter` holds the exact version. CI and the cloud session hook
both read it from there, so there is one place to bump.

## 15. Liquid glass: `liquid_glass_widgets` on iOS and Android

Supersedes 4. Glass comes from the `liquid_glass_widgets` package on both
platforms, pinned to an exact version. The package vendors its renderer and
falls back to a lighter shader where Impeller is unavailable, so there is no
hand-written `BackdropFilter` fallback. Still used on the tab bar and the
Current/Previous toggle only; the package's other glass components (cards,
sheets, buttons, app bars) are not used. The design's geometry and tokens take
priority over the package's default look. Golden tests run on Linux without
Impeller, so the golden harness selects a render setting that is deterministic
there and the real glass is checked on devices.

## 16. Place search: OpenStreetMap behind `PlaceSearchService`

Supersedes 7. The design has no map view, only a text search, a nearby list and
"Use current location", so no maps SDK is needed. Place search sits behind a
`PlaceSearchService` interface supplied by a Riverpod provider, so the backend
can be replaced without touching UI. The first implementation uses
OpenStreetMap data: Photon for typed search and Overpass for the nearby list.
Nominatim is not used because its usage policy forbids search-as-you-type.
"© OpenStreetMap contributors" must be shown in the search panel. Tests use a
fake implementation.

## 17. Notifications ship as an empty state

There is no notifications backend. The Notifications screen and the unread dot
are built against a provider that returns no items, so users see an empty
state rather than placeholder content. A real source is separate work outside
the redesign epic.

## 18. Detail screens keep the tab bar; Summary hides it

The design shows the tab bar on the workout detail screens and hides it only
on Welcome and Summary. So the detail screens are shown inside the app shell,
in place of the tab's screen, and Summary is pushed over the shell with
`Navigator`.

## 19. Email sign-in uses 6-digit codes, not links

Email and password sign-in is open to anyone, with the address confirmed
before the first sign-in. Confirmation and password reset both email a
6-digit code that is typed into the sheet, rather than a link. Links would
need deep-link handling (URL schemes, universal and app links, redirect
allow-lists) on both platforms; a code needs none of it. The Supabase email
templates must therefore show `{{ .Token }}`, and the Email OTP length must
stay at 6 to match `emailCodeLength` in `lib/data/email_auth.dart`. Results
and messages never reveal whether an address has an account.

**For now no email is sent.** Supabase's built-in sender only reaches the
project's own team, and editing the templates needs a custom SMTP sender,
which is not set up yet. Email sign-in exists mainly so App Review can sign in
with a demo account. So "Confirm email" is off in the dashboard (sign-up
signs straight in, and an address that already has an account is reported as
`accountExists`), and `emailPasswordResetEnabled` is false, which hides
"Forgot password?". The code-entry and reset steps stay built and tested.
To turn them on: set up custom SMTP, change the "Confirm signup" and "Reset
password" templates to show `{{ .Token }}`, check the Email OTP length is 6,
turn "Confirm email" on, set `emailPasswordResetEnabled` to true, add the
sign-in goldens (they gain the link), and name the email provider in the
privacy policy (`fittenup-site` repo).

The README's Welcome section lists only the Apple and Google buttons and the
Privacy Policy link. Email sign-in adds a quiet "Sign in with email" link
between them (fg, `AppTypography.link`), which moves the buttons up 30px.
Links inside the email sheet use `accentText`, since no design sheet has text
links to copy; Privacy Policy stays muted as the README says.

## 20. App icons come from the designer's icon pack, not a generator

The app icon is the lime 5×5 grid, supplied as a finished pack: an iOS
`AppIcon.appiconset`, and Android adaptive icons (foreground, a
`#0A0B0D` background colour, and a monochrome layer for themed icons on
Android 13+) with legacy PNGs for older devices. The pack's master SVG and
the 512px Play Store image are kept in `design/app-icon/`.
`flutter_launcher_icons` was removed: running it would regenerate every
icon from one PNG and overwrite the adaptive and monochrome layers. iOS
icons must have no alpha channel or App Store Connect rejects the build, so
the pack's PNGs were flattened onto `#0A0B0D` (they were already fully
opaque). `assets/icon/icon.png`, the Welcome logo, is the same 1024px image,
shown at 64×64 with radius 18 and no extra scaling.

## 21. Active and unsynced workouts are kept on the device as JSON

Partly supersedes 1: Supabase is still the backend and the only store for
synced history, but the active workout and any finished or logged workout
that has not reached the server yet are kept on the device. Starting and
recording a workout needs no network; only uploading does. Recovery after the
app is killed reads the device copy; the server-side recovery query is gone.

They are JSON files under the app support directory, one folder per user
(`workouts/<userId>/`), not a database. A workout is one small document that
is read and written whole, there are only ever a few unsynced ones, and the
finished-workout file has the same shape as the `save_workout` payload, so an
upload sends it as it is. Sorting and filtering stay in Dart over the combined
list of server and local workouts, as before. Files are written to a temporary
file and renamed, so a crash cannot leave half a file. If the app later needs
full history offline, revisit this in favour of a local database.

Unsynced workouts stay on the device after sign-out and sync when the same
user signs in again. Uninstalling the app loses them. Deleting the account
removes them.

## 22. Workouts and logged workouts use client-generated UUIDs

`workouts.id` and `manual_workouts.id` are UUIDs that the app creates when a
workout starts or is logged, and the same ID is used on the device, on the
server and in the app's models. An upload whose response was lost can be
retried safely: `save_workout` and the manual-workout insert skip an ID that
is already saved. A local copy and its server copy are recognised as the same
workout by ID. Exercise and set IDs stay bigint on the server; in a workout
that is only on the device they are counters within that workout.

## 23. Codemagic uses the pinned Flutter version too

Adds to 14. `codemagic.yaml` names the same Flutter version as
`environment.flutter` in `pubspec.yaml`, instead of `stable`. On 2026-11-15
Codemagic picked up Flutter 3.50.0, which deprecates
`package:flutter/material.dart` in favour of `material_ui`; every file that
imports Material then gave an info, and `flutter analyze` failed the
TestFlight build. Bump both places together, after the code is clean on the
new version.

## 24. Exercises come from a per-user library, linked by ID

Adding an exercise means picking one from the user's library
(`exercise_library`) or creating one. `exercises` still holds one row each
time an exercise is performed; its `library_id` says which library exercise
that was, and sets reach the library through their exercise. The name on
`exercises` stays as a record of what it was called and for older builds, but
it is not the link.

A name is unique **within its type**, ignoring case and extra spaces, so
"Rowing" can be both a strength and a cardio exercise. The type of an entry
never changes. (The handoff in `design/handoff-add-exercise-flow/` made names
unique across both types; this replaces that rule.)

The app creates the ID, as for workouts (22), so an exercise can be created
and linked offline. The device keeps a copy of the library as
`library.json` in the user's folder (21), and the app always reads that copy.
If two phones create the same name offline, the server keeps the first ID it
gets, links both phones' exercises to it, and the second phone takes that ID
at its next sync.

"Last time" is not stored on the server. It is worked out from the newest
linked exercise, and the device keeps the result so it shows offline.

Builds from before the library send no `library_id`. Their exercises are
saved without a link, do not count towards "last time" and add nothing to the
library. Entries cannot be renamed, retyped or deleted in the app yet.

## 25. Development uses a separate dev project, chosen in the app

Everything run while building the app, and every new migration, goes to the
dev Supabase project first. A migration reaches live only once it has been
applied and tried on dev.

The app chooses the project at run time rather than at build time: a hidden
menu on the welcome screen (five taps on the logo) switches between Live and
Dev and saves the choice on the device. Live is the default, so a fresh
install, and every user who never finds the menu, uses live. The menu is in
release builds too, so a TestFlight build can be pointed at dev for testing.
It is only reachable while signed out, so a switch never has a session or
workouts loaded.

Both projects' URLs and publishable keys are in the app
(`lib/data/backend.dart`). Publishable keys are meant to ship in apps; row
level security protects the data.

