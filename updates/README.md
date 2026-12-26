# Maintained releases

The [maintained feed](https://raw.githubusercontent.com/delete-cloud/FineTune/maintained/updates/appcast.xml) is separate from the upstream appcast. Keep the fork’s `main` branch as an unmodified upstream mirror. Only the maintained build uses this channel.

## Publish a personal build

1. Review the tip of `maintained` and its publishing workflow. Start a **Grok Build macOS Cloud Computer** at that exact commit. Check `uname -sm` (Darwin arm64), `xcodebuild -version` and the commit SHA. Use the next unused build number above both 39 and the published feed. Build 40 was never released.
2. Run the following on the cloud machine. The script runs selected tests with a quiet host, then builds the real app with ad hoc signing. Return the original ZIP as a Grok Build artifact along with the test result, commit and SHA-256. Never send the Sparkle secret to the build machine.

   ```bash
   export RUNNER_TEMP=$(mktemp -d)
   bash scripts/build-maintained.sh 1.9.0 41 &&
     shasum -a 256 "$RUNNER_TEMP/finetune/artifact/FineTune-41.zip"
   ```

3. On a trusted Mac, review the results and download the ZIP. Replace the version, build, commit and digest in this example. The helper verifies the code signature, checksum and source, stages a GitHub prerelease draft, registers a new tag, then dispatches the signing workflow. It allows only publishing scripts and these instructions to have changed since compilation.

   ```bash
   bash scripts/stage-maintained.sh v1.9.0-fork.41 "$SOURCE_SHA" ~/Downloads/FineTune-41.zip "$SHA256"
   ```

4. Watch [Maintained release](https://github.com/delete-cloud/FineTune/actions/workflows/maintained.yml). GitHub checks the draft, digest, version, arm64 executable header and update policy without building or launching the app. The Ubuntu runner uses Python cryptography with the 32-byte Sparkle Ed25519 seed to sign the ZIP and feed, verifies both against the embedded public key, publishes the prerelease, checks the public bytes and updates `updates/appcast.xml` on `maintained`. The feed contains only the latest full update.
5. Wait for the raw feed to refresh. Use **Settings → Software Updates → Check Now** on the previous version. Confirm installation, relaunch, audio capture permissions, routing and microphone reconnection. Sparkle offers versions listed in the feed even when GitHub marks them as prereleases. Scheduled checks are opt-in and installation requires confirmation.

## Trust and recovery

- Keep `SPARKLE_PRIVATE_KEY` scoped to the `sparkle-release` environment with the **tag** rule `v*-fork.*`. Never grant signing to unreviewed workflows or pull requests. Limit repository write access to trusted maintainers. The matching local key is in the login Keychain under `delete-cloud.FineTune.maintained`. Keep a secure offline backup. Losing the key requires trusted manual reinstallation.
- Packages are ad hoc signed and not notarized. A manual download may be blocked by Gatekeeper and an upgrade may require macOS privacy consent again. Keep a known-good local backup.
- If signing or publishing fails, inspect the run before retrying. For a transient failure rerun the failed job on the same tag. If dispatch failed after tag creation, use `gh workflow run maintained.yml --ref "$TAG" -f sha256="$SHA256" -R delete-cloud/FineTune`. If only the publishing code needs repair, a new tag with a `-sign.N` suffix on the reviewed tip can dispatch the same draft with the same digest. Never move a tag. Published assets must remain byte-identical. If the source changed, publish a higher numbered tag. Do not reformat signed XML.
