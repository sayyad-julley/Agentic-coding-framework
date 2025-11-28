"""SprintMaster agent implementation."""

from __future__ import annotations

import asyncio
from claude_agent_sdk import ClaudeAgentOptions, query

from config.agent_config import PROJECT_ROOT, resolve_model_config


def _options() -> ClaudeAgentOptions:
    model = resolve_model_config("strategy", include_code_execution=True)
    return ClaudeAgentOptions(
        cwd=str(PROJECT_ROOT),
        setting_sources=["user", "project"],
        allowed_tools=model.allowed_tools,
        model=model.name,
        betas=model.beta_flags,
    )


async def run_sprintmaster_agent() -> None:
    prompt = """
    Create sprint plan for the authentication microservice by:
    1. Loading architecture plan from /memories/architecture_plan.xml
    2. Using code_execution_task_breakdown for task analysis
    3. Creating a Linear sprint using linear_sprint_planning
    4. Returning story points, dependencies, resource allocation, and risks
    """
    async for message in query(prompt=prompt, options=_options()):
        print(message)


if __name__ == "__main__":
    asyncio.run(run_sprintmaster_agent())

