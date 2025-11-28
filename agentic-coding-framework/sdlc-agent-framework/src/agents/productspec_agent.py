"""ProductSpec agent implementation."""

from __future__ import annotations

import asyncio
from typing import AsyncIterator, Optional

from claude_agent_sdk import ClaudeAgentOptions, query

from config.agent_config import PROJECT_ROOT, resolve_model_config


def _base_options() -> ClaudeAgentOptions:
    model = resolve_model_config("strategy")
    return ClaudeAgentOptions(
        cwd=str(PROJECT_ROOT),
        setting_sources=["user", "project"],
        allowed_tools=model.allowed_tools,
        model=model.name,
        betas=model.beta_flags,
    )


async def run_productspec_agent(requirements: str) -> AsyncIterator[str]:
    """Run the ProductSpec agent to create a PRD."""
    prompt = f"""
    Analyze the following requirements and produce a PRD stored at /memories/prd.xml.

    Requirements:
    {requirements}

    Steps:
    1. Use mintlify_search_docs skill for research.
    2. Run competitor_analysis to gather comparables.
    3. Create a Linear epic via linear_create_epic.
    4. Store the resulting PRD in memory for downstream agents.
    """
    async for message in query(prompt=prompt, options=_base_options()):
        yield message


if __name__ == "__main__":
    async def _main():
        async for event in run_productspec_agent("Build authentication microservice with JWT"):
            print(event)

    asyncio.run(_main())

