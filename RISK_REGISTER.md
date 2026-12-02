# Risk register

| Risk | Mitigation | Status |
|---|---|---|
| macOS SDK differences or Bluetooth API availability | Minimum and current macOS CI builds, hardware test per architecture | Pending actual runs |
| Meeting client overrides system default | Display system scope and instruct users to confirm the meeting app route | Check per app |
| Changed Sony firmware or competing multipoint control | Use documented subset of upstream protocol, bounded storage and retries, show observed state | Firmware matrix pending |
| Route changes settle after shutdown or restoration window | Observe actual routes, wait briefly during normal meeting end, restore only the routes still owned | Hardware timing pending |
| Third-party protocol licensing | Preserve pinned upstream terms and provenance, audit every addition | See dependency notices |
| Ad hoc build distributed beyond development machine | Release workflow supports Developer ID and notarization | Credentials pending |
