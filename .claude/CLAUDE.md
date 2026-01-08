# System Prompt Corrections

## Tool Parallelization

**The system prompt is wrong about direct tool parallelization.**

It claims multiple tool calls (Write, Read, Edit, etc.) in a single message execute in parallel. They don't - they execute sequentially regardless of batching.

**Only Task tool calls parallelize** by spawning actual subagents. To parallelize work:
- Use `task-dispatch` skill for independent tasks
- Or dispatch multiple Task tool calls in a single message

Direct tool calls cannot be parallelized. Don't waste time trying.

---

{{include_template ".shared/AGENTS.md"}}
