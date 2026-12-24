# Public Release Checklist

Review the complete source history intended for publication. Do not import
private operations history, deployment hostnames, account identifiers or
infrastructure notes. When publishing a private operations checkout for the
first time, start a new source repository from a reviewed snapshot.

- Apache License 2.0 is recorded in the repository `LICENSE`.
- Confirm `README.md`, examples and tests contain placeholders only.
- Review `THIRD-PARTY-NOTICES.md` against the release dependency tree.
- From a fresh checkout, run `mvn verify` and the complete
  [shell suite](../README.md#validation) without any sibling repositories.
- Check the tag in the [build guide](../README.md#build) against the parent
  and module POMs, the embedding example and the gateway installer's JAR path.
- Verify vendored checksums, then run a secret scanner against the new
  repository and its complete history. The Gitleaks path exception is limited
  to the recorded unmodified minified xterm.js file.
- Confirm no `.env`, private key, Tunnel token, JWT, `known_hosts` deployment
  file or target configuration is tracked.
- Review vendored xterm license files and retain their notices.
- Verify vendored files against `docs/dependency-provenance.md`; update versions,
  upstream URLs and checksums together.
- Before publishing executable JARs, bundle required third-party license and
  notice texts and document source availability for EPL-licensed pty4j.
- Enable private vulnerability reporting.
- Protect the main branch and require pull requests with passing CI.
  Code-owner approval is optional for the single-maintainer workflow.
- Build release artifacts from CI and publish checksums.
- Keep deployment-specific state in a separate private operations repository.

Repository visibility alone does not grant rights beyond the terms in the
project and third-party license files.
