# Releasing BIM KML & Tracker Generator

## 1. Bump the version

`app/build.gradle` → `defaultConfig`:

    versionCode 2        # must strictly increase for upgrades
    versionName "1.3.0"  # must match the tag

## 2. Commit and tag

    git checkout main
    git pull
    git commit -am "..."
    git tag -a v1.3.0 -m "v1.3.0"
    git push origin main
    git push origin v1.3.0

Pushing the `v*` tag triggers `.github/workflows/build-apk.yml`, which builds the APK and publishes a
GitHub Release named after the tag.

## 3. Signing — current limitation, and how to fix it

The workflow runs `gradle assembleDebug`, so every published APK is signed with the **GitHub runner's
ephemeral debug keystore**. That keystore is regenerated on each run, which means:

- Two releases are signed with **different keys**, so Android refuses to install a new release over an
  existing install: `INSTALL_FAILED_UPDATE_INCOMPATIBLE`.
- Workaround for users today: uninstall the old app first, then install the new APK. The app keeps no
  meaningful local state — it only writes exported files to `Downloads`.

### Moving to a stable release key

1. Create a keystore once and keep it out of the repository:

       keytool -genkeypair -v -keystore release.keystore -alias kmlgenerator \
               -keyalg RSA -keysize 2048 -validity 10000

2. Add it to the repository as encrypted secrets (**Settings → Secrets and variables → Actions**):

   | Secret | Value |
   | --- | --- |
   | `ANDROID_KEYSTORE_BASE64` | `base64 -w 0 release.keystore` |
   | `ANDROID_KEYSTORE_PASSWORD` | keystore password |
   | `ANDROID_KEY_ALIAS` | key alias |
   | `ANDROID_KEY_PASSWORD` | key password |

3. Add a `signingConfigs.release` block to `app/build.gradle` that reads those values from the
   environment, and switch the workflow step to `gradle assembleRelease`, decoding the keystore into
   a temp file before the build.

Keep `assembleDebug` until the secrets exist, otherwise the release job fails.

## 4. Verify the release

- The **Actions** tab: confirm the "Build & Release Android APK" run succeeded.
- Download `BIM-KML-Generator.apk` from the release page and install it on a device.
- Smoke test: load sample data, then a real .csv and .xlsx; check lat/lon auto-detection; add a
  filter; export a .kml and a tracker .xlsx; confirm both files land in `Downloads` and open cleanly.
