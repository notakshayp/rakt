# Work out skin weights

[Weights](../engine/weights.blood) · [Example body](../examples/consumer/weightcheck/main.blood) · [Check](../bench/weights.blood)

`rakt.weights` gives a mesh its first skin weights from its triangles and a skeleton made of bone segments. It runs offline on the CPU.

## Targets

These were chosen before the first measurement.

| Target | Limit |
| --- | --- |
| Time for 100,000 points and seven joints, one thread, release build | 5 s |
| Longest stretch of any edge over the 20 test poses, posed length over rest length | 3.0 |
| Weight of one leg's joints on any point of the other leg below the crotch | 0.01 |
