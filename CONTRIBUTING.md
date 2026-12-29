# Contributing to Rakt Engine

Use [one benchmark report](docs/benchmarks.md) for engine and game changes. CI runs quick checks on a pull request, so run the full suite yourself and post its result. The [nightly run](docs/benchmarks.md#when-each-suite-runs) repeats it on main. Record graphical results on a Mac using the same suite. A new benchmark belongs in the shared runner with its fixture, units, sampling method and pass criteria so anyone can reproduce it from the repository.

Pick a reproducible problem from [Issues](https://github.com/notakshayp/rakt/issues) or propose one. For new APIs and package boundaries, describe the player or agent workflow, alternatives and how a test will prove the result. A small failing recording makes an excellent first contribution.

When you start, leave an **In progress** comment on the issue with the scope and first check. Apply the matching label when you have access. Add updates for significant findings or blockers. Link the PR and its evidence. Leave partial requests open.

1. Fork, branch from main and install [the pinned compiler](docs/platforms.md).
2. Keep game decisions out of engine. Write Blood in four-space indentation with explicit visibility. Put a failing test beside the rule, then implement the smallest fix. See [language policy](docs/blood-policy.md).
3. Run [verification](docs/status.md), including the standalone client. Inspect your diff for machine data, credentials, caches and unintended assets. Keep replay expectations intact.
4. Open a pull request to main. Every PR description must include a concrete demo. Give the commands, target platform, risks and measured results. For internal changes, show an actual CLI or MCP exchange. For documentation, work through the changed example. For visible changes attach paired captures from the same route or the first capture of new work. Include a short clip for timing changes.

The maintainer reproduces the demo, reviews changes and checks, resolves feedback and merges the reviewed revision. The maintainer verifies the result on main and closes only issues whose acceptance criteria are met.

Review checks player controls, determinism, ownership, platform cost and the public contract. Please document new dependencies and licenses. By contributing you agree to license your original contribution under this project's MIT license and confirm that you have permission to contribute it.
