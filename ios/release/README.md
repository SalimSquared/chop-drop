# Chop Drop one-build TestFlight preparation

Prepared for the user's approved TestFlight delivery. This does not publish an App Store version or merge the draft PR.

- Game source is pinned to the approved, simulator-tested commit `6427f60a1e122805aa895f272d30258704d6cd17`.
- All 282 shipping payloads must match the approved pack manifest before device signing. The capture fixture is excluded.
- The existing manual workflow is used from `ios-production-settings`; no push, PR or schedule trigger exists. The hosted Intel macOS job has a 20-minute cap. Check the live included allowance and $0 stop-spending setting before dispatch.
- The user must first save the existing Developer-role Apple key directly into GitHub's encrypted `ASC_UPLOAD_PRIVATE_KEY` secret through the secure browser handoff. No private-key download, inspection or transmission is performed by the assistant.
- One approved distribution key is generated on that ephemeral macOS job. Only its public CSR is an artifact. The public certificate and App Store profile are returned at `ios/signing-callback/<run_id>/AppleDistribution.cer` and `ChopDrop.mobileprovision` on the same private feature branch.
- The job verifies certificate/public-key equivalence and exact team, bundle, profile certificate and non-debug App Store profile. Existing certificates are not revoked.
- The private signing key, temporary PKCS#12, keychain, API upload-key file and raw authentication-tool output stay in the runner's private temporary directory. They are deleted at job end. Future builds cannot reuse this private distribution key.
- Apple's `altool` validates and uploads the signed IPA. Only bounded public status receipts, build logs without credentials and the signed IPA become artifacts. An accepted upload is not a claim that processing or TestFlight availability has completed.

Local shell/Python/workflow syntax and source-pin gates are checked. macOS device build, signing, Apple validation/upload and TestFlight processing have not run yet. No new UI rendering is required because the game commit is unchanged.

Official route references: [Godot iOS export](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html), [Apple App Store provisioning](https://developer.apple.com/help/account/provisioning-profiles/create-an-app-store-provisioning-profile/), [Apple build uploads](https://developer.apple.com/help/app-store-connect/manage-builds/upload-builds/).
