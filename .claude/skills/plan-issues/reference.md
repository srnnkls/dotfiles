# Issue Management Framework Reference

This skill generates GitHub issues following the comprehensive issue management framework.

## Primary Reference

**See [.plan/issues/README.md](.plan/issues/README.md)** for the complete framework including:

- Issue types and hierarchy (Initiative/Feature/Task/Bug)
- Naming conventions
- Issue templates (with detailed examples)
- Label usage guidelines
- Project board workflow and status columns
- Custom fields (Priority, Sprint, Complexity, Release)
- Milestone vs Sprint usage
- Cross-repository coordination
- Best practices and anti-patterns
- gh CLI and sub-issue management
- Complete examples for all issue types

## Key Sections

- **Section 1.1**: Issue Types & Hierarchy
- **Section 1.2**: Sub-Issue Management
- **Section 1.3**: Naming Conventions
- **Section 1.4**: Issue Descriptions & Templates
- **Section 2.1**: Labels & Classification
- **Section 2.2**: Project Board Status & Workflow
- **Section 3.1**: Priority Field
- **Section 3.2**: Complexity Field
- **Section 4.1**: Milestones vs Sprints
- **Section 8.2**: GitHub CLI Commands

## This Skill's Role

This skill automates the generation of issue draft files from plan/spec documents. It does NOT replace the framework - it implements it by:

1. Extracting content from plans/specs
2. Applying appropriate templates
3. Generating properly-formatted issue drafts
4. Creating helper scripts for issue creation

The framework document ([.plan/issues/README.md](.plan/issues/README.md)) remains the single source of truth for issue structure, metadata, and workflow.
