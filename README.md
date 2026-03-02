# Docker Testing Environment for Debian Virtual Package Conflicts

Docker-based test environment with dummy `.deb` packages to validate that
Debian virtual package conflicts (`Provides`/`Conflicts`/`Replaces`) work
correctly for Gazebo's rotary (rolling) release packaging strategy.

Related PR: [scpeters/gz-rotary-cmake-release#1](https://github.com/scpeters/gz-rotary-cmake-release/pull/1)

## Background

Gazebo's rotary release strategy uses Debian virtual packages to ensure mutual
exclusion between the unversioned rotary package and versioned stable packages.
The mechanism follows [Debian Policy 7.5](https://www.debian.org/doc/debian-policy/ch-relationships.html#conflicting-binary-packages-conflicts):
symmetric conflicts via a virtual package ensure that only one provider can be
installed at a time, without needing to re-release old packages.

- **Rotary (unversioned) packages** declare `Provides: libgz-cmake-dev-generic` +
  `Conflicts: libgz-cmake-dev-generic` plus explicit conflicts with legacy
  versioned packages.
- **Future versioned packages** (post-Jetty) only need
  `Provides: libgz-cmake-dev-generic` + `Conflicts: libgz-cmake-dev-generic` —
  no growing legacy conflict list.

## Test Packages

All packages are dummy/empty dev packages carrying only metadata and a unique
marker file.

| Package | Version | Provides | Conflicts | Replaces | Simulates |
|---------|---------|----------|-----------|----------|-----------|
| `libgz-cmake4-dev` | 4.0.0 | — | — | — | Legacy Harmonic-era |
| `libgz-cmake5-dev` | 5.0.0 | — | — | — | Legacy Ionic-era |
| `libgz-cmake-dev` | 5.999.0 | `libgz-cmake-dev-generic` | `libgz-cmake-dev-generic, libgz-cmake4-dev, libgz-cmake5-dev` | `libgz-cmake4-dev, libgz-cmake5-dev` | Rotary package |
| `libgz-cmake6-dev` | 6.0.0 | `libgz-cmake-dev-generic` | `libgz-cmake-dev-generic` | — | Future Jetty stable |
| `libgz-cmake7-dev` | 7.0.0 | `libgz-cmake-dev-generic` | `libgz-cmake-dev-generic` | — | Future K-release stable |

## Test Cases and Results

All 10 tests pass (verified on `ubuntu:noble`).

### Group 1: Rotary conflicts with legacy packages

| # | Scenario | Expected | Result |
|---|----------|----------|--------|
| 1 | Install `libgz-cmake4-dev`, then `libgz-cmake-dev` | apt removes cmake4, installs rotary | PASS |
| 2 | Install `libgz-cmake5-dev`, then `libgz-cmake-dev` | apt removes cmake5, installs rotary | PASS |
| 3 | Install `libgz-cmake-dev`, then attempt `libgz-cmake4-dev` | apt refuses or removes rotary | PASS |
| 4 | Install both `libgz-cmake4-dev` + `libgz-cmake5-dev`, then `libgz-cmake-dev` | both legacy removed, rotary installed | PASS |

### Group 2: Future versioned packages conflict with rotary

| # | Scenario | Expected | Result |
|---|----------|----------|--------|
| 5 | Install `libgz-cmake-dev` (rotary), then `libgz-cmake6-dev` (jetty) | rotary removed, jetty installed | PASS |
| 6 | Install `libgz-cmake6-dev` (jetty), then `libgz-cmake-dev` (rotary) | jetty removed, rotary installed | PASS |

These two tests are particularly important: neither package names the other in
its `Conflicts` field. The mutual exclusion works **purely through the
`libgz-cmake-dev-generic` virtual package**. Apt correctly resolves the conflict
in both directions — it plans removal of the incumbent package and installs the
new one.

### Group 3: Future versions conflict with each other

| # | Scenario | Expected | Result |
|---|----------|----------|--------|
| 7 | Install `libgz-cmake6-dev` (jetty), then `libgz-cmake7-dev` (K-release) | jetty removed, K installed | PASS |

### Group 4: Legacy packages remain co-installable

| # | Scenario | Expected | Result |
|---|----------|----------|--------|
| 8 | Install `libgz-cmake4-dev`, then `libgz-cmake5-dev` | both co-exist | PASS |

No regression: legacy packages that don't participate in the virtual package
mechanism remain freely co-installable.

### Group 5: Edge cases

| # | Scenario | Expected | Result |
|---|----------|----------|--------|
| 9 | Install `libgz-cmake-dev` (rotary), reinstall same | succeeds | PASS |
| 10 | Install `libgz-cmake6-dev` (jetty), then `libgz-cmake4-dev` (legacy) | both co-exist | PASS |

Test 10 is a critical edge case: future versioned packages conflict only via the
`libgz-cmake-dev-generic` virtual package, and legacy packages don't provide it.
This confirms that jetty and pre-rotary legacy packages can coexist without any
explicit exception lists.

## Usage

```bash
docker build -t gz-virtual-pkg-test .
docker run --rm gz-virtual-pkg-test
```

Expected output: all 10 test cases with PASS/FAIL status and a summary.

## Implementation Notes

- The tests use a **local APT repository** (`dpkg-scanpackages` + `file:///`
  source) rather than raw `dpkg -i`. This is essential because `dpkg -i` alone
  does not auto-resolve conflicts — only `apt` exercises the full
  `Provides`/`Conflicts`/`Replaces` logic.
- Each test case starts from a clean state (all test packages purged) to ensure
  independence.
- Packages contain a unique marker file under `/usr/share/doc/<pkg>/` to avoid
  dpkg file-level conflicts that would be unrelated to the metadata being tested.
