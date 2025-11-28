"""WebSocket dashboard server for real-time execution monitoring."""

from __future__ import annotations

import asyncio
import json
import sqlite3
from typing import Dict, Set

from websockets.server import WebSocketServerProtocol, serve

from src.logging.execution_logger import ExecutionLogger


class DashboardServer:
    """Broadcasts execution events to connected WebSocket clients."""

    def __init__(self, db_path: str = "logs/agent_execution.db") -> None:
        self.db_path = db_path
        self.clients: Set[WebSocketServerProtocol] = set()
        self.logger = ExecutionLogger(db_path=db_path)

    async def register(self, websocket: WebSocketServerProtocol) -> None:
        self.clients.add(websocket)
        print(f"📊 Client connected: {len(self.clients)} total")
        await self._send_initial_data(websocket)

    async def unregister(self, websocket: WebSocketServerProtocol) -> None:
        self.clients.discard(websocket)
        print(f"📊 Client disconnected: {len(self.clients)} total")

    async def _send_initial_data(self, websocket: WebSocketServerProtocol) -> None:
        with sqlite3.connect(self.db_path) as conn:
            cursor = conn.cursor()
            cursor.execute(
                """
                SELECT timestamp, session_id, hook_event, tool_name,
                       agent_name, phase, status, duration_ms
                FROM execution_log
                ORDER BY timestamp DESC
                LIMIT 50
                """
            )
            rows = cursor.fetchall()
        payload = {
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
                    "duration_ms": row[7],
                }
                for row in rows
            ],
        }
        await websocket.send(json.dumps(payload))

    async def broadcast_execution(self, execution_data: Dict[str, str]) -> None:
        if not self.clients:
            return
        message = json.dumps({"type": "new_execution", "data": execution_data})
        for websocket in set(self.clients):
            try:
                await websocket.send(message)
            except Exception as exc:  # pragma: no cover - defensive logging
                print(f"Error sending to client: {exc}")
                await self.unregister(websocket)

    async def handler(self, websocket: WebSocketServerProtocol) -> None:
        await self.register(websocket)
        try:
            async for _ in websocket:
                # Dashboard is push-only; ignore incoming data.
                pass
        finally:
            await self.unregister(websocket)

    async def run(self, host: str = "0.0.0.0", port: int = 8765) -> None:
        async with serve(self.handler, host, port):
            print(f"Dashboard server running on ws://{host}:{port}")
            await asyncio.Future()  # run forever


async def main() -> None:
    server = DashboardServer()
    await server.run()


if __name__ == "__main__":
    asyncio.run(main())

