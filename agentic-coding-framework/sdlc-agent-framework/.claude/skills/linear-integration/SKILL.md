---
name: linear_integration
description: Create and manage Linear epics, issues, and sprints
---

# Linear Integration Skill

Provides helpers that wrap the Linear MCP server for structured project tracking.

## linear_create_epic
```python
from src.mcp_servers.linear_server import LinearMCPServer

async def linear_create_epic(client: LinearMCPServer, title: str, description: str):
    return await client.create_epic(title, description)
```

## linear_create_issue
```python
async def linear_create_issue(client: LinearMCPServer, title: str, description: str, parent_id: str | None = None, estimate: int | None = None):
    return await client.create_issue(title, description, parent_id=parent_id, estimate=estimate)
```

## linear_sprint_planning
```python
async def linear_sprint_planning(client: LinearMCPServer, name: str, start_date: str, end_date: str):
    return await client.plan_sprint(name, start_date, end_date)
```

## linear_update_status
```python
async def linear_update_status(client: LinearMCPServer, issue_id: str, state_id: str):
    return await client.update_issue_status(issue_id, state_id)
```
