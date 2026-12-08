"""
Extreme Values of Dirichlet Polynomials
Computational Research Laboratory / 001

Adam El-Kadi

An empirical investigation inspired by
Guth and Maynard's large-value estimates.

Dependencies:
    numpy==2.2.6
"""

import csv
import json
from pathlib import Path

import numpy as np


# Experimental configuration

SEED = 42
LENGTHS = [32, 64, 128, 256, 512, 1024]
STRUCTURES = ["constant", "signs", "phases"]

T_MIN = 1000
T_MAX = 100000

SAMPLES = 20000
TRIALS = 5
BATCH_SIZE = 512

ALPHAS = [0.50, 0.60, 0.70, 0.75,
          0.80, 0.90, 1.00]

OUTPUT = Path(__file__).resolve().parent / "results"
OUTPUT.mkdir(exist_ok=True)

rng = np.random.default_rng(SEED)

# Shared sampling coordinates allow comparisons
# across lengths and coefficient structures.

t_values = np.sort(
    rng.uniform(T_MIN, T_MAX, SAMPLES)
)


def make_coefficients(N, structure):
    """Generate coefficients of unit magnitude."""

    if structure == "constant":
        return np.ones(N, dtype=np.complex128)

    if structure == "signs":
        return rng.choice(
            [-1.0, 1.0], size=N
        ).astype(np.complex128)

    if structure == "phases":
        phases = rng.uniform(0, 2*np.pi, N)
        return np.exp(1j * phases)

    raise ValueError("Unknown coefficient structure")


def summarize(N, structure, trial, magnitudes):
    """Calculate descriptive and tail statistics."""

    normalized = magnitudes / np.sqrt(N)

    row = {
        "N": N,
        "structure": structure,
        "trial": trial,
        "samples": len(magnitudes),
        "mean": float(np.mean(magnitudes)),
        "std": float(np.std(magnitudes)),
        "median": float(np.median(magnitudes)),
        "maximum": float(np.max(magnitudes)),
        "rms": float(np.sqrt(
            np.mean(magnitudes**2)
        )),
        "normalized_mean": float(
            np.mean(normalized)
        ),
        "normalized_rms": float(np.sqrt(
            np.mean(normalized**2)
        )),
        "normalized_maximum": float(
            np.max(normalized)
        ),
        "p95": float(
            np.quantile(magnitudes, 0.95)
        ),
        "p99": float(
            np.quantile(magnitudes, 0.99)
        ),
        "p999": float(
            np.quantile(magnitudes, 0.999)
        ),
        "normalized_fourth_moment": float(
            np.mean(normalized**4)
        )
    }

    for alpha in ALPHAS:

        threshold = N**alpha
        count = int(np.sum(magnitudes >= threshold))

        row[f"count_alpha_{alpha:.2f}"] = count
        row[f"rate_alpha_{alpha:.2f}"] = (
            count / len(magnitudes)
        )

    return row


def run_experiment():

    summaries = []
    raw_data = {}

    for N in LENGTHS:

        logs = np.log(
            np.arange(N + 1, 2*N + 1)
        )

        configs = []

        for structure in STRUCTURES:

            trials = (
                1 if structure == "constant"
                else TRIALS
            )

            for trial in range(1, trials + 1):

                coefficients = make_coefficients(
                    N, structure
                )

                configs.append(
                    (structure, trial, coefficients)
                )

        # Evaluate all coefficient structures
        # using the same complex exponential matrix.

        coefficient_matrix = np.column_stack(
            [config[2] for config in configs]
        )

        magnitudes = np.empty(
            (SAMPLES, len(configs))
        )

        for start in range(0, SAMPLES, BATCH_SIZE):

            end = min(start+BATCH_SIZE, SAMPLES)

            phases = np.outer(
                t_values[start:end], logs
            )

            exponentials = np.exp(1j * phases)

            values = exponentials @ coefficient_matrix

            magnitudes[start:end] = np.abs(values)

        for j, (structure, trial, _) in enumerate(configs):

            data = magnitudes[:, j]

            # Triangle inequality sanity check:
            # |D_N(t)| cannot exceed N.

            if not np.all(np.isfinite(data)):
                raise RuntimeError("Nonfinite values")

            if np.any(data > N + 1e-9):
                raise RuntimeError("Magnitude exceeds N")

            row = summarize(
                N, structure, trial, data
            )

            summaries.append(row)

            key = f"N{N}_{structure}_{trial}"

            raw_data[key] = data

            print(
                f"N={N:4d} | "
                f"{structure:8s} | "
                f"Trial={trial} | "
                f"Mean={row['mean']:.4f} | "
                f"Max={row['maximum']:.4f} | "
                f"Exceedances="
                f"{row['count_alpha_0.75']}"
            )

        print("-" * 75)

    return summaries, raw_data


def scaling_analysis(summaries):
    """
    Estimate descriptive scaling exponents.

    Fit log(mean magnitude) against log(N).
    Average randomized trials within each length.
    """

    results = []

    for structure in STRUCTURES:

        means = []

        for N in LENGTHS:

            selected = [
                row["mean"]
                for row in summaries
                if row["N"] == N
                and row["structure"] == structure
            ]

            means.append(np.mean(selected))

        x = np.log(LENGTHS)
        y = np.log(means)

        slope, intercept = np.polyfit(x, y, 1)

        fitted = slope*x + intercept

        r_squared = 1 - (
            np.sum((y-fitted)**2)
            / np.sum((y-np.mean(y))**2)
        )

        results.append({
            "structure": structure,
            "scaling_exponent": float(slope),
            "intercept": float(intercept),
            "r_squared": float(r_squared)
        })

        print(
            f"{structure:8s} | "
            f"Exponent={slope:.6f} | "
            f"R2={r_squared:.6f}"
        )

    return results


def save_results(summaries, raw_data, scaling):

    with open(
        OUTPUT / "dirichlet_summary.csv",
        "w", newline=""
    ) as file:

        writer = csv.DictWriter(
            file,
            fieldnames=summaries[0].keys()
        )

        writer.writeheader()
        writer.writerows(summaries)

    np.savez_compressed(
        OUTPUT / "dirichlet_raw.npz",
        t=t_values,
        **raw_data
    )

    with open(
        OUTPUT / "scaling_analysis.json", "w"
    ) as file:

        json.dump(scaling, file, indent=2)

    metadata = {
        "seed": SEED,
        "numpy_version": np.__version__,
        "lengths": LENGTHS,
        "structures": STRUCTURES,
        "t_min": T_MIN,
        "t_max": T_MAX,
        "samples_per_configuration": SAMPLES,
        "randomized_trials": TRIALS,
        "threshold_exponents": ALPHAS,
        "configurations": len(summaries),
        "total_observations": (
            len(summaries) * SAMPLES
        )
    }

    with open(
        OUTPUT / "experiment_metadata.json", "w"
    ) as file:

        json.dump(metadata, file, indent=2)


if __name__ == "__main__":

    print("DIRICHLET POLYNOMIAL EXPERIMENT")
    print("=" * 75)

    summaries, raw_data = run_experiment()

    print("\nSCALING ANALYSIS")
    print("=" * 75)

    scaling = scaling_analysis(summaries)

    save_results(summaries, raw_data, scaling)

    print("\nEXPERIMENT COMPLETE")
    print(f"Configurations: {len(summaries)}")
    print(
        f"Total observations: "
        f"{len(summaries)*SAMPLES:,}"
    )
