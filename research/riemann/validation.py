"""
Riemann Zeta Function — Numerical Validation

Adam El-Kadi
Research Laboratory / 001

Compares a double-precision Euler-transformed
Dirichlet eta series against mpmath at 50-digit
precision.

Dependencies:
    pip install mpmath
"""

import math
import csv
import mpmath as mp

mp.mp.dps = 50


def zeta_euler(sigma, t, terms=100):
    """Reproduce the website's numerical algorithm."""

    values = []

    for n in range(1, terms + 1):
        log_n = math.log(n)
        magnitude = math.exp(-sigma * log_n)

        values.append(complex(
            magnitude * math.cos(t * log_n),
            -magnitude * math.sin(t * log_n)
        ))

    eta = 0j
    weight = 0.5

    for k in range(terms):
        eta += weight * values[0]

        values = [
            values[j] - values[j + 1]
            for j in range(len(values) - 1)
        ]

        weight *= 0.5

    magnitude = 2 ** (1 - sigma)

    denominator = 1 - magnitude * complex(
        math.cos(t * math.log(2)),
        -math.sin(t * math.log(2))
    )

    return eta / denominator


def validate():
    """Evaluate accuracy over the critical strip."""

    sigmas = [0.05, 0.25, 0.5, 0.75, 0.95]
    heights = range(2, 61)
    term_counts = [40, 60, 80, 100, 120, 160]

    results = []

    for sigma in sigmas:
        for t in heights:

            reference = complex(
                mp.zeta(mp.mpc(sigma, t))
            )

            for terms in term_counts:

                estimate = zeta_euler(
                    sigma, t, terms
                )

                error = abs(estimate - reference)

                results.append({
                    "sigma": sigma,
                    "t": t,
                    "terms": terms,
                    "estimated_real": estimate.real,
                    "estimated_imaginary": estimate.imag,
                    "reference_real": reference.real,
                    "reference_imaginary": reference.imag,
                    "absolute_error": error
                })

    with open(
        "validation_results.csv", "w", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=results[0].keys()
        )

        writer.writeheader()
        writer.writerows(results)

    print("\nCONVERGENCE ANALYSIS")

    for terms in term_counts:

        errors = [
            row["absolute_error"]
            for row in results
            if row["terms"] == terms
        ]

        print(
            f"{terms:3d} terms | "
            f"Maximum error: {max(errors):.6e} | "
            f"Mean error: "
            f"{sum(errors)/len(errors):.6e}"
        )


def validate_zeros():
    """Evaluate the first six reference zeros."""

    print("\nREFERENCE ZERO VALIDATION")

    for n in range(1, 7):

        root = mp.zetazero(n)
        t = float(mp.im(root))

        estimate = zeta_euler(0.5, t)

        print(
            f"Zero {n:2d} | "
            f"t = {t:.12f} | "
            f"Residual = {abs(estimate):.6e}"
        )


if __name__ == "__main__":
    validate()
    validate_zeros()
