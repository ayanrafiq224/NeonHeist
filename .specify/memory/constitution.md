<!--
SYNC IMPACT REPORT
Version change: 1.0.0 to 2.0.0 (MINOR: new principles added/expanded guidance)

Modified principles (template placeholder to concrete):
- I. Luau Strict Mode: All scripts must use --!strict Luau typing discipline
- II. Rojo Synced Project Structure: All code under src/ synced via default.project.json
- III. Server-Authoritative Economy: Server is sole authority for economic values
- IV. Centralized Game Config: All tunable values centralized in GameConfig.luau
- V. Roblox Studio MCP Best Practices: Check MCP skills before writing code

Added sections (template placeholders to concrete):
- Security Requirements: Server-authoritative security model
- Development Workflow: MCP best practices compliance

Removed sections: N/A

Templates requiring updates:
- .specify/templates/plan-template.md: Constitution Check gate needs alignment review
- .specify/templates/spec-template.md: Scope/requirements alignment may need updates
- .specify/templates/tasks-template.md: Task categorization should reflect new principle types

Follow-up TODOs:
- PRINCIPLE_6 slot intentionally deferred (project uses 5 principles; template slot retained for future expansion)
- Ratification date 2026-12-18 confirmed as original project adoption date
-->
# NeonHeist Constitution
<!-- Spec Constitution for NeonHeist Roblox heist-simulator game, version 2.0.0 -->

## Core Principles

### I. Luau Strict Mode
All scripts must use `--!strict` Luau typing discipline. No untyped scripts are permitted in the codebase. This ensures type safety, catches errors at parse time, and maintains code quality across the project.

### II. Rojo Synced Project Structure
All code must reside under the `src/` directory and be synced via `default.project.json`. Mapping is strictly enforced: `src/shared` → ReplicatedStorage, `src/server` → ServerScriptService, `src/client` → StarterPlayerScripts. No rogue instances outside the sync mechanism.

### III. Server-Authoritative Economy
The server is the sole authority for all economic values (cash, rebirths, core counts). Client input for cash, core values, or collection operations must never be trusted. All remote events/functions handling these values must validate on the server before applying changes.

### IV. Centralized Game Config
All tunable values (spawn intervals, core types, colors, cash values, max cores) must be centralized in `src/shared/GameConfig.luau`. No hardcoded constants for gameplay parameters; all values must be sourced from the config module.

### V. Roblox Studio MCP Best Practices
Before writing any Roblox code, check the connected Roblox Studio MCP skills and best practices. Scripts must be modular, lightweight, and free of memory leaks. Use MCP tools to validate patterns and avoid anti-patterns.

### VI
Constitution versioning and breaking change policy are maintained in the Governance section below. These five principles form the active guidance set for NeonHeist development.

## Security Requirements

The server is the authoritative source for all game economy and spawning operations. Remote events must validate client input before applying any changes to player cash, core values, or collection state. Exploit prevention measures must be implemented at the server level. Client-side scripts must not contain logic that modifies core game economics.

## Development Workflow

All Roblox scripts must follow the connected Roblox Studio MCP skills and best practices checklist before implementation. Scripts must be modular and lightweight, with careful attention to memory management and leak prevention. Code reviews must verify compliance with constitution principles. MCP tooling must be used to validate patterns and avoid anti-patterns.

## Governance

**Version**: 2.0.0 | **Ratified**: 2026-12-18 | **Last Amended**: 2026-12-19

**Amendment Procedure**: All pull requests must verify compliance with constitution principles before merge. Complexity and scope changes must be justified in the PR description. Amendments require documentation, approval, and a migration plan for any principle changes.

**Versioning Policy**: Semantic versioning (MAJOR.MINOR.PATCH) applies to constitution updates. MAJOR: backward incompatible governance/principle removals or redefinitions. MINOR: new principle/section added or materially expanded guidance. PATCH: clarifications, wording, typo fixes, non-semantic refinements.

**Compliance Review**: Regular review of constitution adherence during code reviews and before releases. All principles are declarative and testable. Vague language ("should") must be replaced with MUST/SHOULD rationale where appropriate.