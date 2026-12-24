# Dependency Provenance

This file records the origin of third-party files committed directly to the
repository. It supports reproducible review and does not replace an upstream
license.

## First-Party Material

The Java, JavaScript, shell, HTML, CSS and documentation outside the vendored
directory were developed for Browser SSH under the direction of the project
maintainer. AI coding agents assisted with implementation and review as disclosed
in the README. The maintainer reviewed the resulting repository and its live
deployment before the initial public release.

`browser-ssh-gateway/src/main/resources/static/favicon.svg` is an original,
project-specific geometric terminal mark. It was not copied from an icon library
or third-party product asset.

## Standalone Broker

The fixed-target broker originated in [Browser SSH](https://github.com/nshes/browser-ssh/tree/f80ed39da8d65fb52010bda914a0c9174302c78f/deploy).
Version 0.3.0 brings the server, target helper, installer, service and sshd
configuration, example and tests back from the Apache-2.0
[broker source at 56bb022](https://github.com/nshes/openstack-vm-ssh-relay/tree/56bb0223cbe7261a621faab59698a4a64af24c89/broker/browser-ssh).
The example points to this repository's hybrid guide. Local tests cover both
ends of the protocol and checkout paths containing spaces. Browser SSH maintains
these files in [deploy](../deploy/) and [tests](../tests/). The historical
source link is for attribution only. See [NOTICE](../NOTICE).

## Vendored xterm Files

The following files are unmodified files from official npm packages published by
the xterm.js project. The matching upstream MIT licenses are stored beside them.

| Repository file | Official package file | SHA-256 |
| --- | --- | --- |
| `vendor/xterm/xterm.js` | `@xterm/xterm@5.5.0/package/lib/xterm.js` | `1f991ac3b4b283ebf96e60ae23a00a52765dd3a2e46fa6fdda9f1aab032f7495` |
| `vendor/xterm/xterm.css` | `@xterm/xterm@5.5.0/package/css/xterm.css` | `ba8e6985669488981ccf40c0cefe3aba80722cb6c92de7ad628b0bd717faf2b6` |
| `vendor/xterm/LICENSE.xterm` | `@xterm/xterm@5.5.0/package/LICENSE` | `b569f629d00f2626a8100df2a1798210535621e42164dfd426a6fe5aac7b0ccd` |
| `vendor/xterm/addon-fit.js` | `@xterm/addon-fit@0.10.0/package/lib/addon-fit.js` | `bdaefa370b1bfc42ee88d46fe6072400902a4d4b2d45cd93438dda9b23c97089` |
| `vendor/xterm/LICENSE.addon-fit` | `@xterm/addon-fit@0.10.0/package/LICENSE` | `e256f01188af527e4d06d21d06fbf785ae9c50d4b328bf03cbe0ba7f0aa4228f` |

Official package pages:

- `https://www.npmjs.com/package/@xterm/xterm/v/5.5.0`
- `https://www.npmjs.com/package/@xterm/addon-fit/v/0.10.0`
- `https://github.com/xtermjs/xterm.js`

To reproduce the comparison, download the two package archives from the npm
registry, hash the listed files without transforming them and compare those
hashes with `sha256sum` against the repository files.

## Maven Dependencies

Maven dependencies are declared by coordinates rather than copied into the Git
source tree. The build currently uses `org.jetbrains.pty4j:pty4j:0.13.12`; its
official Maven metadata declares EPL 1.0 and points to
`https://github.com/JetBrains/pty4j` for source. Review the complete resolved
runtime tree before publishing executable artifacts because transitive versions
can change when the parent dependency management changes.

The parent POM uses Spring Boot `4.1.3`, a supported maintenance release, and
overrides its Jackson 2 compatibility BOM to `2.21.9`, the current 2.21 LTS
patch. This replaces the vulnerable `2.21.5` pin. The gateway uses Boot's
`spring-boot-jackson2` compatibility module to retain the reusable core's
Jackson 2 `ObjectMapper` API; migrating that public API to Jackson 3 is a
separate compatibility change. The Jackson 3 BOM is patched to `3.1.9` and
Tomcat to `11.0.29`; Boot manages the remaining runtime dependencies.

Upstream release evidence reviewed on 2026-12-08:

- [Spring Boot 4.1.3](https://spring.io/blog/2026/11/20/spring-boot-4-1-3-available-now/)
- [Jackson 2.21.9](https://github.com/FasterXML/jackson/wiki/Jackson-Release-2.21.9)
- [Jackson 3.1.9](https://github.com/FasterXML/jackson/wiki/Jackson-Release-3.1.9)
- [Tomcat 11 security fixes](https://tomcat.apache.org/security-11.html)
- [Boot's Jackson 2 migration support](https://github.com/spring-projects/spring-boot/wiki/Spring-Boot-4.0-Migration-Guide#jackson-2-compatibility)

Tomcat `11.0.29` is listed for CVE-2026-133325, which requires a Tomcat cluster
using TLS 1.3 with TLS-PSK. This gateway does not configure clustering or
TLS-PSK. Do not enable that combination; recheck upstream's `11.0.30` fix
before adding clustering.

An OSV query on 2026-12-08 returned no matches for the 81 resolved third-party
runtime artifact/version pairs after these upgrades. This is a dated database
check, not a guarantee that no vulnerability exists; the upstream Tomcat item
above is tracked separately.
