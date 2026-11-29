# dokany-fuse

Patched build of Dokany's FUSE library (upstream `v2.3.1.1000`) as `dokanfuse2-patched.dll`. **Read `README.md`
first**: build, output layout, "Working on a patch", license.

## Rules

- Work step by step; implement only what was asked.
- The user does all commits, pushes, tags and release uploads.
- Public repository: English, and no personal or private project details in files.
- Keep only what is needed to patch and build. `cloned/`, `build/` and `out/` are generated.
- **Never commit inside `cloned/`** (`build.ps1` requires `HEAD` to be the upstream commit). Applied patches are
  staged there, so `git -C cloned diff` shows only new work.
- `build.ps1` never deletes `cloned/`. Before removing it, check that nothing is unexported (no unstaged or untracked
  files). After a change, rebuild from a fresh clone.
- Mark changed upstream code with a `dokany-fuse, <date>:` comment. List each patch in `README.md`.
- LGPL: changes stay published, the library stays a DLL.
- `build.ps1` and other PowerShell scripts: ASCII only (Windows PowerShell 5.1).

## Problems and patches

All in `cloned/dokan_fuse/src/fusemain.cpp`. Both data-loss bugs were reproduced with the unchanged library. The same
code was on upstream `master` (unreleased 3.0.0) on 2026-11-29. Not reported upstream as of that date.

1. `move_file` with "replace" called `unlink` on the target before `rename`, so a failed `rename` lost the target.
   `0001-rename-replace-without-unlink`: only `rename`, which must replace the target. A `getattr` error on the target
   other than `-ENOENT` is returned; replacing a directory is still refused.
2. Case-only rename: `getattr` of the new name found the source itself. With "replace" the file was **deleted**;
   without, the rename failed with "already exists".
   `0002-rename-case-only`: names equal by `CompareStringOrdinal` (ignoring case) skip the target checks.
   Limitation: assumes a case-insensitive file system; otherwise a different file "A" can be replaced by "a" even
   without "replace".
3. `create_file`: `FILE_OVERWRITE` on an existing file called `unlink`, then `do_create_file`, which rejects that
   disposition: the file was **deleted**. Only native `NtCreateFile` hits this. Win32 `TRUNCATE_EXISTING` doesn't
   (Windows sends `FILE_OPEN`, then sets the size to 0).
   `0003-file-overwrite-truncates`: `truncate`, then open, as for `FILE_OVERWRITE_IF`, but returning plain success
   (`dokan/create.c` accepts only that and reports `FILE_OVERWRITTEN`). `sys/create.c` checks sharing access before
   user space gets the open.

## Testing

A successful build doesn't test the fixes. That needs a mounted drive: a writable FUSE program linked with this
library, on **disposable files only**, with the installed Dokany 2.3.1. **Ask the user before every mount.** Compare
with the same calls on NTFS:

| Call | Expected |
|---|---|
| `NtCreateFile`, `FILE_OVERWRITE`, existing file | success, size 0 |
| the same on a read-only file / with a sharing conflict | `0xC0000022` / `0xC0000043`, contents kept |
| `CreateFileW`, `TRUNCATE_EXISTING` | success, size 0 |
| `MoveFileExW`, replace another file | success |
| `MoveFileExW`, replace a read-only file | error 5, both files kept |
| case-only rename: with and without replace, non-ASCII letter, folder | success, new case, contents kept |

Patches 0001-0003 matched all of these on 2026-11-29; basic file operations (create, write, append, copy, move,
rename, delete) also passed. Not tested: Explorer and editors.

## Releases (not started)

- GitHub Releases, no binaries in Git. Tag like `v2.3.1.1000-patch1`.
- Two archives: binaries (with licenses), and source (exact patched upstream source, patches, build files, licenses).
  GitHub's automatic source archive lacks the upstream source.
- To write: `build.ps1 -Package` (from a fresh clone into `dist/`, refusing `-NoPatches`).
- Release only after the mount tests pass for the patches included.
