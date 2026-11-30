# AMS Health Mgt

A private health-records app for two people — iPhone, iPad and Mac, in Swedish. Not offered to anyone else.

- **What it holds:** the original papers (PDF, photo), vaccines, blood values and measurements over the years, a timeline of visits, a directory — each value with where it came from, and the original one tap away.
- **Where the data lives:** in the owners' iCloud only. This repository holds the code — never anything about anyone's health. Every example, test and guide picture uses invented people and values.
- **What it is not:** it shows a person's own records and published sources. It never gives personal medical advice.

## Layout
- `Core/` — HealthCore: the records, the merge between devices, the change log, the dated facts and the published formulas. `swift test --package-path Core`
- `App/` — the SwiftUI screens (one target for iOS and macOS). `xcodegen generate`, then build the `AMSHealthMgt` scheme.
- `Docs/` — the written specification and the research behind it (sources with dates).
- `Tools/` — icon and release scripts.
