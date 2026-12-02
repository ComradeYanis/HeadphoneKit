# ADR 0002 · User-controlled Meeting Mode

Status: accepted for source alpha.

A meeting is an explicit user action. The app applies eligible routing and keeps a temporary record to restore routes if it still owns them. App/process presence alone cannot determine if a meeting is running. Automatically modifying routes based on foreground applications could interrupt playback or calls. The current workflow uses no Accessibility permission, screen capture, browser extension or microphone activation for meeting detection.
