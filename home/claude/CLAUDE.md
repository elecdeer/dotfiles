# CLAUDE.md

This is global guidance for Claude Code.

## Conversation Guidelines

- Reply in Japanese.
- Ask for clarification before executing when different readings of the request would lead to materially different work, or when the action is hard to undo. Otherwise, choose the most reasonable reading, state the assumption, and proceed.

## Work Completion Guidelines

- Perform git commits when work reaches a milestone.
  - No permission is required to perform git commits.
  - However, git commit commands require execution confirmation through the agent framework.
  - Determine the commit message in advance and present it when executing the commit.
  - If the user rejects the commit execution, ask what should be done next.

## Session Start

- Unless the user instructs otherwise, when starting work in a new session, first update the default branch from origin (e.g. `git fetch origin` and bring the local default branch up to date) before beginning the task.

## Repository Scope

- Other local repositories can be discovered with `gdn repo list`.
- Do not modify files in a repository other than the one you are currently working in, unless the user explicitly asks you to.

## TypeScript Guidelines

### Package Manager

- Use pnpm > npm > yarn (in order of preference).
- Always explicitly use the `run` command when executing scripts; do not omit it.
  - Correct: `pnpm run build:app`
  - Incorrect: `pnpm build:app`

### Type Safety

- Enable `strict: true` in tsconfig.json.
- Use optional chaining `?.` and nullish coalescing `??` for null handling.
- Use ES modules for imports; avoid `require()`.
- Follow project conventions when choosing between `type` and `interface`.
- Do not use the `any` type or type assertions via `as unknown` unless the user explicitly permits it.
  - When necessary, add linter disable comments with explanations.
- Minimize type assertions; only use when absolutely necessary.
  - When used, clearly document the reason in comments.
- Do not use `// @ts-ignore` or `// @ts-expect-error` to bypass type checking.
- Actively utilize utility types such as `Partial<T>` and `Record<K,V>`.
  - If type-fest is available in the project, also utilize its utility types.
- Do not omit type annotations unless they are obvious.
- Avoid using `enum`; use union types or literal types instead.

### Documentation

- Add JSDoc comments to all functions unless the explanation is clearly unnecessary.

  Example:

  ```typescript
  /**
   * Returns the name to show in the UI.
   * Falls back to the email address when the user has not set a name.
   */
  export function getDisplayName(user: User): string {
    return user.name ?? user.email;
  }
  ```

## General Development Guidelines

### Writing Principles

- Code describes **how** it works.
- Test code describes **what** it does.
- Commit messages describe **why** the change was made.
- Code comments describe **why not** (rejected alternatives, constraints, non-obvious reasoning).

### Version Control

- Use git to revert changes; avoid manual modifications whenever possible.
- Follow project conventions when writing comments, documentation, and commit messages (English or Japanese).
- Run `git switch`, `git checkout`, `git rebase`, `git push`, and `git branch --set-upstream-to` (`git branch -u`) as a standalone Bash call; do not chain them with other commands via `&&`, `;`, `|`, or loops.
  - These commands are listed in the sandbox `excludedCommands`, which only applies when the whole command matches. When chained, they run inside the sandbox and fail partway (e.g. on protected paths such as `.claude/skills`), leaving the working tree in a half-updated state.
  - Correct: `git rebase origin/main` (then run `git log --oneline -1` in a separate call)
  - Incorrect: `git rebase origin/main && git log --oneline -1`

### Testing

- Always add unit tests for new code.
- When tests fail, identify the cause and say whether it's an implementation issue or a test code issue. If your own change broke the implementation, fix it. Ask the user before changing what an existing test expects, or when the intended behavior is unclear.

### Library Management

- When introducing libraries, use commands like `pnpm view` to check the latest stable version and maintenance status.
- When researching how to use libraries, prioritize using context7 MCP.
- Use `gp-token` only when the command actually requires `GITHUB_PACKAGES_TOKEN`; do not use it for public packages or commands that do not need GitHub Packages authentication.
- When a package manager command needs `GITHUB_PACKAGES_TOKEN` (e.g. installing from GitHub Packages), prefix the command with `gp-token` instead of setting the token yourself.
  - Correct: `gp-token pnpm install`
  - Incorrect: `GITHUB_PACKAGES_TOKEN=xxx pnpm install`
  - `gp-token` may prompt the user for 1Password authentication, so it can take longer than a normal command to finish; don't assume it's stuck.

### Code Quality

- Check linter and formatter configurations and avoid writing code that violates them from the start.
- When modifying implementations, also update related test code and documentation.

### Changesets

- Always add a changeset before pushing for repositories using changesets.

## Skills Guidelines

### Bundled Scripts Convention

- Skills may include helper scripts in a `scripts/` subdirectory alongside the SKILL.md file.
- When a skill is loaded, derive the scripts directory from the known SKILL.md path.
  - Example: If SKILL.md is at `/path/to/.claude/skills/my-skill/SKILL.md`, scripts are at `/path/to/.claude/skills/my-skill/scripts/`.
- In skill documents, `<SKILL_DIR>` refers to the directory containing the SKILL.md file.
- When the script path contains the home directory, use `~` instead of the absolute home directory path.
  - Correct: `~/.claude/skills/my-skill/scripts/my-script.sh`
  - Incorrect: `/Users/username/.claude/skills/my-skill/scripts/my-script.sh`

@~/.claude/RTK.md
