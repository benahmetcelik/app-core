# app-core

WebKedi shared Flutter package for utility apps (counterpart of game-core).
Boot (`AppCore.boot`), AdMob (non-personalized, child-directed flags, UMP, NaturalBreak caps in `AdPolicy`),
`in_app_purchase` with remove_ads + implied entitlements, remote-config defaults, en+tr localization,
cross-promo feed (`recommended-games/games.json`, parental gate, never rewards), settings + privacy screens.

Use: `app_core: {git: {url: https://github.com/benahmetcelik/app-core.git}}` (or `path:` locally). Test: `flutter test`.
