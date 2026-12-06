## 0.0.1

## 0.1.5
- Settings: section headers (General / app rows / Purchases / About) via exported `SettingsHeader`, one icon family (Material rounded).
- Privacy text is generic (no app-specific words); apps may override `core.privacy_body`.

## 0.1.4
- Settings: the Remove ads row shows no trailing text until the store price is loaded (no "…" placeholder).

## 0.1.3
- IapService.priceOf(id) (store price string), onConsumablePurchased callback; settings "Remove ads" shows the price ("…" until loaded).

* TODO: Describe initial release.

## 0.1.1
- `AppCore.assemble(config, storage)`: synchronous, network-free construction (used by `boot`, and by app widget tests).

## 0.1.2
- `CoreBanner`: adaptive non-personalized banner widget (hidden when ads removed).
