# Privacy and data boundaries

Applies to the default build of the current public source. Modified distributions must be reviewed again.

## Local data

Budget cycles, transaction records, wish plans, and owned-item records use a local SwiftData database with CloudKit set to `none`; thumbnails are stored in the local app container. When the widget has shared access, it uses a shared container/Keychain; otherwise it falls back to its own local directory.

The app does not require an account and has no server-side ledger, third-party advertising, or analytics SDK. System backups, device migration, and system network behavior are managed by iOS, so this cannot be treated as a promise that data never leaves the device.

Photo covers are saved locally after the user selects them; default semantic covers are drawn by code. Privacy hiding is a UI-layer protection, not database encryption, and does not replace device lock or backup protection. Reset deletes the data managed by the app; export or back up anything you need first.

## AI covers: an optional exception

The public build does not include `LocalAIConfig.plist` or external-provider keys. Without a preset, the AI switch is off by default. Users can choose to try Apple ImagePlayground in Settings; it may fail when device, region, or system conditions are not met, and it is not guaranteed to be available on every device or to work entirely offline.

The code retains support for external image-generation providers. A custom build with valid external-provider configuration will:

1. place the item or wish name in the cover prompt;
2. send a request to the configured provider, potentially trying multiple providers in sequence;
3. parse image data from the response or download an image URL supplied in the response;
4. compress the generated image and save it as a local cover; if the external provider fails, it may try the Apple path.

The cover request does not need the entire ledger, but a name can still contain personal information. Do not trigger generation with sensitive names; external services may log prompts or request metadata, or incur charges, and their own policies apply. Once enabled, items without covers may have covers generated automatically when displayed in the wishlist or owned-items views, not only when they are created.

Do not put real API keys in public source code, examples, logs, or apps you distribute. Git ignore rules do not guarantee a file is excluded from a bundle; both project resource exclusions and bundle checks are required.

## Tests and issue reports

UI tests reset the YOYU data in the selected simulator, turn off AI, and create synthetic records. Screenshot attachments and logs are for local verification only; before attaching them to a public issue or pull request, check names, balances, item names, notifications, and device information.

The demo GIF and documentation screenshots use synthetic data only and contain no real user ledger. See the [security policy](../SECURITY.md) for additional rules.

[Back to the project README](../README.en.md) · [Frequently asked questions](faq.en.md) · [Security policy](../SECURITY.md)
