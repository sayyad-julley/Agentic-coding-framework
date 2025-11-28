"""QualityGuard agent implementation."""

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


async def run_qualityguard_agent(review_type: str = "full") -> None:
    prompt = f"""
    Perform a {review_type} quality review:
    1. Review recent code changes for issues
    2. Generate and execute regression tests
    3. Run security scanning commands when available
    4. Store QA summary in memory
    """
    async for message in query(prompt=prompt, options=_options()):
        print(message)


if __name__ == "__main__":
    asyncio.run(run_qualityguard_agent())

