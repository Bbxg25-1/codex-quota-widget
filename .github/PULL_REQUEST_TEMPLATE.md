## Summary

Describe the user-visible change and its scope.

## Validation

- [ ] Tests: `powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\tests\Run-Tests.ps1` passes.
- [ ] Privacy: preserves official local App Server stdio, no access-token reads/transmission, local-only session fallback, and no startup registration.
- [ ] Localization: English and Simplified Chinese keys and documentation remain complete and aligned.
- [ ] Screenshot: UI changes include before/after screenshots, or this PR explains why no screenshot applies.

## Notes

List risks, release implications, or follow-up work.
