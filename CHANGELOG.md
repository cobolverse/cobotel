# Changelog

All notable changes to this project are documented here. The format is
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and versions follow
[Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Fixed

- Reject malformed Unicode in OTLP acknowledgement messages. Count the complete batch as unconfirmed on an invalid response.
- Preserve explicit OTLP endpoint paths, including dot segments, on transmission.
- Ignore failed clock readings before calculating span durations or retry budgets.

- Keep full validation from recursively invoking evaluations inside the isolated grading checkout.

### Added

- Created from cobolverse/cob_template.
- Added [COBOTEL](specs/implemented/trace-sdk/SPEC.md), Linux bindings, OTLP exporter and [interactive replay](specs/implemented/interactive-pages/SPEC.md).

### Removed

- The template-only LUHNCHK and cardchk interfaces retire at the planned 1.0.0 major boundary with owner approval.
