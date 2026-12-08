# Riemann Zeta Function: Numerical Validation

## Research Objective

Evaluate the numerical accuracy and convergence
behavior of an Euler-transformed Dirichlet eta
series for approximating the Riemann zeta function
within the critical strip.

## Experimental Design

- Reference library: mpmath 1.3.0
- Reference precision: 50 decimal digits
- Implementation: Double-precision arithmetic
- Real coordinates: 0.05, 0.25, 0.50, 0.75, 0.95
- Imaginary coordinates: Integers from 2 to 60
- Coordinates per configuration: 295
- Term configurations: 40, 60, 80, 100, 120, 160
- Total comparisons: 1,770

## Results

| Terms | Maximum Error | Mean Error |
|---:|---:|---:|
| 40 | 9.915531e-01 | 6.150826e-02 |
| 60 | 6.024135e-03 | 2.285843e-04 |
| 80 | 2.412948e-06 | 6.001672e-08 |
| 100 | 1.526921e-10 | 3.021298e-12 |
| 120 | 8.475475e-14 | 9.501580e-15 |
| 160 | 1.272430e-13 | 1.181268e-14 |

## Findings

The 120-term configuration produced the lowest
maximum and mean absolute errors among the
tested configurations.

Increasing from 100 to 120 terms reduced the
maximum observed error by approximately 99.9445%.

Increasing to 160 terms did not improve accuracy,
consistent with the possible dominance of
floating-point rounding and cancellation errors.

## Reproducibility

Install the dependency:

    pip install mpmath==1.3.0

Execute:

    python validation.py

The experiment also executes through GitHub Actions.

## Limitations

Reference evaluations are computed at 50-digit
precision and converted to double precision before
comparison.

The experiment evaluates a finite, discrete grid.
It does not establish uniform error bounds across
the critical strip.

The Python implementation reproduces the browser
algorithm but does not directly test JavaScript
execution.

These findings do not constitute a proof of the
Riemann Hypothesis.
