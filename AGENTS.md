# HeadphoneKit contribution instructions

Use macOS 15 as the minimum deployment target. Keep the routing policy independent of Apple frameworks and the Sony adapter independent of the UI and audio engine. Use public Apple APIs. Preserve the provenance of protocol fixtures and existing notices. Run `swift test` and macOS packaging for changes to the normal app entry point. Mark physical results only after testing on the stated Mac, model, firmware and OS.

The source specification is in [docs/MASTER_SPEC.md](docs/MASTER_SPEC.md). [PROJECT_STATUS.md](PROJECT_STATUS.md) records actual implementation and validation state.
