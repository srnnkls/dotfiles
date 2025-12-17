---
issue_type: ${ISSUE_TYPE}
created: ${DATE}
status: Active
claude_plan: ${CLAUDE_PLAN_PATH}
---

# ${SPEC_NAME}

## Goal

${GOAL_DESCRIPTION}

## Requirements

### Functional Requirements

- ${FUNCTIONAL_REQ_1}
- ${FUNCTIONAL_REQ_2}
- ${FUNCTIONAL_REQ_3}

### Technical Requirements

- ${TECHNICAL_REQ_1}
- ${TECHNICAL_REQ_2}

## Acceptance Criteria

- [ ] ${ACCEPTANCE_CRITERION_1}
- [ ] ${ACCEPTANCE_CRITERION_2}
- [ ] ${ACCEPTANCE_CRITERION_3}

<!-- API Contract section: Include when Feature/Initiative involves API changes -->
## API Contract

> Include when: Feature/Initiative involves API changes

### Endpoints

| Method | Path | Purpose |
|--------|------|---------|
| ${METHOD} | ${PATH} | ${PURPOSE} |

### Request/Response

```yaml
# ${ENDPOINT_NAME}
request:
  ${REQUEST_SCHEMA}
response:
  ${RESPONSE_SCHEMA}
```

<!-- End API Contract section -->

## Dependency Graph

> Machine-readable: [dependencies.yaml](dependencies.yaml)

```
Phase 1 (${PHASE_1_NAME})
├── ${TASK_1}
└── ${TASK_2}
        │
Phase 2 (${PHASE_2_NAME})
├── ${TASK_3} ◄── ${TASK_1}
└── ${TASK_4} ◄── ${TASK_2}
        │
Phase 3 (${PHASE_3_NAME})
└── ${TASK_5} ◄── ${TASK_3}, ${TASK_4}
```

## Non-Goals

- ${EXPLICIT_NON_GOAL_1}
- ${EXPLICIT_NON_GOAL_2}
