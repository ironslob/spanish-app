# ADR 0012: Simulator pinned to iOS 26.5 for this Mac
Status: Accepted · 26 November 2026 · Milestone 1 (M1-T01)

## Context
Build plan §2.2 named `iPhone 17` on `iOS 27.0`. On the build Mac the iOS 27.0 runtime is registered with CoreSimulator but its volume is not mounted: `xcrun simctl boot` reports "The iOS 27.0 simulator runtime is not available. runtime path not found", and `xcodebuild test` fails to install the app. iOS 26.5 boots and runs the tests. No iOS 17 runtime is installed.

## Decision
- `scripts/toolchain.env` pins `iPhone 17` on `iOS 26.5`, which is what the evidence in the status table was produced on.
- The Xcode pin is the installed 27.2 (27B52) with Swift 6.4.2; the plan observed 27.0 at planning time and Xcode updated since.
- Re-pin to iOS 27.0 after re-downloading the runtime (Xcode > Settings > Components), re-run `scripts/check.sh --ui`, and update this ADR.

## Consequences
- Nothing in this repository has been run on iOS 27.0 or on an iOS 17 runtime. The deployment target is iOS 17.0 and has been compiled for, but that is not runtime evidence. Record as Not run.
