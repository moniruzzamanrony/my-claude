# Architecture Analysis

[← Back to summary](README.md)

## Verified architecture style

{{Layered / feature-based / hexagonal / modular monolith / microservice / …}}. Evidence:
{{which imports and flows confirm it}}.

## Module and layer map

```
{{module or layer}} ──► {{depends on}}
```

{{Optional Mermaid diagram of the actual dependency direction.}}

## Traced flows

### Flow 1: {{e.g. POST /orders}}

1. `{{path}}:{{line}}` {{Class#method}}: {{what it does}}
2. …

### Flow 2: {{…}}

## Boundary assessment

| Boundary | Holds? | Evidence |
|---|---|---|
| Web → business logic | {{Yes / Partially / No}} | `{{path:line}}` |
| Business logic → persistence | | |
| Business logic → external integrations | | |

## Findings

{{ARCH-xxx findings in the format from references/reporting-format.md, most severe first.
If none: "Reviewed: … No issues found."}}
