#!/usr/bin/env python3
# /// script
# dependencies = [
#   "typer",
#   "rich",
#   "PyGithub",
# ]
# ///
"""
Manage GitHub PR review drafts.

Usage:
    uv run drafts.py list owner/repo#123
    uv run drafts.py add owner/repo#123 --path src/foo.py --line 42 --body "Comment"
    uv run drafts.py edit owner/repo#123 --comment-id 12345 --body "Updated"
    uv run drafts.py delete owner/repo#123 --comment-id 12345
    uv run drafts.py submit owner/repo#123 --verdict approve --body "LGTM"
    uv run drafts.py discard owner/repo#123
"""

from __future__ import annotations

import os
import subprocess
from dataclasses import dataclass
from enum import Enum
from typing import Annotated

import typer
from github import Auth, Github
from github.PullRequest import PullRequest
from github.PullRequestReview import PullRequestReview
from rich.console import Console
from rich.table import Table

app = typer.Typer(help="Manage GitHub PR review drafts")
console = Console()


class Verdict(str, Enum):
    approve = "APPROVE"
    request_changes = "REQUEST_CHANGES"
    comment = "COMMENT"


@dataclass(frozen=True)
class PRRef:
    owner: str
    repo: str
    number: int

    @classmethod
    def parse(cls, ref: str) -> "PRRef":
        """Parse owner/repo#123 into components."""
        if "#" not in ref or "/" not in ref:
            raise typer.BadParameter(
                f"Invalid PR reference: {ref} (expected owner/repo#N)"
            )
        repo_part, number = ref.split("#")
        owner, repo = repo_part.split("/")
        return cls(owner=owner, repo=repo, number=int(number))

    @property
    def full_repo(self) -> str:
        return f"{self.owner}/{self.repo}"


def get_github_token() -> str:
    """Get GitHub token from gh CLI or environment."""
    token = os.environ.get("GITHUB_TOKEN")
    if token:
        return token
    result = subprocess.run(
        ["gh", "auth", "token"], capture_output=True, text=True, check=True
    )
    return result.stdout.strip()


def get_client() -> Github:
    """Get authenticated GitHub client."""
    return Github(auth=Auth.Token(get_github_token()))


def get_pr(gh: Github, pr_ref: PRRef) -> PullRequest:
    """Get the pull request object."""
    repo = gh.get_repo(pr_ref.full_repo)
    return repo.get_pull(pr_ref.number)


def get_pending_review(pr: PullRequest) -> PullRequestReview | None:
    """Get pending review for current user, if any."""
    for review in pr.get_reviews():
        if review.state == "PENDING":
            return review
    return None


def graphql(gh: Github, query: str, variables: dict) -> dict:
    """Execute a GraphQL query via PyGithub's requester."""
    _, data = gh._Github__requester.requestJsonAndCheck(
        "POST",
        "https://api.github.com/graphql",
        input={"query": query, "variables": variables},
    )
    return data


def get_review_comments(gh: Github, pr_ref: PRRef, review_id: int) -> list[dict]:
    """Get comments for a specific review."""
    _, data = gh._Github__requester.requestJsonAndCheck(
        "GET",
        f"/repos/{pr_ref.full_repo}/pulls/{pr_ref.number}/reviews/{review_id}/comments",
    )
    return data if data else []


@app.command(name="list")
def list_(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
) -> None:
    """List pending review comments."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    pr = get_pr(gh, ref)

    pending = get_pending_review(pr)
    if not pending:
        console.print(f"[dim]No pending review for {pr_ref}[/dim]")
        return

    console.print(f"\n[bold]Pending Review[/bold] (ID: {pending.id})")

    comments = get_review_comments(gh, ref, pending.id)

    if not comments:
        console.print("[dim]No draft comments yet[/dim]")
        return

    table = Table(show_header=True, header_style="bold")
    table.add_column("ID", style="dim")
    table.add_column("Path")
    table.add_column("Line", justify="right")
    table.add_column("Body", max_width=50)

    for c in comments:
        body_preview = c["body"][:47] + "..." if len(c["body"]) > 50 else c["body"]
        table.add_row(
            str(c["id"]),
            c["path"],
            str(c.get("original_line") or c.get("line") or c.get("position") or "?"),
            body_preview.replace("\n", " "),
        )

    console.print(table)
    console.print(f"\n[dim]{len(comments)} draft comment(s)[/dim]")


@app.command()
def add(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
    path: Annotated[str, typer.Option("--path", "-p", help="File path in diff")],
    line: Annotated[int, typer.Option("--line", "-l", help="Line number in new file")],
    body: Annotated[str, typer.Option("--body", "-b", help="Comment body")],
    side: Annotated[str, typer.Option("--side", "-s", help="Side of diff (LEFT/RIGHT)")] = "RIGHT",
) -> None:
    """Add a draft comment to the pending review."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    pr = get_pr(gh, ref)

    pending = get_pending_review(pr)
    if pending:
        # Add to existing pending review via GraphQL
        mutation = """
        mutation($reviewId: ID!, $path: String!, $line: Int!, $side: DiffSide!, $body: String!) {
          addPullRequestReviewThread(input: {
            pullRequestReviewId: $reviewId
            path: $path
            line: $line
            side: $side
            body: $body
          }) {
            thread { id }
          }
        }
        """
        graphql(gh, mutation, {
            "reviewId": pending.raw_data["node_id"],
            "path": path,
            "line": line,
            "side": side,
            "body": body,
        })
    else:
        # Create new pending review with this comment
        commit = pr.get_commits()[pr.commits - 1]
        pr.create_review(
            commit=commit,
            comments=[{"path": path, "line": line, "body": body, "side": side}],
        )

    console.print(f"[green]OK[/green] Added comment at {path}:{line}")


@app.command()
def edit(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
    comment_id: Annotated[int, typer.Option("--comment-id", "-c", help="Comment ID to edit")],
    body: Annotated[str, typer.Option("--body", "-b", help="New comment body")],
) -> None:
    """Update an existing draft comment."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    repo = gh.get_repo(ref.full_repo)

    comment = repo.get_pull(ref.number).get_review_comment(comment_id)
    comment.edit(body=body)

    console.print(f"[green]OK[/green] Updated comment {comment_id}")


@app.command()
def delete(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
    comment_id: Annotated[int, typer.Option("--comment-id", "-c", help="Comment ID to delete")],
) -> None:
    """Delete a draft comment."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    repo = gh.get_repo(ref.full_repo)

    comment = repo.get_pull(ref.number).get_review_comment(comment_id)
    comment.delete()

    console.print(f"[green]OK[/green] Deleted comment {comment_id}")


@app.command()
def submit(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
    verdict: Annotated[Verdict, typer.Option("--verdict", "-v", help="Review verdict")],
    body: Annotated[str, typer.Option("--body", "-b", help="Review summary")] = "",
) -> None:
    """Submit the pending review with a verdict."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    pr = get_pr(gh, ref)

    pending = get_pending_review(pr)
    if not pending:
        console.print(f"[yellow]Warning:[/yellow] No pending review for {pr_ref}")
        commit = pr.get_commits()[pr.commits - 1]
        pr.create_review(commit=commit, body=body, event=verdict.value)
    else:
        pending.submit(body=body, event=verdict.value)

    console.print(f"[green]OK[/green] Submitted review ({verdict.name})")


@app.command()
def discard(
    pr_ref: Annotated[str, typer.Argument(help="PR reference (owner/repo#N)")],
) -> None:
    """Discard the pending review (delete without submitting)."""
    ref = PRRef.parse(pr_ref)
    gh = get_client()
    pr = get_pr(gh, ref)

    pending = get_pending_review(pr)
    if not pending:
        console.print(f"[dim]No pending review to discard for {pr_ref}[/dim]")
        return

    pending.delete()
    console.print(f"[green]OK[/green] Discarded pending review {pending.id}")


if __name__ == "__main__":
    app()
