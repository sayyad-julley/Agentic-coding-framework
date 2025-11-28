"""CodeCraft agent with specialized prompts."""

from __future__ import annotations

import asyncio
from claude_agent_sdk import ClaudeAgentOptions, query

from config.agent_config import PROJECT_ROOT, resolve_model_config


def _options() -> ClaudeAgentOptions:
    model = resolve_model_config("build", include_code_execution=True)
    return ClaudeAgentOptions(
        cwd=str(PROJECT_ROOT),
        setting_sources=["user", "project"],
        allowed_tools=model.allowed_tools,
        model=model.name,
        betas=model.beta_flags,
        context_management={
            "edits": [
                {
                    "type": "clear_tool_uses_20250919",
                    "trigger": {"type": "input_tokens", "value": 50_000},
                    "exclude_tools": ["memory"],
                }
            ]
        },
    )


PROMPTS = {
    "frontend": """
    Develop frontend components for authentication:
    1. Load architecture plan from memory
    2. Use scaffold_shadcn_component for UI
    3. Implement NextJS pages with Tailwind styling
    4. Verify changes with code_execution_verify_change
    """,
    "backend": """
    Develop backend services for authentication microservice:
    - Load architecture plan
    - Implement Spring Boot services, JWT handling, and rate limiting
    - Verify logic in memory via memory_verify_logic
    """,
    "data": """
    Implement data layer:
    - Load architecture plan
    - Create PostgreSQL schemas and Flyway migrations
    - Configure Debezium CDC and ClickHouse views
    """,
}


async def run_codecraft_agent(task_type: str) -> None:
    prompt = PROMPTS[task_type]
    async for message in query(prompt=prompt, options=_options()):
        print(message)


if __name__ == "__main__":
    asyncio.run(run_codecraft_agent("backend"))

