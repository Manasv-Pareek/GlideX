# Contributing

## Branches

- `main` is always buildable.
- Work on feature branches: `feature/<name>`, `fix/<name>`, `chore/<name>`.
- Open a pull request into `main`; CI must pass before merging.

## Commits

Use short, imperative messages with a type prefix:

```
feat: add weekly recurrence option
fix: panel not closing on Escape
docs: update distribution guide
```

## Code style

- Swift: 4-space indentation, one type per file, group files by feature folder.
- TypeScript/CSS: 2-space indentation.
- See `.editorconfig`.

## Before opening a PR

- [ ] App builds and runs in Xcode
- [ ] No secrets added (check `git diff --cached`)
- [ ] `CHANGELOG.md` updated under **Unreleased**
