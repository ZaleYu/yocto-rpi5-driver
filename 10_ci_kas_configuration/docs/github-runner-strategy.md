# GitHub Runner Strategy

## 1. Purpose

The Stage 10 workflow separates inexpensive metadata verification from
resource-intensive Yocto compilation.

---

## 2. GitHub-Hosted Runner

The automatic job uses:

```yaml
runs-on: ubuntu-24.04
```

Responsibilities:

```text
Static syntax checks
kas YAML validation
Workflow validation
Locked repository checkout
BitBake parse
Resolved metadata evidence
```

The hosted job is intentionally bounded by a 90-minute timeout and does not
attempt a complete Raspberry Pi image build.

---

## 3. Self-Hosted Runner

Compilation profiles require:

```yaml
runs-on: [self-hosted, linux, x64, yocto]
```

Recommended host:

```text
Operating system:
    Ubuntu 24.04 LTS

CPU:
    8 logical cores or more

RAM:
    16 GB minimum

Free disk:
    150 GB minimum

Storage:
    Native Linux, case-sensitive filesystem
```

The custom `yocto` label prevents the workflow from selecting an unrelated
self-hosted runner.

---

## 4. Persistent Cache

Set the repository variable:

```text
YOCTO_CI_CACHE_ROOT=/large-disk/yocto-ci-cache
```

Result:

```text
/large-disk/yocto-ci-cache/
├── downloads/
└── sstate-cache/
```

The workflow does not remove these directories when `clean_build_directory` is
selected. Only the Stage 10 Build Directory is removed.

---

## 5. Security Policy

The workflow uses:

```yaml
permissions:
  contents: read
```

and disables credential persistence during checkout:

```yaml
persist-credentials: false
```

The CI scripts do not require repository write access.

Self-hosted runners should be used only with repositories and contributors that
are trusted to execute code on that runner.

---

## 6. Artifact Policy

Default evidence:

```text
Resolved kas YAML
Generated BitBake configuration
Image manifest
Validation logs
Failure context
```

Retention:

```text
Evidence:
    14 days

Compressed WIC image:
    3 days
```

The compressed WIC image is uploaded only after an explicit manual request.
`compression-level: 0` avoids wasting time trying to recompress a `.bz2` file.
