---
id: interactive-pages
title: The Telemetry Machine
status: implemented
owner: "@iladin"
approved_by: "@iladin"
interfaces: [pages]
---

# The Telemetry Machine

## Purpose

A green phosphor console, cream tape cabinets and amber queue lamps show how a nested job produces a trace. The reader should be able to explain which ID is inherited and which changes.

## Behaviour

1. Select zero, one or two sequential children and set an error on the final child, or on the root if there are none. Start job locks the scenario. Step through INIT, START root, each child's START and END, END root, FLUSH and STOP. A card enters on START. END fills a queue lamp. FLUSH moves packets to the outlet in completion order. Selecting a packet shows its span and parent, active traceparent at START, exact times and status. Reset unlocks the controls.
2. Set a simulated sampling threshold from 0 to 100 percent in whole steps. For a repeating sequence of 100 jobs, sample job index i starting at zero when (37 × i + 11) modulo 100 is below threshold. Children inherit the choice. Show the decision and index. Mark this as a teaching model. The real SDK examples use parentbased_always_on or parentbased_always_off. Unsampled jobs show context but no packets or invented JSON.
3. Show the actual exported OTLP JSON for the selected sampled fixture after FLUSH, with a byte-identical download. Offer the matching fixed-format COBOL example, compile/link command, OTELREC contract and environment settings. No live traffic leaves the browser.

Support Pause, Step and Reset without requiring a pointing device. Start paused on reduced-motion preference, disable drift, camera easing, pulses and continuous playback there, and update each step instantly. Keep the same data and controls on loss of WebGL 2. Missing or invalid fixture data clears the scene and offers a specific error, Retry and the documentation. Keep all fixture text inert.

## Public site contract

Serve relative static assets under `/cobotel/`. Provide linkable #demo, #install, #api, #architecture, #examples and #benchmarks sections. Include actual tested commands from the matching release, documented limits, a reproducible example, the repository and sibling project links. For every measured result show environment, revision, workload and method. Otherwise state that no result exists. Show synthetic data provenance adjacent to the demo.

## Compatibility and scope

This adds an experimental static interface after trace-sdk. No stable product API changes. No live backend, credentials, production telemetry, user uploads, third-party analytics or external runtime dependencies.
