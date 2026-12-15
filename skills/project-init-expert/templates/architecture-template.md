# Architecture

## Overview

{{What the system does, its boundaries, and what is deliberately out of scope for now.}}

## Architecture style

{{e.g. A modular monolith organized by feature. Each feature owns its HTTP layer, business
logic and persistence. Chosen because: …}}

## Modules and responsibilities

| Module / folder | Responsibility | May depend on |
|---|---|---|
| `{{…}}` | {{…}} | {{…}} |

## Dependency direction

```
{{e.g.
web (controllers/routes) ──► service ──► repository ──► database
            │                  │
            └──────► shared ◄──┘
}}
```

Rules: {{no cycles; features don't import each other's internals; …}}

## Request / data flow

{{Trace one representative flow end to end, e.g. GET /api/v1/info.}}

## Configuration and environments

{{How config is loaded, profiles/environments, where secrets come from.}}

## Error handling and logging

{{The centralized error mechanism, error shape, and logging approach.}}

## Testing strategy

{{Unit vs integration vs e2e, which tools, and what each level covers.}}

## Key decisions

| # | Decision | Alternatives considered | Reason |
|---|---|---|---|
| 1 | {{e.g. Maven over Gradle}} | {{Gradle}} | {{team familiarity; Initializr default}} |
| 2 | {{e.g. no database yet}} | | {{not required by current scope}} |

## Future evolution

{{What will likely change next and how the structure accommodates it, without building it now.}}
