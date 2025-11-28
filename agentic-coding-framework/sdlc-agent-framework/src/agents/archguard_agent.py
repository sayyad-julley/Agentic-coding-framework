"""ArchGuard agent implementation."""

from __future__ import annotations

import asyncio
from claude_agent_sdk import ClaudeAgentOptions, query

from config.agent_config import PROJECT_ROOT, resolve_model_config


def _options() -> ClaudeAgentOptions:
    model = resolve_model_config("strategy")
    return ClaudeAgentOptions(
        cwd=str(PROJECT_ROOT),
        setting_sources=["user", "project"],
        allowed_tools=model.allowed_tools,
        model=model.name,
        betas=model.beta_flags,
    )


async def run_archguard_agent() -> None:
    prompt = """
    Design system architecture for the authentication microservice:
    1. Load PRD from /memories/prd.xml
    2. Use generate_architecture_plan to create architecture
    3. Query Backstage catalog via backstage_catalog_lookup
    4. Write ADR with write_adr
    5. Store architecture plan in /memories/architecture_plan.xml
    """
    async for message in query(prompt=prompt, options=_options()):
        print(message)


if __name__ == "__main__":
    asyncio.run(run_archguard_agent())

