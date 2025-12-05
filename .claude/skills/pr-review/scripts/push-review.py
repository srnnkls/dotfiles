#!/usr/bin/env python3
# /// script
# dependencies = [
#   "typer",
#   "rich",
#   "pyyaml",
# ]
# ///
"""
Push PR review from YAML artifact to GitHub.

Usage:
    uv run push-review.py reviews/owner-repo-123.yaml
    uv run push-review.py reviews/owner-repo-123.yaml --dry-run
    uv run push-review.py reviews/owner-repo-123.yaml --only-summary
    uv run push-review.py reviews/owner-repo-123.yaml --filter-severity high
"""

from __future__ import annotations

import subprocess
import sys
from dataclasses import dataclass
from pathlib import Path
from typing import Literal

import typer
import yaml
from rich.console import Console
from rich.panel import Panel
from rich.syntax import Syntax
from rich.table import Table

app = typer.Typer(help="Push PR review from YAML artifact to GitHub")
console = Console()

Severity = Literal["critical", "high", "medium"]
SEVERITY_ORDER: dict[Severity, int] = {"critical": 3, "high": 2, "medium": 1}


@dataclass(frozen=True, kw_only=True)
class ReviewPusher:
    review_file: Path
    dry_run: bool
    only_summary: bool
    filter_severity: Severity | None

    def load_review(self) -> dict:
        """Load and validate YAML review artifact."""
        content = self.review_file.read_text()
        data = yaml.safe_load(content)

        # Validate required fields
        if "review" not in data:
            raise ValueError("Missing 'review' section in YAML")
        if "summary" not in data:
            raise ValueError("Missing 'summary' section in YAML")
        if "pr" not in data["review"]:
            raise ValueError("Missing 'review.pr' field in YAML")
        if "commit_id" not in data["review"]:
            raise ValueError("Missing 'review.commit_id' field in YAML")

        return data

    def parse_pr_ref(self, pr_ref: str) -> tuple[str, str, str]:
        """Parse owner/repo#123 into components."""
        if "#" not in pr_ref or "/" not in pr_ref:
            raise ValueError(
                f"Invalid PR reference format: {pr_ref} (expected owner/repo#N)"
            )
        repo_part, pr_num = pr_ref.split("#")
        owner, repo = repo_part.split("/")
        return owner, repo, pr_num

    def should_include_comment(self, comment: dict) -> bool:
        """Check if comment should be included based on severity filter."""
        if self.filter_severity is None:
            return True
        comment_severity = comment.get("severity", "medium")
        return SEVERITY_ORDER.get(comment_severity, 0) >= SEVERITY_ORDER.get(
            self.filter_severity, 0
        )

    def format_gh_command(self, cmd: list[str]) -> str:
        """Format gh command for display."""
        # Truncate long arguments for readability
        formatted = []
        for arg in cmd:
            if len(arg) > 100:
                formatted.append(f"{arg[:50]}...[truncated]")
            else:
                formatted.append(arg)
        return " ".join(formatted)

    def post_review_summary(self, review: dict) -> None:
        """Post the main review with verdict."""
        owner, repo, pr_num = self.parse_pr_ref(review["review"]["pr"])
        summary = review["summary"]

        verdict_flag = {
            "approve": "--approve",
            "request_changes": "--request-changes",
            "comment": "--comment",
        }.get(summary["verdict"], "--comment")

        body = summary.get("body", "")

        cmd = [
            "gh",
            "pr",
            "review",
            pr_num,
            "--repo",
            f"{owner}/{repo}",
            verdict_flag,
            "--body",
            body,
        ]

        if self.dry_run:
            console.print("\n[bold cyan]Review Summary[/bold cyan]")
            console.print(f"[dim]PR:[/dim] {owner}/{repo}#{pr_num}")
            console.print(f"[dim]Verdict:[/dim] {summary['verdict']}")
            console.print(f"[dim]Flag:[/dim] {verdict_flag}")
            console.print("\n[dim]Command:[/dim]")
            console.print(
                f"  gh pr review {pr_num} --repo {owner}/{repo} {verdict_flag} --body <body>"
            )
            console.print("\n[dim]Body:[/dim]")
            console.print(Panel(body, title="Review Body", border_style="dim"))
        else:
            result = subprocess.run(cmd, capture_output=True, text=True)
            if result.returncode != 0:
                console.print(f"[red]Error posting review:[/red] {result.stderr}")
                raise typer.Exit(code=1)
            console.print(
                f"[green]OK[/green] Posted review summary ({summary['verdict']})"
            )

    def post_inline_comment(self, review: dict, comment: dict, index: int) -> None:
        """Post a single inline comment."""
        owner, repo, pr_num = self.parse_pr_ref(review["review"]["pr"])
        commit_id = review["review"]["commit_id"]

        cmd = [
            "gh",
            "api",
            f"repos/{owner}/{repo}/pulls/{pr_num}/comments",
            "--method",
            "POST",
            "-f",
            f"commit_id={commit_id}",
            "-f",
            f"path={comment['path']}",
            "-F",
            f"position={comment['position']}",
            "-f",
            f"body={comment['body']}",
        ]

        if self.dry_run:
            severity_color = {
                "critical": "red",
                "high": "yellow",
                "medium": "blue",
            }.get(comment.get("severity", "medium"), "white")

            console.print(f"\n[bold cyan]Comment {index + 1}[/bold cyan]")
            console.print(f"[dim]Path:[/dim] {comment['path']}:{comment['position']}")
            console.print(
                f"[dim]Severity:[/dim] [{severity_color}]{comment.get('severity', 'medium')}[/{severity_color}]"
            )
            console.print(
                f"[dim]Category:[/dim] {comment.get('category', 'unspecified')}"
            )
            console.print("\n[dim]Command:[/dim]")
            console.print(
                f"  gh api repos/{owner}/{repo}/pulls/{pr_num}/comments --method POST \\"
            )
            console.print(f"    -f commit_id={commit_id} \\")
            console.print(f"    -f path={comment['path']} \\")
            console.print(f"    -F position={comment['position']} \\")
            console.print("    -f body=<body>")
            console.print("\n[dim]Body:[/dim]")
            console.print(
                Panel(comment["body"], title="Comment Body", border_style="dim")
            )
        else:
            result = subprocess.run(cmd, capture_output=True, text=True)
            if result.returncode != 0:
                console.print(
                    f"[red]Error posting comment to {comment['path']}:{comment['position']}:[/red] {result.stderr}"
                )
            else:
                console.print(
                    f"[green]OK[/green] {comment['path']}:{comment['position']} ({comment.get('severity', 'medium')})"
                )

    def show_summary_table(self, review: dict, comments: list[dict]) -> None:
        """Show a summary table of what will be pushed."""
        summary = review["summary"]

        table = Table(title="Review Summary", show_header=True, header_style="bold")
        table.add_column("Metric", style="dim")
        table.add_column("Value")

        table.add_row("PR", review["review"]["pr"])
        table.add_row("Commit", review["review"]["commit_id"][:8])
        table.add_row("Verdict", summary["verdict"])

        if "stats" in summary:
            stats = summary["stats"]
            table.add_row("Files Reviewed", str(stats.get("files_reviewed", "N/A")))
            table.add_row("Issues Found", str(stats.get("issues_found", "N/A")))
            if "by_severity" in stats:
                severity_str = ", ".join(
                    f"{k}: {v}" for k, v in stats["by_severity"].items()
                )
                table.add_row("By Severity", severity_str)

        table.add_row("Comments to Post", str(len(comments)))

        console.print(table)

    def push(self) -> None:
        """Main push workflow."""
        review = self.load_review()

        console.print(f"\n[bold]Push Review: {review['review']['pr']}[/bold]")

        # Filter comments
        all_comments = review.get("inline_comments", [])
        comments = [c for c in all_comments if self.should_include_comment(c)]

        if self.filter_severity and len(comments) < len(all_comments):
            console.print(
                f"[dim]Filtered {len(all_comments) - len(comments)} comments below {self.filter_severity} severity[/dim]"
            )

        # Show summary
        self.show_summary_table(review, comments)

        if self.dry_run:
            console.print(
                "\n[bold yellow]DRY RUN MODE[/bold yellow] - No changes will be made\n"
            )

        # Post main review
        self.post_review_summary(review)

        # Post inline comments
        if not self.only_summary and comments:
            if self.dry_run:
                console.print(
                    f"\n[bold cyan]Inline Comments ({len(comments)})[/bold cyan]"
                )
            else:
                console.print(
                    f"\n[blue]>[/blue] Posting {len(comments)} inline comments..."
                )

            for idx, comment in enumerate(comments):
                self.post_inline_comment(review, comment, idx)

        # Final status
        if self.dry_run:
            console.print("\n[bold yellow]DRY RUN COMPLETE[/bold yellow]")
            console.print("[dim]Run without --dry-run to push to GitHub[/dim]")
        else:
            console.print(
                f"\n[bold green]Review pushed to {review['review']['pr']}[/bold green]"
            )


@app.command()
def main(
    review_file: str = typer.Argument(
        ...,
        help="Path to YAML review artifact",
    ),
    dry_run: bool = typer.Option(
        False,
        "--dry-run",
        "-n",
        help="Show what would be posted without posting",
    ),
    only_summary: bool = typer.Option(
        False,
        "--only-summary",
        "-s",
        help="Post only the review summary, skip inline comments",
    ),
    filter_severity: str | None = typer.Option(
        None,
        "--filter-severity",
        "-f",
        help="Only post comments at or above severity (critical, high, medium)",
    ),
) -> None:
    """Push PR review from YAML artifact to GitHub."""
    path = Path(review_file)

    if not path.exists():
        console.print(f"[red]Error:[/red] File not found: {path}")
        raise typer.Exit(code=1)

    # Validate severity filter
    valid_severities = {"critical", "high", "medium"}
    if filter_severity and filter_severity not in valid_severities:
        console.print(
            f"[red]Error:[/red] Invalid severity '{filter_severity}'. Must be one of: {', '.join(valid_severities)}"
        )
        raise typer.Exit(code=1)

    pusher = ReviewPusher(
        review_file=path,
        dry_run=dry_run,
        only_summary=only_summary,
        filter_severity=filter_severity,  # type: ignore
    )

    try:
        pusher.push()
    except ValueError as e:
        console.print(f"[red]Error:[/red] {e}")
        raise typer.Exit(code=1)
    except subprocess.CalledProcessError as e:
        console.print(f"[red]Error:[/red] gh command failed: {e}")
        raise typer.Exit(code=1)


if __name__ == "__main__":
    app()
