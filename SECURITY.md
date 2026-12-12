# Security policy

## Reporting a vulnerability

Use [GitHub private vulnerability reporting](https://github.com/yshmarov/active_storage_metadata_stripper/security/advisories/new)
or email the [maintainer](mailto:yashm@outlook.com). Include the gem version,
environment, impact, and a reproduction with synthetic data. Keep security
reports in the private channel and omit credentials, customer files, and
production data.

## Security boundary

- The gem rewrites supported formats on a local working copy. Verify
  `supported_content_types` against your app's accepted types. Unsupported
  formats pass through. The metadata checks cover a defined set of EXIF,
  IPTC, XMP, ID3, PDF, and QuickTime fields.
- The model hook handles Rails multipart uploads. Route browser direct
  uploads through a server-side intake path when metadata must be removed
  before storage.
- Apply separate controls for redacting visible content, sanitizing active
  document features, and scanning for malware.
- The host app owns upload limits and the installed libvips, ExifTool, and
  qpdf versions. Keep those tools current. Image rewriting in 0.1.0 retains
  the first frame of an animated image.
