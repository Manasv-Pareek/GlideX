# Security

## Secrets

Never commit credentials. The following are gitignored and must be created locally:

- `GlideX/GlideX/Core/Gmail/GmailClientSecret.swift` — copy from `GmailClientSecret.swift.example`
- `.env` files and signing certificates (`.p12`, `.cer`, provisioning profiles)

Notarization credentials (`APPLE_ID`, `APPLE_APP_PASSWORD`, `TEAM_ID`) are read from environment variables by `Scripts/make_dmg.sh` and should never be written to files in the repo.

If a secret is committed by mistake, rotate it immediately (for Gmail: Google Cloud Console → Credentials → reset secret), then remove it from history.

## Reporting a vulnerability

Email pareekmanasv@gmail.com with details. Please do not open a public issue.
