---
name: code_execution_suite
description: Task breakdown, verification, and safe migrations via code execution
---

# Code Execution Skill Suite

## code_execution_task_breakdown
```python
import json

def code_execution_task_breakdown(requirements: str) -> list[dict]:
    # Placeholder logic, real implementation would use LLM + analysis scripts
    tasks = [{"title": "Analyze requirements", "description": requirements}]
    print(json.dumps(tasks, indent=2))
    return tasks
```

## code_execution_verify_change
```python
import subprocess

def code_execution_verify_change(command: str = "npm run test") -> int:
    return subprocess.call(command, shell=True)
```

## code_execution_flyway_safe
```python
import subprocess

def code_execution_flyway_safe(command: str = "./mvnw flyway:migrate") -> int:
    return subprocess.call(command, shell=True)
```
