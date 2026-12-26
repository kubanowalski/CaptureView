# Security policy

## Reporting a vulnerability

Please use [GitHub’s private vulnerability report form](https://github.com/kubanowalski/CaptureView/security/advisories/new) for suspected security or privacy issues. If the form is unavailable, open an issue asking for a private contact method without disclosing details.

Include the CaptureView version, macOS version, steps to reproduce, expected behavior and impact. Replace private video, account names, device identifiers, paths and credentials with safe examples. Please keep sensitive reports out of public issues and pull requests.

## Versions and downloads

Security fixes target the latest stable release. Include the affected version even if you found a problem in an older build.

Get the app from [official releases](https://github.com/kubanowalski/CaptureView/releases). The 5.0.1 binary is ad hoc signed and has no Apple Developer ID signature or notarization. Compare the ZIP checksum with the release notes to detect a mismatched download. The checksum alone cannot establish the publisher’s identity.

If you prefer, review the tagged source and build locally with `./build.command --build-only`. Leave macOS security protections enabled.
