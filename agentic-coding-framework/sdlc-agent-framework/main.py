"""Entry point for running SDLC agents or the dashboard server."""

from __future__ import annotations

import argparse
import asyncio

from src.agents import (
    run_archguard_agent,
    run_codecraft_agent,
    run_productspec_agent,
    run_qualityguard_agent,
    run_sprintmaster_agent,
)
from src.dashboard.websocket_server import DashboardServer

AGENTS = {
    "productspec": run_productspec_agent,
    "archguard": run_archguard_agent,
    "sprintmaster": run_sprintmaster_agent,
    "codecraft": run_codecraft_agent,
    "qualityguard": run_qualityguard_agent,
}


async def run_agent(name: str, *, task_type: str | None = None, requirements: str | None = None) -> None:
    if name not in AGENTS:
        raise SystemExit(f"Unknown agent '{name}'. Available: {', '.join(AGENTS)}")
    agent_fn = AGENTS[name]
    if name == "productspec":
        async for chunk in agent_fn(requirements or "Default requirements placeholder"):
            print(chunk)
    elif name == "codecraft":
        await agent_fn(task_type or "backend")
    else:
        await agent_fn()


async def run_dashboard(host: str, port: int) -> None:
    server = DashboardServer()
    await server.run(host=host, port=port)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="SDLC Agentic Framework CLI")
    sub = parser.add_subparsers(dest="command", required=True)

    agent_cmd = sub.add_parser("agent", help="Run a specific agent")
    agent_cmd.add_argument("name", choices=AGENTS.keys())
    agent_cmd.add_argument("--task-type", help="Specialized task type (for CodeCraft)")
    agent_cmd.add_argument("--requirements", help="Requirement text for ProductSpec agent")

    dash_cmd = sub.add_parser("dashboard", help="Start dashboard WebSocket server")
    dash_cmd.add_argument("--host", default="0.0.0.0")
    dash_cmd.add_argument("--port", type=int, default=8765)

    return parser.parse_args()


def main() -> None:
    args = parse_args()
    if args.command == "agent":
        asyncio.run(
            run_agent(
                args.name,
                task_type=getattr(args, "task_type", None),
                requirements=getattr(args, "requirements", None),
            )
        )
    elif args.command == "dashboard":
        asyncio.run(run_dashboard(args.host, args.port))


if __name__ == "__main__":
    main()

