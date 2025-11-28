"""
Hook implementations for documenting agent activity.

Each hook logs to the central ExecutionLogger and prints concise console output so
that long-running agent sessions can be monitored in real-time.
"""

from __future__ import annotations

import time
from typing import Any, Dict, Optional

from src.logging.execution_logger import ExecutionLogger

logger = ExecutionLogger()
_execution_timings: Dict[str, float] = {}


async def pre_tool_use_logger(
    input_data: Dict[str, Any],
    tool_use_id: Optional[str],
    context: Any,
) -> Dict[str, Any]:
    """Log all tool uses before execution."""
    session_id = input_data.get("session_id", "unknown")
    tool_name = input_data.get("tool_name", "unknown")
    _execution_timings[tool_use_id or ""] = time.time()

    logger.log_execution(
        session_id=session_id,
        hook_event="PreToolUse",
        tool_name=tool_name,
        input_data=input_data.get("tool_input"),
        metadata={
            "tool_use_id": tool_use_id,
            "permission_mode": input_data.get("permission_mode"),
            "cwd": input_data.get("cwd"),
        },
    )
    print(f"🔧 [PreToolUse] {tool_name} - Session: {session_id}")
    return {}


async def post_tool_use_logger(
    input_data: Dict[str, Any],
    tool_use_id: Optional[str],
    context: Any,
) -> Dict[str, Any]:
    """Log tool execution results."""
    session_id = input_data.get("session_id", "unknown")
    tool_name = input_data.get("tool_name", "unknown")
    tool_response = input_data.get("tool_response", {})

    start = _execution_timings.pop(tool_use_id or "", None)
    duration_ms = int((time.time() - start) * 1000) if start else None
    success = tool_response.get("success", True)

    logger.log_execution(
        session_id=session_id,
        hook_event="PostToolUse",
        tool_name=tool_name,
        status="success" if success else "error",
        duration_ms=duration_ms,
        input_data=input_data.get("tool_input"),
        output_data=tool_response,
        error_message=tool_response.get("error"),
        metadata={"tool_use_id": tool_use_id},
    )
    logger.update_tool_usage(
        session_id=session_id,
        tool_name=tool_name,
        success=success,
        duration_ms=duration_ms or 0,
    )

    status_emoji = "✅" if success else "❌"
    print(f"{status_emoji} [PostToolUse] {tool_name} - {duration_ms or 0}ms - Session: {session_id}")
    return {}


async def session_start_logger(
    input_data: Dict[str, Any],
    tool_use_id: Optional[str],
    context: Any,
) -> Dict[str, Any]:
    """Log session start metadata."""
    session_id = input_data.get("session_id", "unknown")
    logger.log_execution(
        session_id=session_id,
        hook_event="SessionStart",
        metadata={
            "source": input_data.get("source"),
            "transcript_path": input_data.get("transcript_path"),
            "permission_mode": input_data.get("permission_mode"),
        },
    )
    print(f"🚀 [SessionStart] {session_id}")
    return {}


async def session_end_logger(
    input_data: Dict[str, Any],
    tool_use_id: Optional[str],
    context: Any,
) -> Dict[str, Any]:
    """Log summary at session end."""
    session_id = input_data.get("session_id", "unknown")
    summary = logger.get_session_summary(session_id)
    logger.log_execution(
        session_id=session_id,
        hook_event="SessionEnd",
        metadata={
            "reason": input_data.get("reason"),
            "summary": summary,
        },
    )
    print(f"🏁 [SessionEnd] {session_id} -> {summary}")
    return {}


async def stop_logger(
    input_data: Dict[str, Any],
    tool_use_id: Optional[str],
    context: Any,
) -> Dict[str, Any]:
    """Log when an agent stops."""
    session_id = input_data.get("session_id", "unknown")
    logger.log_execution(
        session_id=session_id,
        hook_event="Stop",
        metadata={"stop_hook_active": input_data.get("stop_hook_active", False)},
    )
    print(f"⏸️  [Stop] Session: {session_id}")
    return {}


__all__ = [
    "pre_tool_use_logger",
    "post_tool_use_logger",
    "session_start_logger",
    "session_end_logger",
    "stop_logger",
]

