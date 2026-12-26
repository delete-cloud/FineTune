# Maintained releases

The [maintained feed](https://raw.githubusercontent.com/delete-cloud/FineTune/maintained/updates/appcast.xml) is separate from the upstream appcast. Keep the fork’s `main` branch as an unmodified upstream mirror. Only the maintained build uses this channel.

## Publish a personal build

1. Review the tip of `maintained`. Check the app’s bundle ID, Sparkle public key and fork feed URL after any upstream merge. Review the release workflow before granting a tag access to signing.
2. Create a lightweight GitHub tag at that exact commit named `v<major>.<minor>.<patch>-fork.<build>`. For example, `v1.9.0-fork.40` uses marketing version 1.9.0 and CFBundleVersion 40. Increase the build number across all releases, starting above 39. Never move an existing release tag.
3. Watch [Maintained release](https://github.com/delete-cloud/FineTune/actions/workflows/maintained.yml). The first job runs focused tests in a quiet app host and builds the real entry point on Apple silicon. The second job verifies pinned Sparkle tools, signs the ZIP and feed, publishes a GitHub prerelease, checks the public bytes and commits the latest full update to `updates/appcast.xml` on `maintained`. The feed contains only the newest version.
4. Wait for the raw feed to refresh. Use **Settings → Software Updates → Check Now** on the previous version. Confirm installation, relaunch, audio capture permissions, routing and microphone reconnection. Only the feed, not GitHub's prerelease flag, determines what Sparkle offers. Automatic checks are opt-in and installation requires confirmation.

## Trust and recovery

- Keep `SPARKLE_PRIVATE_KEY` scoped to the `sparkle-release` environment with the **tag** rule `v*-fork.*`. Never grant signing to unreviewed workflows or pull requests. Limit repository write access to trusted maintainers. The matching local key is in the login Keychain under `delete-cloud.FineTune.maintained`. Keep a secure offline backup. Losing the key requires trusted manual reinstallation.
- Packages are ad hoc signed and not notarized. A manual download may be blocked by Gatekeeper and an upgrade may require macOS privacy consent again. Keep a known-good local backup.
- If signing or publishing fails, inspect the run before retrying. For a transient failure rerun the failed job on the same tag. Published assets must remain byte-identical. If the source changed, publish a higher numbered tag. Do not reformat signed XML.
