## Summary
<!-- Describe what this PR changes and why. -->

## Type of Change
- [ ] Bug fix
- [ ] New feature / helper script
- [ ] Device profile support (`ramips/mt76x8`)
- [ ] Documentation / CI improvement

## Verification Checklist
- [ ] All modified shell scripts pass POSIX syntax validation (`sh -n`) without bashisms (BusyBox `ash` compatible).
- [ ] Any PowerShell script changes pass `[System.Management.Automation.Language.Parser]::ParseFile`.
- [ ] Binary & flash budgets respected:
  - `mikrowrt-daemon` remains zero-dependency Rust `std` and `<= 700 KB`.
  - Total firmware images stay well under `14,976 KB` (4C) and `15,104 KB` (3C) with no persistent RAM bloat on 64 MB RAM.
- [ ] All native binaries (`mikrowrt-daemon`, `clawdget`, or any new binary) verified as `ELF 32-bit LSB, MIPS32r2, Soft float, statically linked` via `file` & `readelf -A`.
- [ ] Documentation updated (`README.md`, `README.id.md`, and/or `CHANGELOG.md` as needed).
