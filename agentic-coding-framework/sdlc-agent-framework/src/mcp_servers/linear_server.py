"""
Minimal MCP server wrapper for Linear GraphQL operations.

Provides helper methods for:
    - creating epics
    - creating issues
    - planning sprints
    - updating issue status
"""

from __future__ import annotations

import asyncio
from typing import Any, Dict, Optional

import aiohttp


class LinearMCPServer:
    """Async GraphQL client for Linear operations used by the SDLC agents."""

    def __init__(
        self,
        *,
        api_key: str,
        team_id: str,
        endpoint: str = "https://api.linear.app/graphql",
    ) -> None:
        self.api_key = api_key
        self.team_id = team_id
        self.endpoint = endpoint

    async def _execute(self, query: str, variables: Dict[str, Any]) -> Dict[str, Any]:
        headers = {
            "Authorization": self.api_key,
            "Content-Type": "application/json",
        }
        async with aiohttp.ClientSession(headers=headers) as session:
            async with session.post(self.endpoint, json={"query": query, "variables": variables}) as resp:
                resp.raise_for_status()
                data = await resp.json()
                if "errors" in data:
                    raise RuntimeError(f"Linear API error: {data['errors']}")
                return data["data"]

    async def create_epic(self, title: str, description: str) -> Dict[str, Any]:
        mutation = """
        mutation CreateEpic($title: String!, $description: String!, $teamId: String!) {
          issueCreate(input: {
            title: $title,
            description: $description,
            teamId: $teamId
          }) {
            issue { id identifier url }
          }
        }
        """
        return await self._execute(
            mutation,
            {"title": title, "description": description, "teamId": self.team_id},
        )

    async def create_issue(
        self,
        title: str,
        description: str,
        *,
        parent_id: Optional[str] = None,
        estimate: Optional[int] = None,
    ) -> Dict[str, Any]:
        mutation = """
        mutation CreateIssue($input: IssueCreateInput!) {
          issueCreate(input: $input) {
            issue { id identifier url }
          }
        }
        """
        input_payload: Dict[str, Any] = {
            "teamId": self.team_id,
            "title": title,
            "description": description,
        }
        if parent_id:
            input_payload["parentId"] = parent_id
        if estimate is not None:
            input_payload["estimate"] = estimate
        return await self._execute(mutation, {"input": input_payload})

    async def plan_sprint(self, name: str, start_date: str, end_date: str) -> Dict[str, Any]:
        mutation = """
        mutation CreateSprint($name: String!, $startDate: TimelessDate!, $endDate: TimelessDate!, $teamId: String!) {
          cycleCreate(input: {
            name: $name,
            startsAt: $startDate,
            endsAt: $endDate,
            teamId: $teamId
          }) {
            cycle { id name startsAt endsAt }
          }
        }
        """
        variables = {
            "name": name,
            "startDate": start_date,
            "endDate": end_date,
            "teamId": self.team_id,
        }
        return await self._execute(mutation, variables)

    async def update_issue_status(self, issue_id: str, state_id: str) -> Dict[str, Any]:
        mutation = """
        mutation UpdateIssue($issueId: String!, $stateId: String!) {
          issueUpdate(id: $issueId, input: { stateId: $stateId }) {
            issue { id identifier state { name } }
          }
        }
        """
        return await self._execute(mutation, {"issueId": issue_id, "stateId": state_id})


async def example_usage() -> None:
    """Simple smoke-test helper (not executed automatically)."""
    client = LinearMCPServer(api_key="dummy", team_id="team123")
    try:
        await client.create_epic("Example", "Demo epic")
    except Exception:
        # Ignore failures during local smoke testing when real credentials are missing.
        pass


if __name__ == "__main__":
    asyncio.run(example_usage())

