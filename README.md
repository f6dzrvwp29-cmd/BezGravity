# BezGravity

**Developer: @gotovoid**

An independent iOS-focused derivative of [Multigravity](https://github.com/GHSaiMo/antigravity-mobile), based on upstream commit `95d254c6f145a28eb8687e8f66deb05c0cd2b4d5`. Upstream authors and [MIT license](LICENSE) are retained. The original documentation is in [UPSTREAM-README.md](UPSTREAM-README.md).

- Material 3 Expressive-inspired app icon (multicolor, dark and tinted), rounded cards, accent-aware compose and pairing controls, independent accent palettes.
- Direct provider text requests: OpenAI, Claude and authorized OpenAI-compatible HTTPS endpoints; API keys are entered privately on-device, never committed. Native Codex sessions are a planned separate integration.
- Gateway connection diagnostics without changing trust or authorization checks.
- **Modern native:** current build baseline iOS 17; target iOS 15+ pending actual compatibility work and device testing.
- **Legacy preview:** independent iOS 13/14 project that uses the authenticated gateway web interface, with M3 native launch and connection UI; full native parity not yet implemented.

See [iOS compatibility details](docs/ios-compatibility.md).

## Builds

- **Build iOS artifact:** hosted Xcode 27.3, unsigned IPA.
- **BezGravity Legacy:** hosted compiler smoke check, and a manual actual legacy archive on a trusted Xcode 15.4 self-hosted Mac.

Unsigned artifacts need appropriate signing and device testing before installation.
