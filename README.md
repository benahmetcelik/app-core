# app-core

WebKedi shared Flutter package for utility apps (counterpart of game-core).
Boot (`AppCore.boot`), AdMob (non-personalized, child-directed flags, UMP, NaturalBreak caps in `AdPolicy`),
`in_app_purchase` with remove_ads + implied entitlements, remote-config defaults, en+tr localization,
cross-promo feed (`recommended-games/games.json`, parental gate, never rewards), settings + privacy screens.

Use: `app_core: {git: {url: https://github.com/benahmetcelik/app-core.git}}` (or `path:` locally). Test: `flutter test`.

## Android release builds (required in every app)

R8 strips Room's generated `WorkDatabase_Impl` (WorkManager comes in with google_mobile_ads) and the release
build then crashes at launch, while debug builds and widget tests pass. Copy `templates/android/proguard-rules.pro`
to `android/app/` and add to the release build type in `android/app/build.gradle.kts`:

    proguardFiles(getDefaultProguardFile("proguard-android-optimize.txt"), "proguard-rules.pro")

Always launch the signed release APK on a pool emulator (`game-core/tools/emu.sh acquire`) before handing over.
