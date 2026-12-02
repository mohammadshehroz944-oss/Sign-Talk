# Publish the source on GitHub

The prepared `dist/sign-talk-github.zip` contains a clean `sign-talk/` source directory. **Extract it first.** Upload the extracted source files, not the ZIP as the repository's only file. Keep `.github/`, `.gitignore`, and `.gitattributes`, which may be hidden by your file manager.

The prepared APK is 139,758,949 bytes. GitHub blocks regular Git files larger than 100 MiB; distribute this APK through Releases instead. All bundled source/model files are below the regular Git size limit. [GitHub file-size documentation](https://docs.github.com/en/repositories/working-with-files/managing-large-files/about-large-files-on-github).

## Recommended: Git from the extracted folder

Create an empty repository named `sign-talk` in your GitHub account. Then, in the extracted `sign-talk` directory:

```bash
git init -b main
git add .
git status --short
git commit -m "Reconstruct Sign Talk Flutter application with FNN and CNN"
git remote add origin https://github.com/YOUR_USERNAME/sign-talk.git
git push -u origin main
```

Replace `YOUR_USERNAME` with your account name. Use your normal GitHub authentication when prompted. This reconstruction does not include credentials, a remote, or a published repository.

The ignore rules exclude APKs, `dist/`, build outputs, SDK caches, local Android paths, signing keys, and environment files. `.gitattributes` preserves the original FNN/CNN resources byte-for-byte, including original script line endings. Keep `mobile/pubspec.lock` and the Gradle wrapper files in Git.

## Add the APK as a Release asset

After pushing, open the repository's Releases page and create a release such as `v1.0.0-reconstruction`. Attach `sign-talk-arm64-debug.apk` from the local `dist/` directory. The APK SHA-256 is:

```text
40d34a988ed485a18caff97959a618f2c16a5289d50ad85bdbd325749fb0447c
```

Suggested release description:

> Screenshot-based Flutter reconstruction with the recovered FNN, original CNN, real model switching, and gesture-driven SPACE/text construction. Static analysis passed and 27 automated tests passed. FNN conversion parity passed on 1,053 inputs. Physical-device testing is pending. The recovered FNN matched 14/27 reference-image labels; these reference diagnostics are not general accuracy estimates. Debug APK for ARM64 Android 8.0+.

## Recreate the clean bundle

From the project root, run:

```bash
python3 tools/verify_assets.py
python3 tools/prepare_github.py
```

This writes `dist/sign-talk-github.zip`, checks its contents, and records a file manifest. It does not upload anything, initialize your working repository, or change any model.
