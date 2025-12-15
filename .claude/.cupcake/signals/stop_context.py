#!/usr/bin/env -S uv run
# /// script
# requires-python = ">=3.13"
# ///

from __future__ import annotations

import json
import sys
from pathlib import Path


def parse_transcript(transcript_path: str, max_lines: int = 100) -> dict:
    path = Path(transcript_path)
    if not path.exists():
        return {"error": "transcript not found"}

    tool_uses: list[dict] = []
    todo_writes: list[list] = []
    skill_invocations: list[str] = []
    task_invocations: list[dict] = []
    exit_plan_mode = False

    try:
        lines = path.read_text().strip().split("\n")
        for line in lines[-max_lines:]:
            if not line.strip():
                continue
            try:
                entry = json.loads(line)
            except json.JSONDecodeError:
                continue

            if entry.get("type") == "assistant":
                msg = entry.get("message", {})
                content = msg.get("content", [])
                if isinstance(content, list):
                    for block in content:
                        if isinstance(block, dict) and block.get("type") == "tool_use":
                            tool_name = block.get("name", "")
                            tool_input = block.get("input", {})
                            tool_uses.append({
                                "tool_name": tool_name,
                                "input": tool_input,
                            })

                            if tool_name == "ExitPlanMode":
                                exit_plan_mode = True
                            if tool_name == "TodoWrite":
                                todo_writes.append(tool_input.get("todos", []))
                            if tool_name == "Skill":
                                skill = tool_input.get("skill", "")
                                if skill:
                                    skill_invocations.append(skill)
                            if tool_name == "Task":
                                task_invocations.append({
                                    "subagent_type": tool_input.get("subagent_type", ""),
                                    "description": tool_input.get("description", ""),
                                })
    except Exception as e:
        return {"error": str(e)}

    any_completed = False
    all_completed = False
    if todo_writes:
        latest_todos = todo_writes[-1]
        if latest_todos:
            completed_count = sum(
                1 for t in latest_todos
                if isinstance(t, dict) and t.get("status") == "completed"
            )
            any_completed = completed_count > 0
            all_completed = completed_count == len(latest_todos)

    return {
        "tool_names": list({t["tool_name"] for t in tool_uses}),
        "exit_plan_mode": exit_plan_mode,
        "invoked_skills": list(set(skill_invocations)),
        "task_invocations": task_invocations,
        "todo_state": {
            "any_completed": any_completed,
            "all_completed": all_completed,
        },
    }


def main() -> None:
    try:
        raw = sys.stdin.read()
        event = json.loads(raw)
        transcript_path = event.get("transcript_path", "")

        if not transcript_path:
            result = {"error": "no transcript_path in event"}
        else:
            result = parse_transcript(transcript_path)

        print(json.dumps(result))
    except Exception as e:
        print(json.dumps({"error": str(e)}))


if __name__ == "__main__":
    main()
