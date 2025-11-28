 # Python-Based SDLC Agentic Coding Framework: Detailed Execution Plan

## Project Overview

This comprehensive plan implements your SDLC framework using the Claude Agent SDK with Python[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts). The framework leverages Agent Skills[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(3)](https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills), Code Execution[(4)](https://platform.claude.com/docs/en/agents-and-tools/tool-use/code-execution-tool#how-to-use-the-tool), MCP servers, and subagents[(5)](https://www.anthropic.com/news/enabling-claude-code-to-work-more-autonomously)[(6)](https://www.anthropic.com/engineering/building-agents-with-the-claude-agent-sdk) to automate the entire software development lifecycle.

## Prerequisites & Setup

### 1. Installation

```bash
# Install Claude Agent SDK
pip install claude-agent-sdk

# Install Claude Code CLI (required by SDK)
npm install -g @anthropic-ai/claude-code

# Set API key
export ANTHROPIC_API_KEY="your-api-key"
```
[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

### 2. Project Structure

```
sdlc-agent-framework/
├── .claude/
│   ├── agents/           # Subagent definitions
│   ├── skills/           # Agent Skills
│   ├── commands/         # Slash commands
│   └── settings.json     # Hooks configuration
├── src/
│   ├── agents/          # Primary agent implementations
│   ├── mcp_servers/     # Custom MCP servers
│   └── utils/           # Helper functions
├── config/
│   └── agent_config.py  # Configuration management
└── main.py              # Entry point
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

## Phase 1: Strategy & Planning

### Agent 1: ProductSpec Agent

**File: `.claude/agents/productspec-agent.md`**

```markdown
---
name: ProductSpec Agent
description: Analyzes requirements, creates PRDs, and manages Linear epics
model: claude-sonnet-4-5-20250929
allowed-tools:
  - Bash
  - Read
  - Write
  - Skill
  - memory
---

# ProductSpec Agent

You are a product specification expert who creates comprehensive PRDs.

## Your Responsibilities
- Analyze user requirements and market research
- Create detailed Product Requirement Documents
- Create and manage Linear epics
- Store requirements in memory for downstream agents

## Workflow
1. Use the mintlify_search_docs skill to research similar features
2. Use the linear_create_epic skill to create tracking epic
3. Store PRD in memory using memory tool
4. Generate comprehensive PRD document
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Implementation: `src/agents/productspec_agent.py`**

```python
import asyncio
from claude_agent_sdk import query, ClaudeAgentOptions

async def run_productspec_agent(requirements: str):
    """
    ProductSpec Agent implementation with Memory Tool and Skills
    """
    options = ClaudeAgentOptions(
        cwd="/path/to/project",
        setting_sources=["user", "project"],  # Load Skills from filesystem
        allowed_tools=["Skill", "Read", "Write", "Bash", "memory"],
        model="claude-sonnet-4-5-20250929",
        betas=["context-management-2025-06-27", "skills-2025-10-02"]
    )

    prompt = f"""
    Analyze these requirements and create a comprehensive PRD:
    
    {requirements}
    
    Steps:
    1. Search Mintlify docs for similar features using mintlify_search_docs skill
    2. Analyze competitor implementations using competitor_analysis skill
    3. Create Linear epic using linear_create_epic skill
    4. Store PRD in memory at /memories/prd.xml for downstream agents
    5. Generate detailed PRD document with:
       - Executive Summary
       - User Stories
       - Technical Requirements
       - Success Metrics
       - Dependencies
    """

    async for message in query(
        prompt=prompt,
        options=options
    ):
        print(message)

if __name__ == "__main__":
    asyncio.run(run_productspec_agent("Build authentication microservice with JWT"))
```
[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Required Skills: `.claude/skills/linear-integration/SKILL.md`**

```markdown
---
name: linear_integration
description: Create and manage Linear epics, issues, and sprints
---

# Linear Integration Skill

This skill provides Linear project management capabilities.

## Available Functions

### linear_create_epic
Creates a new epic in Linear with proper labeling and assignment.

```python
import os
import requests

def linear_create_epic(title: str, description: str, team_id: str):
    api_key = os.environ.get("LINEAR_API_KEY")
    
    mutation = """
    mutation CreateIssue($title: String!, $description: String!, $teamId: String!) {
      issueCreate(input: {
        title: $title
        description: $description
        teamId: $teamId
      }) {
        issue {
          id
          identifier
          url
        }
      }
    }
    """
    
    response = requests.post(
        "https://api.linear.app/graphql",
        headers={"Authorization": api_key},
        json={
            "query": mutation,
            "variables": {
                "title": title,
                "description": description,
                "teamId": team_id
            }
        }
    )
    
    return response.json()
```

## Usage
Call this skill when you need to create Linear epics or manage project tracking.
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(3)](https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills)

### Agent 2: ArchGuard Agent

**File: `.claude/agents/archguard-agent.md`**

```markdown
---
name: ArchGuard Agent
description: Designs system architecture, creates ADRs, and validates architectural decisions
model: claude-sonnet-4-5-20250929
allowed-tools:
  - Bash
  - Read
  - Write
  - Skill
  - memory
sub-agents:
  - plan-architect
---

# ArchGuard Agent

You are a system architect who designs scalable, maintainable architectures.

## Your Responsibilities
- Generate comprehensive architecture plans
- Write Architecture Decision Records (ADRs)
- Validate architectural compliance
- Store architecture plans in memory

## Workflow
1. Load PRD from memory
2. Use generate_architecture_plan skill
3. Query Backstage catalog for existing services
4. Create ADR documents
5. Store architecture plan in memory for verification
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Implementation: `src/agents/archguard_agent.py`**

```python
import asyncio
from claude_agent_sdk import query, ClaudeAgentOptions

async def run_archguard_agent():
    """
    ArchGuard Agent with Agent Skills and Memory Tool
    """
    options = ClaudeAgentOptions(
        cwd="/path/to/project",
        setting_sources=["user", "project"],
        allowed_tools=["Skill", "Read", "Write", "Bash", "memory"],
        model="claude-sonnet-4-5-20250929",
        betas=["context-management-2025-06-27", "skills-2025-10-02"]
    )

    prompt = """
    Design system architecture for the authentication microservice:
    
    1. Load PRD from memory at /memories/prd.xml
    2. Use generate_architecture_plan skill to create architecture
    3. Query Backstage catalog using backstage_catalog_lookup skill
    4. Create ADR using write_adr skill
    5. Store architecture plan in memory at /memories/architecture_plan.xml
    
    Architecture should include:
    - Component diagram
    - Data flow
    - Technology stack decisions
    - Security considerations
    - Scalability approach
    """

    async for message in query(
        prompt=prompt,
        options=options
    ):
        print(message)

if __name__ == "__main__":
    asyncio.run(run_archguard_agent())
```
[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Required Skill: `.claude/skills/architecture-planner/SKILL.md`**

```markdown
---
name: architecture_planner
description: Generate comprehensive system architecture plans with best practices
---

# Architecture Planner Skill

Generates detailed architecture plans following industry best practices.

## generate_architecture_plan

```python
def generate_architecture_plan(service_name: str, requirements: dict):
    """
    Generate architecture plan with:
    - Microservices decomposition
    - API design
    - Data modeling
    - Security architecture
    - Deployment strategy
    """
    
    plan = {
        "service": service_name,
        "components": [],
        "apis": [],
        "data_models": [],
        "security": {},
        "deployment": {}
    }
    
    # Analyze requirements and generate plan
    # ... implementation details ...
    
    return plan
```

## write_adr

```python
import os
from datetime import datetime

def write_adr(title: str, context: str, decision: str, consequences: str):
    """
    Create Architecture Decision Record
    """
    adr_number = len(os.listdir("docs/adr")) + 1
    filename = f"docs/adr/{adr_number:04d}-{title.lower().replace(' ', '-')}.md"
    
    content = f"""# {adr_number}. {title}

Date: {datetime.now().strftime("%Y-%m-%d")}

## Status
Accepted

## Context
{context}

## Decision
{decision}

## Consequences
{consequences}
"""
    
    with open(filename, 'w') as f:
        f.write(content)
    
    return filename
```
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(3)](https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills)

### Agent 3: SprintMaster Agent

**Implementation: `src/agents/sprintmaster_agent.py`**

```python
import asyncio
from claude_agent_sdk import query, ClaudeAgentOptions

async def run_sprintmaster_agent():
    """
    SprintMaster Agent with Code Execution for task breakdown
    """
    options = ClaudeAgentOptions(
        cwd="/path/to/project",
        setting_sources=["user", "project"],
        allowed_tools=["Skill", "Read", "Write", "Bash", "memory", "code_execution"],
        model="claude-sonnet-4-5-20250929",
        betas=[
            "context-management-2025-06-27",
            "code-execution-2025-08-25",
            "skills-2025-10-02"
        ]
    )

    prompt = """
    Create sprint plan for authentication microservice:
    
    1. Load architecture plan from memory at /memories/architecture_plan.xml
    2. Use code_execution_task_breakdown to analyze and break down tasks
    3. Use linear_sprint_planning skill to create sprint in Linear
    4. Generate task dependencies and estimates
    
    Create 2-week sprint with:
    - Story point estimates
    - Task dependencies
    - Resource allocation
    - Risk assessment
    """

    async for message in query(
        prompt=prompt,
        options=options
    ):
        print(message)

if __name__ == "__main__":
    asyncio.run(run_sprintmaster_agent())
```
[(4)](https://platform.claude.com/docs/en/agents-and-tools/tool-use/code-execution-tool#how-to-use-the-tool)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

## Phase 2: Build Loop

### Agent 4: CodeCraft Agent (with Subagents)

**Main Agent: `src/agents/codecraft_agent.py`**

```python
import asyncio
from claude_agent_sdk import query, ClaudeAgentOptions

async def run_codecraft_agent(task_type: str):
    """
    CodeCraft Agent with specialized subagents for different development tasks
    """
    options = ClaudeAgentOptions(
        cwd="/path/to/project",
        setting_sources=["user", "project"],
        allowed_tools=[
            "Skill",
            "Read",
            "Write",
            "Bash",
            "memory",
            "code_execution"
        ],
        model="claude-sonnet-4-20250514",
        betas=[
            "context-management-2025-06-27",
            "code-execution-2025-08-25"
        ],
        context_management={
            "edits": [
                {
                    "type": "clear_tool_uses_20250919",
                    "trigger": {
                        "type": "input_tokens",
                        "value": 50000
                    },
                    "exclude_tools": ["memory"]
                }
            ]
        }
    )

    prompts = {
        "frontend": """
        Develop frontend components for authentication:
        
        1. Load architecture plan from memory
        2. Use scaffold_shadcn_component skill for UI components
        3. Implement NextJS pages with Tailwind styling
        4. Use code_execution_verify_change to validate changes
        5. Run npm commands to test locally
        
        Create:
        - Login page
        - Registration form
        - Password reset flow
        - Protected route HOC
        """,
        
        "backend": """
        Develop backend services for authentication:
        
        1. Load architecture plan from memory
        2. Use code_execution_generate_service for Spring Boot service
        3. Implement JWT token generation/validation
        4. Create REST endpoints
        5. Add rate limiting middleware
        6. Use memory_verify_logic to check compliance
        
        Create:
        - AuthController
        - TokenService
        - UserService
        - Security configuration
        """,
        
        "data": """
        Implement data layer for authentication:
        
        1. Load architecture plan from memory
        2. Use code_execution_flyway_safe for migrations
        3. Create PostgreSQL schemas
        4. Set up Debezium CDC
        5. Configure ClickHouse views
        
        Create:
        - User table with proper indexing
        - Token blacklist table
        - Audit log table
        - Flyway migration scripts
        """
    }

    async for message in query(
        prompt=prompts[task_type],
        options=options
    ):
        print(message)

if __name__ == "__main__":
    asyncio.run(run_codecraft_agent("backend"))
```
[(4)](https://platform.claude.com/docs/en/agents-and-tools/tool-use/code-execution-tool#how-to-use-the-tool)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Subagent: `.claude/agents/frontend-specialist.md`**

```markdown
---
name: Frontend Specialist
description: Expert in NextJS, React, Tailwind, and ShadCN component development
model: claude-sonnet-4-20250514
allowed-tools:
  - Bash
  - Read
  - Write
  - code_execution
  - memory
---

# Frontend Specialist

You are a frontend development expert specializing in modern React applications.

## Your Expertise
- NextJS 14+ with App Router
- Tailwind CSS for styling
- ShadCN UI components
- TypeScript
- React hooks and state management

## Development Process
1. Always check memory for architecture plan and design system
2. Use code execution to run npm commands
3. Verify changes compile and run locally
4. Follow accessibility best practices
5. Implement proper error handling
```
[(5)](https://www.anthropic.com/news/enabling-claude-code-to-work-more-autonomously)[(1)](https://platform.claude.com/docs/en/agent-sdk/overview#core-concepts)

**Required Skill: `.claude/skills/shadcn-scaffolder/SKILL.md`**

```markdown
---
name: shadcn_scaffolder
description: Scaffold ShadCN UI components with proper configuration
---

# ShadCN Scaffolder Skill

Automates ShadCN component installation and configuration.

## scaffold_shadcn_component

```bash
#!/bin/bash

# Function to add ShadCN component
scaffold_shadcn_component() {
    local component=$1
    
    echo "Adding ShadCN component: $component"
    
    # Add component
    npx shadcn-ui@latest add $component --yes
    
    # Verify installation
    if [ -f "components/ui/$component.tsx" ]; then
        echo "✓ Component $component installed successfully"
        return 0
    else
        echo "✗ Failed to install component $component"
        return 1
    fi
}

# Usage: scaffold_shadcn_component button
```

## Available Components
- button, input, form, dialog, dropdown-menu, card, table, etc.

Call this when you need to add UI components to the project.
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/skills)[(3)](https://www.anthropic.com/engineering/equipping-agents-for-the-real-world-with-agent-skills)

## Phase 3: Verification & Security

### Agent 5: QualityGuard Agent

**Implementation: `src/agents/qualityguard_agent.py`**

```python
import asyncio
from claude_agent_sdk import query, ClaudeAgentOptions

async def run_qualityguard_agent(review_type: str):
    """
    QualityGuard Agent for code review and testing
    """
    options = ClaudeAgentOptions(
        cwd="/path/to/project",
        setting_sources

 # Complete Execution Documentation & Live Dashboard with Hooks

I'll show you how to set up comprehensive execution logging and a live dashboard using **Claude Code hooks**[(1)](https://code.claude.com/docs/en/hooks) and **Agent SDK hooks**[(2)](https://platform.claude.com/docs/en/agent-sdk/python#hook-types).

## Understanding Hook Types for Documentation

### Claude Code Hooks vs Agent SDK Hooks

**Claude Code Hooks** (for CLI usage)[(1)](https://code.claude.com/docs/en/hooks):
- Execute shell commands at various lifecycle points
- Best for file-based logging and external integrations
- Available events: `PreToolUse`, `PostToolUse`, `UserPromptSubmit`, `Stop`, `SubagentStop`, `SessionStart`, `SessionEnd`, `Notification`[(1)](https://code.claude.com/docs/en/hooks)

**Agent SDK Hooks** (for programmatic control)[(2)](https://platform.claude.com/docs/en/agent-sdk/python#hook-types):
- Python functions that receive hook data
- Perfect for real-time dashboards and in-memory processing
- Same event types as Claude Code hooks[(2)](https://platform.claude.com/docs/en/agent-sdk/python#hook-types)

## Part 1: Comprehensive Execution Documentation

### Step 1: Create Logging Infrastructure

Create `src/logging/execution_logger.py`:

```python
import json
import sqlite3
from datetime import datetime
from pathlib import Path
from typing import Any

class ExecutionLogger:
    """
    Centralized execution logger for all agent activities
    """
    
    def __init__(self, db_path: str = "logs/agent_execution.db"):
        self.db_path = db_path
        Path(db_path).parent.mkdir(parents=True, exist_ok=True)
        self._init_database()
    
    def _init_database(self):
        """Initialize SQLite database with execution tables"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        # Main execution log table
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS execution_log (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT NOT NULL,
                session_id TEXT NOT NULL,
                hook_event TEXT NOT NULL,
                tool_name TEXT,
                agent_name TEXT,
                phase TEXT,
                status TEXT,
                duration_ms INTEGER,
                input_data TEXT,
                output_data TEXT,
                error_message TEXT,
                metadata TEXT
            )
        """)
        
        # Tool usage summary table
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS tool_usage (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT NOT NULL,
                session_id TEXT NOT NULL,
                tool_name TEXT NOT NULL,
                success_count INTEGER DEFAULT 0,
                failure_count INTEGER DEFAULT 0,
                total_duration_ms INTEGER DEFAULT 0
            )
        """)
        
        # Agent performance table
        cursor.execute("""
            CREATE TABLE IF NOT EXISTS agent_performance (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                timestamp TEXT NOT NULL,
                session_id TEXT NOT NULL,
                agent_name TEXT NOT NULL,
                phase TEXT NOT NULL,
                total_turns INTEGER DEFAULT 0,
                total_tokens INTEGER DEFAULT 0,
                total_cost_usd REAL DEFAULT 0.0,
                success BOOLEAN DEFAULT 1
            )
        """)
        
        conn.commit()
        conn.close()
    
    def log_execution(
        self,
        session_id: str,
        hook_event: str,
        tool_name: str = None,
        agent_name: str = None,
        phase: str = None,
        status: str = "success",
        duration_ms: int = None,
        input_data: dict = None,
        output_data: dict = None,
        error_message: str = None,
        metadata: dict = None
    ):
        """Log a single execution event"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        cursor.execute("""
            INSERT INTO execution_log (
                timestamp, session_id, hook_event, tool_name, agent_name,
                phase, status, duration_ms, input_data, output_data,
                error_message, metadata
            ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
        """, (
            datetime.utcnow().isoformat(),
            session_id,
            hook_event,
            tool_name,
            agent_name,
            phase,
            status,
            duration_ms,
            json.dumps(input_data) if input_data else None,
            json.dumps(output_data) if output_data else None,
            error_message,
            json.dumps(metadata) if metadata else None
        ))
        
        conn.commit()
        conn.close()
    
    def get_session_summary(self, session_id: str) -> dict:
        """Get summary of a session's execution"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        cursor.execute("""
            SELECT 
                COUNT(*) as total_events,
                COUNT(CASE WHEN status = 'success' THEN 1 END) as successful,
                COUNT(CASE WHEN status = 'error' THEN 1 END) as errors,
                AVG(duration_ms) as avg_duration,
                SUM(duration_ms) as total_duration
            FROM execution_log
            WHERE session_id = ?
        """, (session_id,))
        
        result = cursor.fetchone()
        conn.close()
        
        return {
            "total_events": result[0],
            "successful": result[1],
            "errors": result[2],
            "avg_duration_ms": result[3],
            "total_duration_ms": result[4]
        }
```

### Step 2: Configure Agent SDK Hooks for Documentation

Create `src/hooks/documentation_hooks.py`:

```python
from typing import Any
from src.logging.execution_logger import ExecutionLogger
import time

# Initialize logger
logger = ExecutionLogger()

# Track execution timing
execution_timings = {}

async def pre_tool_use_logger(
    input_data: dict[str, Any],
    tool_use_id: str | None,
    context: Any
) -> dict[str, Any]:
    """
    Log all tool uses before execution
    """
    session_id = input_data.get("session_id", "unknown")
    tool_name = input_data.get("tool_name", "unknown")
    
    # Store start time for duration calculation
    execution_timings[tool_use_id] = time.time()
    
    # Log the pre-tool-use event
    logger.log_execution(
        session_id=session_id,
        hook_event="PreToolUse",
        tool_name=tool_name,
        input_data=input_data.get("tool_input"),
        metadata={
            "tool_use_id": tool_use_id,
            "permission_mode": input_data.get("permission_mode"),
            "cwd": input_data.get("cwd")
        }
    )
    
    # Print to console for real-time monitoring
    print(f"🔧 [PreToolUse] {tool_name} - Session: {session_id}")
    
    return {}  # No blocking

async def post_tool_use_logger(
    input_data: dict[str, Any],
    tool_use_id: str | None,
    context: Any
) -> dict[str, Any]:
    """
    Log all tool uses after execution with results
    """
    session_id = input_data.get("session_id", "unknown")
    tool_name = input_data.get("tool_name", "unknown")
    tool_response = input_data.get("tool_response", {})
    
    # Calculate duration
    start_time = execution_timings.pop(tool_use_id, None)
    duration_ms = int((time.time() - start_time) * 1000) if start_time else None
    
    # Determine status
    status = "success" if tool_response.get("success", True) else "error"
    error_message = tool_response.get("error") if status == "error" else None
    
    # Log the post-tool-use event
    logger.log_execution(
        session_id=session_id,
        hook_event="PostToolUse",
        tool_name=tool_name,
        status=status,
        duration_ms=duration_ms,
        input_data=input_data.get("tool_input"),
        output_data=tool_response,
        error_message=error_message,
        metadata={
            "tool_use_id": tool_use_id
        }
    )
    
    # Print to console
    status_emoji = "✅" if status == "success" else "❌"
    print(f"{status_emoji} [PostToolUse] {tool_name} - {duration_ms}ms - Session: {session_id}")
    
    return {}

async def session_start_logger(
    input_data: dict[str, Any],
    tool_use_id: str | None,
    context: Any
) -> dict[str, Any]:
    """
    Log session start with metadata
    """
    session_id = input_data.get("session_id", "unknown")
    source = input_data.get("source", "unknown")
    
    logger.log_execution(
        session_id=session_id,
        hook_event="SessionStart",
        metadata={
            "source": source,
            "transcript_path": input_data.get("transcript_path"),
            "permission_mode": input_data.get("permission_mode")
        }
    )
    
    print(f"🚀 [SessionStart] New session: {session_id} (source: {source})")
    
    return {}

async def session_end_logger(
    input_data: dict[str, Any],
    tool_use_id: str | None,
    context: Any
) -> dict[str, Any]:
    """
    Log session end with summary
    """
    session_id = input_data.get("session_id", "unknown")
    reason = input_data.get("reason", "unknown")
    
    # Get session summary
    summary = logger.get_session_summary(session_id)
    
    logger.log_execution(
        session_id=session_id,
        hook_event="SessionEnd",
        metadata={
            "reason": reason,
            "summary": summary
        }
    )
    
    print(f"🏁 [SessionEnd] Session: {session_id}")
    print(f"   Total events: {summary['total_events']}")
    print(f"   Successful: {summary['successful']}")
    print(f"   Errors: {summary['errors']}")
    print(f"   Total duration: {summary['total_duration_ms']}ms")
    
    return {}

async def stop_logger(
    input_data: dict[str, Any],
    tool_use_id: str | None,
    context: Any
) -> dict[str, Any]:
    """
    Log when agent stops
    """
    session_id = input_data.get("session_id", "unknown")
    
    logger.log_execution(
        session_id=session_id,
        hook_event="Stop",
        metadata={
            "stop_hook_active": input_data.get("stop_hook_active", False)
        }
    )
    
    print(f"⏸️  [Stop] Agent stopped - Session: {session_id}")
    
    return {}
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/python#hook-types)

### Step 3: Register Hooks in Orchestrator

Update `src/orchestrator/sdlc_orchestrator.py`:

```python
from claude_agent_sdk import query, ClaudeAgentOptions, HookMatcher
from src.hooks.documentation_hooks import (
    pre_tool_use_logger,
    post_tool_use_logger,
    session_start_logger,
    session_end_logger,
    stop_logger
)

class SDLCOrchestrator:
    def __init__(self, project_path: str):
        self.project_path = project_path
        
        # Define hooks for all phases
        self.hooks = {
            'PreToolUse': [
                HookMatcher(hooks=[pre_tool_use_logger])
            ],
            'PostToolUse': [
                HookMatcher(hooks=[post_tool_use_logger])
            ],
            'SessionStart': [
                HookMatcher(hooks=[session_start_logger])
            ],
            'SessionEnd': [
                HookMatcher(hooks=[session_end_logger])
            ],
            'Stop': [
                HookMatcher(hooks=[stop_logger])
            ]
        }
    
    def _get_base_options(
        self,
        model: str,
        tools: list,
        use_code_execution: bool = False
    ) -> ClaudeAgentOptions:
        """Create options with hooks enabled"""
        betas = ["context-management-2025-06-27", "skills-2025-10-02"]
        
        if use_code_execution:
            betas.append("code-execution-2025-08-25")
            if "code_execution" not in tools:
                tools.append("code_execution")
        
        return ClaudeAgentOptions(
            cwd=self.project_path,
            setting_sources=["user", "project"],
            allowed_tools=tools,
            model=model,
            betas=betas,
            hooks=self.hooks  # Register hooks here
        )
```
[(2)](https://platform.claude.com/docs/en/agent-sdk/python#hook-types)

## Part 2: Live Dashboard Setup

### Step 4: Create Real-Time Dashboard with WebSockets

Create `src/dashboard/websocket_server.py`:

```python
import asyncio
import json
import sqlite3
from datetime import datetime
from typing import Set
from websockets.server import serve, WebSocketServerProtocol

class DashboardServer:
    """
    WebSocket server for real-time agent execution dashboard
    """
    
    def __init__(self, db_path: str = "logs/agent_execution.db"):
        self.db_path = db_path
        self.clients: Set[WebSocketServerProtocol] = set()
    
    async def register(self, websocket: WebSocketServerProtocol):
        """Register new dashboard client"""
        self.clients.add(websocket)
        print(f"📊 Dashboard client connected. Total clients: {len(self.clients)}")
        
        # Send initial data
        await self.send_initial_data(websocket)
    
    async def unregister(self, websocket: WebSocketServerProtocol):
        """Unregister dashboard client"""
        self.clients.discard(websocket)
        print(f"📊 Dashboard client disconnected. Total clients: {len(self.clients)}")
    
    async def send_initial_data(self, websocket: WebSocketServerProtocol):
        """Send current state to new client"""
        conn = sqlite3.connect(self.db_path)
        cursor = conn.cursor()
        
        # Get recent executions
        cursor.execute("""
            SELECT 
                timestamp, session_id, hook_event, tool_name,
                agent_name, phase, status, duration_ms
            FROM execution_log
            ORDER BY timestamp DESC
            LIMIT 50
        """)
        
        rows = cursor.fetchall()
        conn.close()
        
        data = {
            "type": "initial_data",
            "executions": [
                {
                    "timestamp": row[0],
                    "session_id": row[1],
                    "hook_event": row[2],
                    "tool_name": row[3],
                    "agent_name": row[4],
                    "phase": row[5],
                    "status": row[6],
                    "duration_ms": row[7]
                }
                for row in rows
            ]
        }
        
        await websocket.send(json.dumps(data))
    
    async def broadcast_execution(self, execution_data: dict):
        """Broadcast new execution to all connected clients"""
        if not self.clients:
            return
        
        message = json.dumps({
            "type": "new_execution",
            "data": execution_data
        })
        
        # Send to all clients
        websockets_to_remove = set()
        for websocket in self.clients:
            try:
                await websocket.send(message)
            except Exception as e:
                print(f"Error sending to client: {e}")        