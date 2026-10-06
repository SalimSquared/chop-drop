# Chop Drop

Private current-game recovery and cloud iOS preparation.

The source and exact release resources are preserved in `Chop-Drop-Current-Source-Recovery-20261006.zip`. It contains reconstructed editable GDScript, exact imported art/audio/fonts/scenes/data, provenance, licences and integrity proofs. Original comments, formatting and image-authoring masters are unavailable. All 32 scripts recompile byte-for-byte identically with official Godot 4.7.2; the complete runtime pack preserves all 278 release resource payloads.

CI extracts this pinned archive and verifies every integrity entry before recompiling all 32 scripts. The manual simulator workflow uses one standard hosted macOS runner with a 20-minute timeout and read-only repository access. No Apple account, signing certificate, private key or API credential is used. The account's included allowance and existing $0 stop-usage budget were verified before dispatch.

The first release stays ad-free, with no IAP or account requirement. This repository does not publish to TestFlight or the App Store. Simulator rendering, device gameplay, iOS phone-shake/haptics and distribution signing remain validation steps.

Source archive SHA256: `b2c6001ed7a1d486778501bcc3b20711b0322c76e1abfc666680ea945a1965b6`

Complete pack SHA256: `8c04ffab73f561bf7412f0d75e98f964b422f843082a48764c7f7724eab92918`

See `ci/BUILD_PLAN.txt` and the archive's README and proof files for details.

The first cloud iOS simulator run succeeded. The `ios/` overlay is a separately modified fork with built-in motion/haptic adapters and targeted UI polish. Its manual visual-review workflow captures Settings, help, collection ends, loss, and simulated interruption/resume. See `ios/README.md` for proof boundaries and capture exclusions.
