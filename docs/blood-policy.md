# Blood policy

All first-party CPU implementation, including platform bindings, tools, tests, build logic and games, must be Blood. Allowed dependencies are the verified compiler and std, reviewed Blood packages, direct native SDK bindings and required GPU shader languages. Manifests, data, SVG, docs and declarative CI are separate.

No other-language glue, generated or embedded implementation, third-party game engines, physics engines, renderers or asset pipelines. Document any ABI blocker with its compiler diagnostic and keep working on the CPU path. Propose exceptions for review before use. See [inventory](../THIRD_PARTY_NOTICES.md).
