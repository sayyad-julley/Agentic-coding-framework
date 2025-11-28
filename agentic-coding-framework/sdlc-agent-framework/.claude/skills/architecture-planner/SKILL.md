---
name: architecture_planner
description: Generate architecture plans and ADRs
---

# Architecture Planner Skill

## generate_architecture_plan
```python
def generate_architecture_plan(service_name: str, requirements: dict):
    plan = {
        "service": service_name,
        "components": requirements.get("components", []),
        "apis": requirements.get("apis", []),
        "data_models": requirements.get("data_models", []),
        "security": requirements.get("security", {}),
        "deployment": requirements.get("deployment", {}),
    }
    return plan
```

## write_adr
```python
import os
from datetime import datetime

def write_adr(title: str, context: str, decision: str, consequences: str):
    os.makedirs("docs/adr", exist_ok=True)
    number = len([name for name in os.listdir("docs/adr") if name.endswith(".md")]) + 1
    filename = f"docs/adr/{number:04d}-{title.lower().replace(' ', '-')}.md"
    content = f"""# {number}. {title}\n\nDate: {datetime.now().strftime('%Y-%m-%d')}\n\n## Status\nAccepted\n\n## Context\n{context}\n\n## Decision\n{decision}\n\n## Consequences\n{consequences}\n"""
    with open(filename, "w", encoding="utf-8") as handle:
        handle.write(content)
    return filename
```
