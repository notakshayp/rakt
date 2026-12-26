# Machine budgets

A fanless MacBook Air and a desktop should run the same game. [`rakt.afford`](../engine/afford.blood) picks how much of each picture feature a machine can afford, and keeps picking as the machine warms up.

1. List your `Feature`s. Each offers steps from least to most, with their cost on a reference machine and a `worth` that you judge by eye.
2. Describe the machine as a `Class`: its frame rate, and what pictures may take of processor time, graphics time and memory.
3. `plan` starts with the best steps that fit. It refuses a class that cannot even hold the least steps.
4. After each frame, call `observe` with the measured times. It moves at most one feature by one step and says why.
5. Read `amount` for each feature and pass it on, for example as the budget of `rakt.bounce.update`.

```blood
let change = rakt.afford.observe(mut plan,cpu_us,gpu_us)
let probes = rakt.afford.amount(plan,"light probes") ?? 48.0
```

The plan learns how much slower or faster than the reference this machine is. Three late frames in a row lower the step that saves most for what it takes away. One late frame changes nothing. A step up needs four seconds without a late frame and must fit into 85% of the budget. When a step up has to be taken back within ten seconds, the next one waits twice as long. An unknown graphics time never raises anything.

[`rakt.quality`](../engine/quality.blood) stays the simple choice for a game with one ladder for the graphics side and one for the processor. Use one of the two, not both.

**Never let a rule of the game depend on a step.** The check below compares the state of a real physics scene on all four machines.

## Check it

```sh
blood run thriftcheck.main --release
```

![Frame times of four modelled machines over five minutes](evidence/machine-budgets.png)

Top: fanless Air and larger Mac. Bottom: desktop and phone. Red keeps the first choice, yellow follows the machine, white is the limit. The blue band shows how much of the picture is on.

| Modelled machine | Late, fixed | Late, managed | p95, fixed | p95, managed | Worth at the start | Worth at the end | Changes |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| Fanless Air, 30 Hz | 7,391 | 0 of 9,000 | 42.6 ms | 25.7 ms | 17.8 | 14.3 | 8 |
| Larger Mac, 60 Hz | 0 | 20 of 18,000 | 9.7 ms | 13.6 ms | 14.0 | 18.3 | 14 |
| Desktop, 60 Hz | 0 | 0 of 18,000 | 8.4 ms | 12.1 ms | 13.6 | 19.2 | 10 |
| Phone, 30 Hz | 8,836 | 1 of 9,000 | 59.0 ms | 21.9 ms | 16.4 | 6.6 | 13 |

The best possible worth is 19.2. No change was taken back within ten seconds on any machine. The game state was the same on all four. A decision takes under 0.1 µs.

## Limits

- **These are modelled machines.** The reference costs, speeds and heat are assumptions, not measurements of an M5 or any other chip. [#76](https://github.com/notakshayp/rakt/issues/76) measures a real one. Then replace the reference costs.
- The plan controls amounts. Your game still has to apply them, and a change of the render scale needs a renderer that accepts it.
- Costs of features are added up. Features that share work cost less than that.
