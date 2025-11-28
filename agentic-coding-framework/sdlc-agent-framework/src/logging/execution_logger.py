"""
SQLite-backed execution logger for the SDLC agent framework.

Creates three tables:
    - execution_log: granular hook events and tool uses
    - tool_usage: aggregated stats per tool
    - agent_performance: coarse agent-level metrics
"""

from __future__ import annotations

import json
import sqlite3
from dataclasses import dataclass
from datetime import datetime
from pathlib import Path
from typing import Any, Dict, Optional


@dataclass(frozen=True)
class ExecutionEvent:
    """Convenience dataclass representing a single execution log row."""

    timestamp: str
    session_id: str
    hook_event: str
    status: str
    duration_ms: Optional[int] = None


class ExecutionLogger:
    """Centralized execution logger for all agent activities."""

    def __init__(self, db_path: str = "logs/agent_execution.db"):
        self.db_path = Path(db_path)
        self.db_path.parent.mkdir(parents=True, exist_ok=True)
        self._init_database()

    def _connect(self) -> sqlite3.Connection:
        return sqlite3.connect(self.db_path)

    def _init_database(self) -> None:
        """Create tables if they do not exist."""
        with self._connect() as conn:
            cursor = conn.cursor()
            cursor.execute(
                """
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
            """
            )
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS tool_usage (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    timestamp TEXT NOT NULL,
                    session_id TEXT NOT NULL,
                    tool_name TEXT NOT NULL,
                    success_count INTEGER DEFAULT 0,
                    failure_count INTEGER DEFAULT 0,
                    total_duration_ms INTEGER DEFAULT 0
                )
            """
            )
            cursor.execute(
                """
                CREATE TABLE IF NOT EXISTS agent_performance (
                    id INTEGER PRIMARY KEY AUTOINCREMENT,
                    timestamp TEXT NOT NULL,
                    session_id TEXT NOT NULL,
                    agent_name TEXT NOT NULL,
                    phase TEXT NOT NULL,
                    total_turns INTEGER DEFAULT 0,
                    total_tokens INTEGER DEFAULT 0,
                    total_cost_usd REAL DEFAULT 0.0,
                    success INTEGER DEFAULT 1
                )
            """
            )
            conn.commit()

    def log_execution(
        self,
        *,
        session_id: str,
        hook_event: str,
        tool_name: Optional[str] = None,
        agent_name: Optional[str] = None,
        phase: Optional[str] = None,
        status: str = "success",
        duration_ms: Optional[int] = None,
        input_data: Optional[Dict[str, Any]] = None,
        output_data: Optional[Dict[str, Any]] = None,
        error_message: Optional[str] = None,
        metadata: Optional[Dict[str, Any]] = None,
    ) -> None:
        """Insert a single execution log entry."""
        payload = (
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
            json.dumps(metadata) if metadata else None,
        )
        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO execution_log (
                    timestamp, session_id, hook_event, tool_name, agent_name,
                    phase, status, duration_ms, input_data, output_data,
                    error_message, metadata
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
            """,
                payload,
            )
            conn.commit()

    def update_tool_usage(
        self,
        *,
        session_id: str,
        tool_name: str,
        success: bool,
        duration_ms: int = 0,
    ) -> None:
        """Update aggregated tool statistics."""
        with self._connect() as conn:
            cursor = conn.cursor()
            cursor.execute(
                """
                SELECT id, success_count, failure_count, total_duration_ms
                FROM tool_usage
                WHERE session_id = ? AND tool_name = ?
            """,
                (session_id, tool_name),
            )
            row = cursor.fetchone()
            if row:
                success_count = row[1] + (1 if success else 0)
                failure_count = row[2] + (0 if success else 1)
                total_duration_ms = row[3] + duration_ms
                cursor.execute(
                    """
                    UPDATE tool_usage
                    SET success_count = ?, failure_count = ?, total_duration_ms = ?
                    WHERE id = ?
                """,
                    (success_count, failure_count, total_duration_ms, row[0]),
                )
            else:
                cursor.execute(
                    """
                    INSERT INTO tool_usage (
                        timestamp, session_id, tool_name,
                        success_count, failure_count, total_duration_ms
                    ) VALUES (?, ?, ?, ?, ?, ?)
                """,
                    (
                        datetime.utcnow().isoformat(),
                        session_id,
                        tool_name,
                        1 if success else 0,
                        0 if success else 1,
                        duration_ms,
                    ),
                )
            conn.commit()

    def log_agent_performance(
        self,
        *,
        session_id: str,
        agent_name: str,
        phase: str,
        total_turns: int,
        total_tokens: int,
        total_cost_usd: float,
        success: bool = True,
    ) -> None:
        """Persist a coarse agent-level metric snapshot."""
        with self._connect() as conn:
            conn.execute(
                """
                INSERT INTO agent_performance (
                    timestamp, session_id, agent_name, phase,
                    total_turns, total_tokens, total_cost_usd, success
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?)
            """,
                (
                    datetime.utcnow().isoformat(),
                    session_id,
                    agent_name,
                    phase,
                    total_turns,
                    total_tokens,
                    total_cost_usd,
                    1 if success else 0,
                ),
            )
            conn.commit()

    def get_session_summary(self, session_id: str) -> Dict[str, Any]:
        """Return aggregate stats for a session."""
        with self._connect() as conn:
            cursor = conn.cursor()
            cursor.execute(
                """
                SELECT
                    COUNT(*) AS total_events,
                    COUNT(CASE WHEN status = 'success' THEN 1 END) AS successful,
                    COUNT(CASE WHEN status = 'error' THEN 1 END) AS errors,
                    AVG(duration_ms) AS avg_duration,
                    SUM(duration_ms) AS total_duration
                FROM execution_log
                WHERE session_id = ?
            """,
                (session_id,),
            )
            total_events, successful, errors, avg_duration, total_duration = cursor.fetchone()
        return {
            "total_events": total_events or 0,
            "successful": successful or 0,
            "errors": errors or 0,
            "avg_duration_ms": int(avg_duration or 0),
            "total_duration_ms": int(total_duration or 0),
        }


__all__ = [
    "ExecutionLogger",
    "ExecutionEvent",
]

