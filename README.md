<div align="center">
  <img src="brand/rakt.svg" alt="RAKT — Written in Blood." width="540">
</div>

# Rakt Engine

An agent-first game engine in Blood, built so a player and a coding agent can reproduce the same bug from the same inputs.

**Pre-alpha · M0** · [MIT](LICENSE) · Apple Silicon macOS

Use [Anomaly Blood 0.0.19](https://github.com/anomalyco/blood/releases/tag/v0.0.19) and Xcode Command Line Tools.

```sh
git clone https://github.com/notakshayp/rakt.git
cd rakt
blood test
blood build -o rakt
./rakt
```

The bootstrap tests edge contact, collision masks and world bounds in [motion.blood](engine/motion.blood). The executable is a launch probe. Next comes the pressure plate, gate and local stdio agent interface.

[Host notes](docs/platforms.md) · [Language policy](docs/blood-policy.md) · [Status](docs/status.md)
