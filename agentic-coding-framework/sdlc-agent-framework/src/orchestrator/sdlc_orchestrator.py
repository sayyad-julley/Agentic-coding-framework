"""SDLC orchestrator coordinating all agents with shared hooks."""

from __future__ import annotations

from typing import Dict, Iterable, List

from claude_agent_sdk import ClaudeAgentOptions, HookMatcher

from config.agent_config import PROJECT_ROOT, resolve_model_config
from src.hooks import documentation_hooks


class SDLCOrchestrator:
    """Creates agent option objects with hooks enabled."""

    def __init__(self, project_path: str | None = None) -> None:
        self.project_path = project_path or str(PROJECT_ROOT)
        self.hooks: Dict[str, List[HookMatcher]] = {
            "PreToolUse": [HookMatcher(hooks=[documentation_hooks.pre_tool_use_logger])],
            "PostToolUse": [HookMatcher(hooks=[documentation_hooks.post_tool_use_logger])],
            "SessionStart": [HookMatcher(hooks=[documentation_hooks.session_start_logger])],
            "SessionEnd": [HookMatcher(hooks=[documentation_hooks.session_end_logger])],
            "Stop": [HookMatcher(hooks=[documentation_hooks.stop_logger])],
        }

    def _base_options(
        self,
        model_key: str,
        tools: Iterable[str],
        include_code_execution: bool = False,
    ) -> ClaudeAgentOptions:
        model = resolve_model_config(model_key, include_code_execution=include_code_execution)
        allowed_tools = list(dict.fromkeys([*tools, *model.allowed_tools]))
        return ClaudeAgentOptions(
            cwd=self.project_path,
            setting_sources=["user", "project"],
            allowed_tools=allowed_tools,
            model=model.name,
            betas=model.beta_flags,
            hooks=self.hooks,
        )

    def strategy_options(self) -> ClaudeAgentOptions:
        return self._base_options("strategy", tools=["Skill", "Read", "Write", "Bash", "memory"])

    def strategy_with_code_execution(self) -> ClaudeAgentOptions:
        return self._base_options(
            "strategy",
            tools=["Skill", "Read", "Write", "Bash", "memory", "code_execution"],
            include_code_execution=True,
        )

    def build_options(self) -> ClaudeAgentOptions:
        return self._base_options(
            "build",
            tools=["Skill", "Read", "Write", "Bash", "memory", "code_execution"],
            include_code_execution=True,
        )


__all__ = ["SDLCOrchestrator"]

