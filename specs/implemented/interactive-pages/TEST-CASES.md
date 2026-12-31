# Acceptance for The Telemetry Machine

See IMPLEMENTATION.md for automated coverage, browser emulation and outstanding manual checks.

| ID | Action | Expected |
|---|---|---|
| TC-PAGE-001 | Two children, last child error | Three distinct span IDs share one trace ID. Both parent IDs point to the root. Status 2 occurs on the final child alone. |
| TC-PAGE-002 | Step through END and FLUSH | Queue depths after the three completions are 1, 2, 3, then 0. Download bytes equal the native export. |
| TC-PAGE-003 | 100 jobs each at 0%, 37% and 100% | Exactly 0, 37 and 100 sampled roots. No child changes its decision. |
| TC-PAGE-004 | Download each program and reproduce its configuration | GnuCOBOL 3.2 builds without warnings. Normalized spans agree after replacing only generated IDs and times. |
| TC-PAGE-005 | Load at 1440×900 and 390×844 under the project prefix | All assets load locally, no unexpected network requests, no page overflow. Installation, docs and example links work. |
| TC-PAGE-006 | Keyboard-only navigation, touch, 200% zoom and screen reader | Visible focus, descriptive names, no traps, every scene selection has an equivalent list action and announced status. |
| TC-PAGE-007 | Set reduced motion before load and while playing | No automatic movement or easing, Step and Reset remain functional. |
| TC-PAGE-008 | Disable WebGL then lose context mid-selection | Same selection and data visible in fallback. No crash or duplicate event on restoration. |
| TC-PAGE-009 | Corrupt a fixture, digest, path or schema and retry | No stale scene or script execution. Specific diagnostic. Valid reload recovers. |
| TC-PAGE-010 | Compare fixed camera and clock snapshots against reviewed reference | Selected IDs agree with CPU picking. Projected centers within 1 CSS pixel. Compare stable interior swatches to reference within 4/255 per RGB channel. Record renderer and viewport. |
| TC-PAGE-011 | Inspect clean release artifact and provenance | Revision and hashes match producers. No private data, credentials or unlisted files. Re-run documented commands. |

## Properties

Compare COBOL state transitions across GnuCOBOL and cobgl for at least 5,000 deterministic legal input sequences. Require identical IDs, counts and decisions. Reset restores the initial state. Rendering additional frames without simulation steps never changes measured data. Run real browser checks on desktop and mobile viewport sizes and disclose emulation separately from hardware testing.
