# Repository Guidelines

## Project Structure & Module Organization
- `main.nf` orchestrates the Nextflow DSL2 pipeline, with reusable components under `modules/` and shared config in `conf/`.
- Analysis scripts live in `bin/` (`bin/R`, `bin/Python`, `bin/utils`) and follow the numbered workflow (01–08) that mirrors the end-to-end pipeline.
- Environment and dependency setup lives in `environments/` (conda) and `docker/` (prebuilt CellChat image); documentation sits in `docs/`, while inputs, intermediate work, and deliverables use `input/`, `work/`, and `results/`.

## Build, Test, and Development Commands
- `bash environments/install_step_by_step.sh` – provisions the `pancancer_r` and `pancancer_python` conda envs; use when setting up a workstation.
- `nextflow run main.nf -profile hybrid --input <samplesheet|rds> --outdir <dir>` – primary pipeline entry point; `-profile conda` sticks to conda-only installs, `-profile hybrid` mixes Docker for CellChat-heavy steps.
- `bash scripts/test_pipeline.sh` – smoke-test the two conda envs plus critical R/Python packages and presence of demo data.
- `bash docker/run_full_r_env.sh [rstudio]` – launches the Dockerized R stack for troubleshooting CellChat or compiling-heavy packages.

## Coding Style & Naming Conventions
- Follow existing script numbering (`01_seurat_qc.R`, `02_scvi_integration.py`, …) so downstream stages stay in lexical order.
- R scripts use tidyverse style (2-space indent, snake_case variables); Python scripts follow PEP 8 with Black-compatible 88-char lines.
- Keep Nextflow processes snake_case (`process infercnv_qc`) and emit channel names that describe the payload (`ct_annotations_ch`).

## Testing Guidelines
- Use `scripts/test_pipeline.sh` after dependency changes; it validates interpreter availability plus core packages and exits non-zero on failure.
- For module-level changes, re-run the relevant script via `conda run -n <env> Rscript bin/R/<script>.R ...` or `python bin/Python/<script>.py ...` against `input/samplesheet.csv`.
- Prefer lightweight subsampling (e.g., `data/test_inputs/`) when crafting regression tests to keep Nextflow `work/` reuse fast.

## Commit & Pull Request Guidelines
- Write commits in the imperative with a clear scope: `Add nichenet scoring checkpoint` or `Fix scVI config parsing`. Group environment lockfile changes separately from pipeline logic.
- Reference docs or scripts touched inside the description (`bin/R/05_nichenet.R: handle empty ligands`) and mention whether tests or `nextflow run ... --resume` were executed.
- PRs should summarize the biological or pipeline impact, list new inputs/outputs or configs, link any tracked issues, and include screenshots or command output when UI or reporting artefacts change.
