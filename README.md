# android_patches — local patches for the chopin MT6893 Project Infinity X 17 tree

## Usage

After every `repo sync`, before `lunch`/`m`:

```bash
~/Chopin/patches/apply-patches.sh   # or ANDROID_BUILD_TOP=<tree> ...
```

Idempotent — already-applied patches are skipped; a patch that no longer
applies stops the script so you can rebase it (a loud failure, by design).

## Contents

| Project | Patch | Why |
|---|---|---|
| `system/core` | rate-limit RefBase explicit-destruction backtrace | MediaTek `libgpu_aux` trips `RefBase`'s per-object CallStack capture on every `eglDestroyImageKHR`, pegging the GPU thread → media-playback stutter. See PORT-LOG 2026-07-23. |
| `system/core` | 0002 fastbootd: Always return false for GetDeviceLockStatus() | Keep `fastbootd` unlocked when `kaeru` `bldr_spoof` reports `ro.boot.verifiedbootstate=green`. |
| `system/fs/fs_mgr` | 0001 libfs_avb: Allow LKs patched with kaeru to boot on AOSP | Accept `verifiedbootstate=green` in `IsDeviceUnlocked()` so `first_stage_init` boots custom partitions under `kaeru` lock spoofing. |
| `frameworks/av` | Revert "codec2: Extend the queue empty work hack to MTK decoders too" | MTK decoder behavior (was the sole delta of the retired `frameworks/av` fork). Re-evaluate whether upstream still needs it. |
| `frameworks/native` | 0001 libui: Skip SMPTE 2094-50 reads the mapper does not list | the lyriq (Android 15) mapper answers UNSUPPORTED and logs `Failed to get metadata. Mapper error: 7` for every composed buffer layer; ask `listSupportedMetadataTypes` once instead. |
| `frameworks/av` | 0006 libcameraservice: Report client and operating mode to the MediaTek ATMs HAL | Stock chopin cameraserver (libcameraimpl) set APP_NAME / OPER_MODE on `vendor.mediatek.hardware.camera.atms@1.0::IATMs/default`; MTK HAL paths branch on them. No-op unless `ro.camera.atms_factor.enabled=true` (set by mt6893-common). |

| `frameworks/av` | 0003 fractional I-frame intervals, 0004 Xiaomi custom stream sizes unrounded, 0005 time-lapse timestamps | camera/media fixes for chopin. |
| `frameworks/base` | 0001 CameraServiceProxy CAMERA_STREAMING_MID, 0002 GameManagerService FIXED_PERFORMANCE, 0003 AdbRootService skip adbroot_service lookup on user builds | power hints (0001 gated by `ro.camera.notify_power_hint`) and silencing `adbroot_service` lookup on `-user` builds. |
| `device/lineage/sepolicy` | 0001 sepolicy: Guard adbroot policy behind non-user builds | Move `adbroot` types, rules, and context entries into `common/adbroot` and include only when `TARGET_BUILD_VARIANT != user` so `-user` builds do not compile `u:r:adbroot:s0` into `system_ext_sepolicy.cil` / `precompiled_sepolicy`. |
| `frameworks/base` | Infinity-X general: SystemUI colored icons setting, date format once per layout, shade header insets | SystemUI shade/status bar per-frame work and layout fixes. |
| `packages/apps/Dialer` | Infinity-X general: InCallUI skips CE preferences before first unlock | incoming call before first unlock no longer crashes Dialer. |
| `packages/apps/Launcher3` | Infinity-X general: Clear all without snapshot, seek bar Launcher namespace, navbar burn-in interval >= 15 s | recents and launcher settings fixes. |
| `packages/modules/Bluetooth`, `packages/services/Telecomm` | Infinity-X general: keep connectAudio behind a pending disconnect, keep SCO on same BT route | call audio over Bluetooth headsets. |

| `kernel-6.12` (GKI kernel tree, `ANDROID_BUILD_TOP=~/kernel-6.12`) | 0001 mm: refactor mm_access() to not return NULL (linux-6.12.y 41fb1f3c8a71) | android16-6.12-lts 6.12.97 carries 4bfe8c481846 (CVE-2026-64371), which makes proc_map_files_readdir/lookup trust mm_access() to never return NULL; without this prerequisite, reading /proc/<pid>/map_files of a kthread or exiting task oopses. Drop once the lts branch reaches 6.12.99. |

Dropped for Infinity: Settings maintainer cert (Infinity reads `ro.infinity.maintainer`
from `INFINITY_MAINTAINER`) and recovery unsigned install (Infinity already skips
package verification).

## Adding a patch

```bash
cd <project> && git format-patch -1 -o <tree>/patches/<project>/
```
Commit it here, push, done — a fresh `repo sync` + `apply-patches.sh` reproduces it.

## One-time: retiring the frameworks/av fork

The old fork is replaced by the `frameworks/av` patch above. To switch the live
tree over to upstream + patch:

```bash
# from tree root, with the frameworks/av override already removed from mt6893.xml
rm -rf frameworks/av .repo/projects/frameworks/av.git .repo/project-objects/android_frameworks_av.git
repo sync -c --force-sync frameworks/av      # re-clones pristine LineageOS
./patches/apply-patches.sh                   # re-applies the revert on a topic branch
```
