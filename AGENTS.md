# Rakt Engine

Start with README and docs/agent.md. Use Anomaly Blood 0.0.19 only. Keep first-party logic in Blood, examples in games, reusable algorithms in engine and transport in agent. No generated glue or generic execution tools. Changes to bindings must name the required symbols.

Build the root, then build qa separately. Run the commands in docs/status.md. Keep deterministic fixtures. Never update expected output to silence a mismatch. Review staged paths and media before publishing. Do not commit out, caches, credentials or personal data.
