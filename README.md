# dokany-fuse

An **unofficial** build of the FUSE library of [Dokany](https://github.com/dokan-dev/dokany) with patches.
It is not made or supported by the Dokany project.

- Upstream version: `v2.3.1.1000` (commit `f1d5de68ff459af94e309cfdd171e4b8ca2af4dd`)
- Output: `dokanfuse2-patched.dll` (64-bit), its import library and the FUSE headers

## Changes to Dokany

All changes are in `dokan_fuse/src/fusemain.cpp`. The patched places have a comment starting with
`dokany-fuse`. The patches apply in this order.

| Patch (2026-11-29) | Problem in Dokany 2.3.1 | With the patch |
|---|---|---|
| `0001-rename-replace-without-unlink` | A rename that replaces a file calls `unlink` on the target and then `rename`. If `rename` fails, the target is already gone. | Only `rename` is called, and it must replace the target, as FUSE requires. If `getattr` on the target fails with an error other than "not found", that error is returned. |
| `0002-rename-case-only` | Renaming only the case ("a" to "A") fails with "already exists". With "replace existing" it **deletes the file**. | Names that differ only in case are renamed with `rename`, for files and folders. |
| `0003-file-overwrite-truncates` | A native open with `FILE_OVERWRITE` (`NtCreateFile`) of an existing file **deletes it** and fails with "not found". Win32 `TRUNCATE_EXISTING` was not affected. | The file is truncated and opened. |

**Limitation of `0002`:** it assumes a case-insensitive file system. If your file system is case-sensitive
and has both "a" and "A", renaming "a" to "A" calls `rename` even without "replace existing".

## Requirements

To build:

- Windows, Visual Studio 2022 with the C++ tools and a Windows SDK
- CMake (the one included in Visual Studio is found automatically) and Git
- network access for the first build, to clone the upstream source

The Dokany SDK is not needed to build.

To run a program that uses this library: **Dokany 2.3.1 must be installed** (its driver and `dokan2.dll`).
This repository replaces only the FUSE library. Do not put a copy of `dokan2.dll` next to your program.

## Build

```powershell
.\build.ps1
```

If PowerShell does not allow scripts:
`powershell -ExecutionPolicy Bypass -File build.ps1`.

The script clones the upstream source into `cloned/`, applies `patches/*.patch` in name order, builds the
Release configuration and writes the result to `out/`:

```
out/
  bin/              dokanfuse2-patched.dll and .pdb
  lib/              dokanfuse2-patched.lib
  include/fuse.h    includes fuse/fuse.h
  include/fuse/     FUSE headers
  licenses/
  build-info.txt    upstream commit and the applied patches
```

`.\build.ps1 -NoPatches` builds the unchanged upstream source, for comparison.

The script never resets or deletes `cloned/`. If the patches or the requested mode changed since `cloned/`
was prepared, it stops: save any work from `cloned/`, remove the folder and run the script again.

## Using the library

Add `out/include` to the include path, link `out/lib/dokanfuse2-patched.lib` and put
`out/bin/dokanfuse2-patched.dll` next to your program.

## Working on a patch

1. Run `.\build.ps1`. It leaves the existing patches staged in `cloned/`. **Don't commit in `cloned/`**: the
   script requires `HEAD` to be the upstream commit.
2. Edit files in `cloned/`. For a new file also run `git -C cloned add --intent-to-add <file>`.
3. Run `.\build.ps1` to build with your edits (it warns that they are not in `patches/`).
4. Export only the new change (what is not staged) to `patches/`:
   `git -C cloned diff --output=../patches/0004-name.patch`
   Before starting another patch, stage this one: `git -C cloned add -u`.
5. Remove `cloned/` and run `.\build.ps1` again, to check that the patches apply to a fresh clone.

Mark what you changed in the patched file (a comment starting with `dokany-fuse`, the date and a short
description).

## License

The library comes from Dokany and, in parts, from [libfuse](https://github.com/libfuse/libfuse), and is
covered by the GNU Lesser General Public License; see the notices in the upstream files. The patches in this
repository are under the same license as the files they change. The build files of this repository are under
the GNU LGPL version 3 or later.

License texts: [COPYING.LESSER](COPYING.LESSER) (LGPL v3) and [COPYING](COPYING) (GPL v3, which the LGPL
refers to).
