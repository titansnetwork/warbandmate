# Security Policy

WarbandMate is a client-side World of Warcraft add-on suite. It runs inside the
WoW UI sandbox and:

- makes **no network requests** and does not bundle third-party libraries;
- stores configuration and character data only in local WoW SavedVariables
  (`WTF/Account/<account>/SavedVariables/WarbandMate*.lua`);
- never asks for account credentials or external executables.

## Reporting a vulnerability

If you find a security or taint issue (for example an unsafe global write, a
script that could execute arbitrary input from chat/SavedVariables, or a taint
exploit affecting other add-ons), please report it privately using the
repository's GitHub Security Advisory page, or open an issue with a minimal
reproduction if private reporting is unavailable. Do not include personal
SavedVariables or account information in public reports.

Only the current v2 line under `addons/` is supported. Legacy 1.x root folders
are unmaintained and out of scope.
