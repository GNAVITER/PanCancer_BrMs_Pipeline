#!/usr/bin/env Rscript

# ============================================================================
# CIN Metrics Calculation from inferCNV Continuous Profiles
# ============================================================================
# 
# Purpose: Calculate Chromosomal Instability (CIN) metrics using the smoothed
#          expression ratios produced by inferCNV, instead of discrete CopyKAT
#          states. The script summarizes per-cell CIN burden, stratifies by
#          cell type / inferCNV groups, and exports publication-ready plots.
# Inputs:
#   1. Seurat object (with `celltype_major` metadata)
#   2. Output directory placeholder (ignored if '.'; results are written to
#      results/cin_metrics_output for manuscript compatibility)
#   3. (optional) inferCNV output directory (default: results/infercnv_output)
#   4. (optional) comma-separated reference cell types; defaults to the list
#      used in the manuscript (T/NK, B, Myeloid, CAFs, Endothelial, Normal
#      Epithelial, PVL, Plasmablasts)
# Outputs:
#   - CSV summaries, Seurat object with CIN metadata, and PDF visualizations
# ============================================================================

suppressPackageStartupMessages({
  library(Seurat)
  library(data.table)
  library(dplyr)
  library(ggplot2)
  library(tidyr)
  library(pheatmap)
  library(RColorBrewer)
})

# ----------------------------------------------------------------------------
# Helper utilities
# ----------------------------------------------------------------------------
show_progress <- function(message, step = NULL) {
  if (!is.null(step)) {
    cat(sprintf("\n▶ Step %s\n", step))
    cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  }
  cat(sprintf("  %s\n", message))
}

# ----------------------------------------------------------------------------
# Argument parsing
# ----------------------------------------------------------------------------
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2) {
  stop("Usage: Rscript 15_cinmetrics_from_copykat.R <seurat_rds> <out_dir_placeholder> [infercnv_dir] [reference_celltypes]")
}

seurat_rds <- normalizePath(args[1], mustWork = TRUE)
out_arg <- args[2]
infercnv_dir <- if (length(args) >= 3 && nzchar(args[3])) args[3] else "results/infercnv_output"
ref_arg <- if (length(args) >= 4) args[4] else NA_character_

if (!dir.exists(infercnv_dir)) {
  stop(sprintf("InferCNV directory not found: %s", infercnv_dir))
}
infercnv_dir <- normalizePath(infercnv_dir)

output_dir <- if (out_arg %in% c(".", "./")) "results/cin_metrics_output" else out_arg
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)
}
output_dir <- normalizePath(output_dir)

default_reference <- c(
  "T-cells", "Myeloid", "B-cells", "CAFs",
  "Endothelial", "Normal Epithelial", "PVL", "Plasmablasts"
)
if (!is.na(ref_arg) && nzchar(ref_arg)) {
  reference_celltypes <- trimws(unlist(strsplit(ref_arg, ",")))
  reference_celltypes <- reference_celltypes[nchar(reference_celltypes) > 0]
  if (length(reference_celltypes) == 0) {
    reference_celltypes <- default_reference
  }
} else {
  reference_celltypes <- default_reference
}

cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║          CIN Metrics from inferCNV Continuous CNV Profiles               ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat(sprintf("Seurat object : %s\n", seurat_rds))
cat(sprintf("inferCNV dir  : %s\n", infercnv_dir))
cat(sprintf("Output dir    : %s\n", output_dir))
cat(sprintf("Reference set : %s\n", paste(reference_celltypes, collapse = ", ")))
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

start_time <- Sys.time()

# ----------------------------------------------------------------------------
# Step 1: Load Seurat object and inferCNV matrix
# ----------------------------------------------------------------------------
show_progress("Loading Seurat object与 inferCNV 连续矩阵", "1/7")
seurat_obj <- readRDS(seurat_rds)

cnv_matrix_path <- file.path(infercnv_dir, "cnv_matrix.txt")
if (!file.exists(cnv_matrix_path)) {
  stop(sprintf("cnv_matrix.txt not found at %s", cnv_matrix_path))
}

cnv_dt <- fread(cnv_matrix_path, data.table = FALSE, showProgress = TRUE)
gene_ids <- cnv_dt[[1]]
cnv_mat <- as.matrix(data.matrix(cnv_dt[, -1, drop = FALSE]))
rownames(cnv_mat) <- gene_ids
colnames(cnv_mat) <- colnames(cnv_dt)[-1]
rm(cnv_dt)

common_cells <- intersect(colnames(cnv_mat), colnames(seurat_obj))
if (length(common_cells) == 0) {
  stop("No overlapping cells between Seurat object and inferCNV matrix.")
}
if (length(common_cells) < ncol(cnv_mat)) {
  warning(sprintf("Dropping %d cells not present in the Seurat object.", ncol(cnv_mat) - length(common_cells)))
}

cnv_mat <- cnv_mat[, common_cells, drop = FALSE]
metadata <- seurat_obj@meta.data[common_cells, , drop = FALSE]
celltype_col <- "celltype_major"
if (!(celltype_col %in% colnames(metadata))) {
  stop(sprintf("Metadata column '%s' is required for CIN summaries.", celltype_col))
}

cat(sprintf("  inferCNV matrix: %d genes x %d cells\n", nrow(cnv_mat), ncol(cnv_mat)))
cat(sprintf("  Seurat metadata: %d cells with '%s'\n", nrow(metadata), celltype_col))

# ----------------------------------------------------------------------------
# Step 2: Build classification (reference vs observation)
# ----------------------------------------------------------------------------
show_progress("Deriving inferCNV reference/observation标签", "2/7")
celltypes <- metadata[[celltype_col]]

cnv_group <- ifelse(celltypes %in% reference_celltypes, "reference", "observation")
cnv_group[is.na(cnv_group)] <- "unknown"

group_counts <- table(cnv_group)
for (grp in names(group_counts)) {
  cat(sprintf("  %s cells: %d\n", grp, group_counts[[grp]]))
}

# ----------------------------------------------------------------------------
# Step 3: Calculate per-cell CIN metrics
# ----------------------------------------------------------------------------
show_progress("Calculating per-cell CIN metrics", "3/7")
cnv_abs_dev <- abs(cnv_mat - 1)

cin_metrics <- data.frame(
  cell = colnames(cnv_mat),
  cin_score = colMeans(cnv_abs_dev, na.rm = TRUE),
  fga = colMeans(cnv_abs_dev > 0.1, na.rm = TRUE),
  amp_freq = colMeans(cnv_mat > 1.2, na.rm = TRUE),
  del_freq = colMeans(cnv_mat < 0.8, na.rm = TRUE),
  stringsAsFactors = FALSE
)

# CNV event count (transition-based)
calc_events <- function(x) {
  x_binary <- ifelse(x > 1.1, "gain",
                     ifelse(x < 0.9, "loss", "neutral"))
  sum(diff(as.numeric(factor(x_binary, levels = c("loss", "neutral", "gain")))) != 0, na.rm = TRUE)
}
cin_metrics$cnv_events <- apply(cnv_mat, 2, calc_events)

# Weighted Genome Integrity Index
cin_metrics$wgii <- colMeans(cnv_abs_dev^2, na.rm = TRUE)

cin_metrics$celltype <- celltypes
cin_metrics$cnv_group <- cnv_group
cin_metrics$cnv_source <- "inferCNV"

cat(sprintf("  Metrics computed for %d cells\n", nrow(cin_metrics)))

# ----------------------------------------------------------------------------
# Step 4: Summaries by cell type
# ----------------------------------------------------------------------------
show_progress("Summarizing CIN metrics by cell type", "4/7")
cin_by_celltype <- cin_metrics %>%
  group_by(celltype) %>%
  summarise(
    n_cells = n(),
    mean_cin_score = mean(cin_score, na.rm = TRUE),
    median_cin_score = median(cin_score, na.rm = TRUE),
    mean_fga = mean(fga, na.rm = TRUE),
    median_fga = median(fga, na.rm = TRUE),
    mean_cnv_events = mean(cnv_events, na.rm = TRUE),
    mean_wgii = mean(wgii, na.rm = TRUE),
    pct_observation = mean(cnv_group == "observation", na.rm = TRUE) * 100,
    .groups = "drop"
  ) %>%
  arrange(desc(mean_cin_score))

cat("  CIN scores by cell type:\n")
for (i in seq_len(nrow(cin_by_celltype))) {
  cat(sprintf("    %s: mean CIN = %.3f (n = %d, %.1f%% observation)\n",
              cin_by_celltype$celltype[i],
              cin_by_celltype$mean_cin_score[i],
              cin_by_celltype$n_cells[i],
              cin_by_celltype$pct_observation[i]))
}

cin_summary <- data.frame(
  metric = c("CIN Score", "FGA", "CNV Events", "wGII", "Amp Freq", "Del Freq"),
  mean = c(mean(cin_metrics$cin_score, na.rm = TRUE),
           mean(cin_metrics$fga, na.rm = TRUE),
           mean(cin_metrics$cnv_events, na.rm = TRUE),
           mean(cin_metrics$wgii, na.rm = TRUE),
           mean(cin_metrics$amp_freq, na.rm = TRUE),
           mean(cin_metrics$del_freq, na.rm = TRUE)),
  median = c(median(cin_metrics$cin_score, na.rm = TRUE),
             median(cin_metrics$fga, na.rm = TRUE),
             median(cin_metrics$cnv_events, na.rm = TRUE),
             median(cin_metrics$wgii, na.rm = TRUE),
             median(cin_metrics$amp_freq, na.rm = TRUE),
             median(cin_metrics$del_freq, na.rm = TRUE)),
  sd = c(sd(cin_metrics$cin_score, na.rm = TRUE),
         sd(cin_metrics$fga, na.rm = TRUE),
         sd(cin_metrics$cnv_events, na.rm = TRUE),
         sd(cin_metrics$wgii, na.rm = TRUE),
         sd(cin_metrics$amp_freq, na.rm = TRUE),
         sd(cin_metrics$del_freq, na.rm = TRUE))
)

# ----------------------------------------------------------------------------
# Step 5: Statistical comparison (observation vs reference)
# ----------------------------------------------------------------------------
show_progress("Performing statistical comparisons (observation vs reference)", "5/7")
observation_cells <- cin_metrics[cin_metrics$cnv_group == "observation", ]
reference_cells <- cin_metrics[cin_metrics$cnv_group == "reference", ]

if (nrow(observation_cells) > 0 && nrow(reference_cells) > 0) {
  wilcox_cin <- wilcox.test(observation_cells$cin_score, reference_cells$cin_score)
  wilcox_fga <- wilcox.test(observation_cells$fga, reference_cells$fga)
  cat(sprintf("  CIN Score: observation %.3f vs reference %.3f (p = %.2e)\n",
              mean(observation_cells$cin_score, na.rm = TRUE),
              mean(reference_cells$cin_score, na.rm = TRUE),
              wilcox_cin$p.value))
  cat(sprintf("  FGA: observation %.3f vs reference %.3f (p = %.2e)\n",
              mean(observation_cells$fga, na.rm = TRUE),
              mean(reference_cells$fga, na.rm = TRUE),
              wilcox_fga$p.value))
} else {
  warning("Insufficient cells in either observation or reference group; skipping Wilcoxon test.")
}

# ----------------------------------------------------------------------------
# Step 6: Visualization
# ----------------------------------------------------------------------------
show_progress("Generating CIN visualizations (inferCNV)", "6/7")
palette_groups <- c(
  "observation" = "#D7301F",
  "reference" = "#1B9E77",
  "unknown" = "#999999"
)

p1 <- ggplot(cin_metrics, aes(x = cin_score, fill = cnv_group)) +
  geom_histogram(bins = 60, alpha = 0.75, position = "identity") +
  scale_fill_manual(values = palette_groups, drop = FALSE) +
  labs(title = "CIN Score Distribution (inferCNV ratios)",
       x = "CIN Score (mean |CN ratio - 1|)",
       y = "Cell count",
       fill = "inferCNV group") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, face = "bold"))
ggsave(file.path(output_dir, "cin_score_distribution.pdf"), p1, width = 8, height = 6)

p2 <- ggplot(cin_metrics, aes(x = fga, y = cin_score, color = cnv_group)) +
  geom_point(alpha = 0.6, size = 1.8) +
  scale_color_manual(values = palette_groups, drop = FALSE) +
  labs(title = "Fraction of Genome Altered vs CIN Score",
       x = "FGA (proportion genes with |CN-1| > 0.1)",
       y = "CIN Score",
       color = "inferCNV group") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, face = "bold"))
ggsave(file.path(output_dir, "fga_vs_cin_score.pdf"), p2, width = 8, height = 6)

cin_metrics_long <- cin_metrics %>%
  select(cell, celltype, cnv_group, cin_score, fga, wgii) %>%
  pivot_longer(cols = c(cin_score, fga, wgii), names_to = "metric", values_to = "value")

p3 <- ggplot(cin_metrics_long, aes(x = celltype, y = value, fill = cnv_group)) +
  geom_boxplot(outlier.size = 0.4) +
  facet_wrap(~metric, scales = "free_y", ncol = 1) +
  scale_fill_manual(values = palette_groups, drop = FALSE) +
  labs(title = "CIN Metrics by Cell Type (inferCNV)",
       x = "Cell type",
       y = "Metric value",
       fill = "inferCNV group") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, face = "bold"),
        axis.text.x = element_text(angle = 40, hjust = 1))
ggsave(file.path(output_dir, "cin_metrics_by_celltype.pdf"), p3, width = 10, height = 12)

cor_metrics <- cin_metrics[, c("cin_score", "fga", "cnv_events", "wgii", "amp_freq", "del_freq")]
metric_sds <- apply(cor_metrics, 2, sd, na.rm = TRUE)
if (all(metric_sds > 0 & !is.na(metric_sds))) {
  cor_matrix <- cor(cor_metrics, use = "complete.obs")
  pdf(file.path(output_dir, "cin_metrics_correlation.pdf"), width = 8, height = 7)
  pheatmap(cor_matrix,
           display_numbers = TRUE,
           number_format = "%.2f",
           color = colorRampPalette(c("steelblue", "white", "firebrick3"))(100),
           main = "CIN Metric Correlations (inferCNV)")
  dev.off()
} else {
  cat("  ⚠ Skipping correlation heatmap (zero variance detected).\n")
}

# ----------------------------------------------------------------------------
# Step 7: Persist results
# ----------------------------------------------------------------------------
show_progress("Saving CIN metrics outputs", "7/7")
write.csv(cin_metrics, file.path(output_dir, "cin_metrics_per_cell.csv"), row.names = FALSE)
write.csv(cin_by_celltype, file.path(output_dir, "cin_metrics_by_celltype.csv"), row.names = FALSE)
write.csv(cin_summary, file.path(output_dir, "cin_metrics_summary.csv"), row.names = FALSE)

if (exists("wilcox_cin")) {
  sink(file.path(output_dir, "statistical_tests.txt"))
  cat("CIN Metrics Statistical Tests (inferCNV)\n")
  cat("=======================================\n\n")
  cat("Wilcoxon Test: Observation vs Reference\n")
  cat("---------------------------------------\n")
  cat(sprintf("CIN Score: p = %.2e\n", wilcox_cin$p.value))
  cat(sprintf("FGA: p = %.2e\n", wilcox_fga$p.value))
  cat("\n")
  cat(sprintf("Observation cells: n = %d\n", nrow(observation_cells)))
  cat(sprintf("Reference cells:   n = %d\n", nrow(reference_cells)))
  sink()
}

cin_score_named <- cin_metrics$cin_score
names(cin_score_named) <- cin_metrics$cell
fga_named <- cin_metrics$fga
names(fga_named) <- cin_metrics$cell
wgii_named <- cin_metrics$wgii
names(wgii_named) <- cin_metrics$cell
group_named <- cin_metrics$cnv_group
names(group_named) <- cin_metrics$cell

seurat_obj <- AddMetaData(seurat_obj, cin_score_named, col.name = "cin_score")
seurat_obj <- AddMetaData(seurat_obj, fga_named, col.name = "fga")
seurat_obj <- AddMetaData(seurat_obj, wgii_named, col.name = "wgii")
seurat_obj <- AddMetaData(seurat_obj, group_named, col.name = "infercnv_group")

saveRDS(seurat_obj, file.path(output_dir, "seurat_with_cin_metrics.rds"))

# ----------------------------------------------------------------------------
# Summary
# ----------------------------------------------------------------------------
end_time <- Sys.time()
runtime <- as.numeric(difftime(end_time, start_time, units = "mins"))

cat("\n╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║             CIN Metrics Analysis (inferCNV) Complete!                    ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat(sprintf("Total Runtime: %.2f minutes\n", runtime))
cat(sprintf("Cells analyzed: %d\n", nrow(cin_metrics)))
cat(sprintf("Mean CIN score: %.3f\n", mean(cin_metrics$cin_score, na.rm = TRUE)))
cat(sprintf("Mean FGA:       %.3f (%.1f%%)\n",
            mean(cin_metrics$fga, na.rm = TRUE),
            mean(cin_metrics$fga, na.rm = TRUE) * 100))
cat("Outputs:\n")
cat(sprintf("  %s/cin_metrics_per_cell.csv\n", output_dir))
cat(sprintf("  %s/cin_metrics_by_celltype.csv\n", output_dir))
cat(sprintf("  %s/cin_metrics_summary.csv\n", output_dir))
cat(sprintf("  %s/*.pdf (visualizations)\n", output_dir))
cat(sprintf("  %s/seurat_with_cin_metrics.rds\n", output_dir))
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ CIN metrics analysis based on inferCNV completed.\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")

