# BezGravity compatibility (work in progress)

Developer: @gotovoid. Based on Multigravity, MIT.

| Edition | Intended range | Current state |
|---|---|---|
| Modern native | iOS 15 through latest | Upstream native project still targets iOS 17; port and device tests are pending. |
| Legacy preview | iOS 13–14 | Independent Xcode 15-compatible SwiftUI/UIKit target; opens the gateway's authenticated web interface. Full native feature parity and old-device testing are pending. |

The full modern app uses 47 Observation-macro files, 62 NavigationStack files and newer ActivityKit/SwiftUI APIs. Lowering its target alone is not a compatibility implementation. Xcode 27 supports deployment to iOS 15, with newer runtime support, so iOS 15/16 devices must be tested separately. The public upstream `feat/ios16-compat` branch is a reference, but lags current source significantly; port changes selectively.

The legacy companion has an explicit source-group Xcode project, instead of Xcode 16 synchronized buildable folders. Xcode 15.4 is required for the true iOS 13/14 archive. A hosted smoke job builds it with target 15 solely to catch compilation errors; the actual legacy build is a manual job on a trusted self-hosted Mac with Xcode 15.4. No job should claim iOS 13/14 compatibility from that smoke build. Real iOS 13/14 devices and a correctly signed build are needed.

## Providers
Direct provider text requests use official OpenAI Responses, Claude Messages and a user-authorized OpenAI-compatible HTTPS endpoint. Credentials stay in the device Keychain and are scoped by provider and endpoint. Provider errors are not bypassed. Native Codex session support requires the authorized Codex app server; direct text models are not a Codex session manager.

## Connection security
The gateway check makes only a manual, credential-free request to the entered gateway. It does not bypass authentication, TLS trust, provider access restrictions, or KYC. Remote gateway addresses require normal HTTPS in the legacy preview.
