# FineTune maintained builds

`maintained` reads [this signed feed](https://raw.githubusercontent.com/delete-cloud/FineTune/maintained/updates/appcast.xml). The repository root appcast belongs to upstream. Keep `main` as the unmodified upstream mirror. The upstream tag workflow is disabled on the maintained branch of this fork.

Automatic checks are opt-in and installation needs confirmation. An empty feed is valid. A new commit alone never triggers a binary update.

## Preparing a release on the signing Mac

1. Build the reviewed maintained commit with a strictly increasing integer `CFBundleVersion` (the initial local installation uses 39). Keep the bundle ID `com.finetuneapp.FineTune`, the fork feed URL and its public key. Run the policy and audio regression tests. For distribution, use Developer ID signing, notarization and stapling. Check the finished app's signature. The Sparkle signature authenticates the update separately from macOS code signing.
2. Use the Sparkle tools matching the pinned dependency. Keep the private key in the login Keychain under account `delete-cloud.FineTune.maintained`. Compare the public key printed by `generate_keys --account delete-cloud.FineTune.maintained -p` with the installed app's `SUPublicEDKey`. Keep a secure offline key backup. Losing the key requires a trusted manual reinstall.
3. Prepare a versioned application ZIP in a clean staging directory. Set `TOOLS` to Sparkle's bin directory, `TAG` to the intended fork release tag, and `STAGE` to that directory. Run from the repository root.

```sh
set -eu
account=delete-cloud.FineTune.maintained
cp updates/appcast.xml "$STAGE/appcast.xml"
"$TOOLS/generate_appcast" --account "$account" --maximum-deltas 0 \
  --download-url-prefix "https://github.com/delete-cloud/FineTune/releases/download/$TAG/" \
  "$STAGE"
"$TOOLS/sign_update" --account "$account" --verify "$STAGE/appcast.xml"
```

4. Check the new item's version, enclosure URL, signature, bundle identifier and archive length. Publish the exact signed ZIP to the fork release first. Verify the downloaded bytes and signature before replacing `updates/appcast.xml` on `maintained` with the verified file. Do not reformat signed XML. After publication, verify the raw feed and test a real upgrade from the previous build, including audio permissions and input reconnection.
