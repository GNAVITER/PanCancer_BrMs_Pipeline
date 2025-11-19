#!/usr/bin/env Rscript
# DoRothEA: Transcription Factor Activity Inference
# Input: Seurat RDS object
# Output: TF activity scores

suppressPackageStartupMessages({
  library(Seurat)
  library(decoupleR)
  library(dplyr)
  library(tidyr)    # For pivot_wider
  library(tibble)
  library(ggplot2)
  library(pheatmap)
  library(RColorBrewer)
})

# ==============================================================================
# Parse Arguments
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript 07_dorothea.R <input.rds> <output_dir> <celltype_column>")
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]

cat("========================================\n")
cat("DoRothEA TF Activity Inference\n")
cat("========================================\n")
cat(sprintf("Input:         %s\n", input_rds))
cat(sprintf("Output dir:    %s\n", output_dir))
cat(sprintf("Cell type col: %s\n", celltype_col))
cat("\n")

# Create output directory
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# ==============================================================================
# 1. Load Seurat Object
# ==============================================================================
cat("[1/4] Loading Seurat object...\n")
seurat_obj <- readRDS(input_rds)

cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# Validate celltype column
if (!celltype_col %in% colnames(seurat_obj@meta.data)) {
  stop(sprintf("Cell type column '%s' not found!", celltype_col))
}

celltype_counts <- table(seurat_obj@meta.data[[celltype_col]])
cat("  - Cell types:\n")
print(celltype_counts)

# ==============================================================================
# 2. Load DoRothEA Regulons
# ==============================================================================
cat("\n[2/4] Loading DoRothEA regulons...\n")

# Get DoRothEA gene sets (human)
# Load from decoupleR (which includes DoRothEA)
dorothea_regulons <- get_dorothea(organism = "human", levels = c("A", "B", "C"))

cat(sprintf("  - Regulons loaded: %d TFs\n", 
            length(unique(dorothea_regulons$source))))
cat(sprintf("  - TF-target interactions: %d\n", nrow(dorothea_regulons)))

# Show confidence levels
cat("  - Confidence levels:\n")
print(table(dorothea_regulons$confidence))

# ==============================================================================
# 3. Run TF Activity Inference
# ==============================================================================
cat("\n[3/4] Computing TF activities...\n")

# Get normalized expression matrix
# Use log-normalized data
DefaultAssay(seurat_obj) <- "RNA"

# Extract expression matrix
if ("data" %in% names(seurat_obj@assays$RNA@layers)) {
  expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
} else {
  # Normalize if needed
  seurat_obj <- NormalizeData(seurat_obj)
  expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
}

# Convert to dense matrix for decoupleR
expr_matrix_dense <- as.matrix(expr_matrix)

cat(sprintf("  - Expression matrix: %d genes x %d cells\n", 
            nrow(expr_matrix_dense), ncol(expr_matrix_dense)))

# Run weighted mean enrichment (VIPER-like algorithm)
tf_activities <- run_wmean(
  mat = expr_matrix_dense,
  net = dorothea_regulons,
  .source = "source",
  .target = "target",
  .mor = "mor",
  times = 100,
  minsize = 5
)

cat(sprintf("  - TF activities computed: %d TFs x %d cells\n",
            length(unique(tf_activities$source)), 
            length(unique(tf_activities$condition))))

# ==============================================================================
# 4. Process and Save Results
# ==============================================================================
cat("\n[4/4] Processing results...\n")

# Convert to wide format
tf_activities_wide <- tf_activities %>%
  filter(statistic == "norm_wmean") %>%
  select(source, condition, score) %>%
  pivot_wider(
    names_from = condition,
    values_from = score,
    values_fill = 0
  ) %>%
  column_to_rownames("source")

cat(sprintf("  - TF activity matrix: %d TFs x %d cells\n", 
            nrow(tf_activities_wide), ncol(tf_activities_wide)))

# Add to Seurat object as assay
tf_assay <- CreateAssayObject(data = as.matrix(tf_activities_wide))
seurat_obj[["TF"]] <- tf_assay

# Calculate mean TF activity per cell type
DefaultAssay(seurat_obj) <- "TF"
Idents(seurat_obj) <- celltype_col

tf_activity_by_celltype <- AverageExpression(
  seurat_obj,
  assays = "TF",
  group.by = celltype_col
)$TF

cat(sprintf("  - TF activity per cell type: %d TFs x %d cell types\n",
            nrow(tf_activity_by_celltype), ncol(tf_activity_by_celltype)))

# ==============================================================================
# Save Results
# ==============================================================================
cat("\nSaving results...\n")

# Save updated Seurat object with TF activities
saveRDS(seurat_obj, file = file.path(output_dir, "seurat_with_tf_activity.rds"))
cat("  - Saved: seurat_with_tf_activity.rds\n")

# Save TF activity matrix
write.csv(
  tf_activities_wide,
  file = file.path(output_dir, "tf_activity_matrix.csv")
)
cat("  - Saved: tf_activity_matrix.csv\n")

# Save TF activity by cell type
write.csv(
  tf_activity_by_celltype,
  file = file.path(output_dir, "tf_activity_by_celltype.csv")
)
cat("  - Saved: tf_activity_by_celltype.csv\n")

# Save top TFs per cell type
top_tfs_per_celltype <- lapply(colnames(tf_activity_by_celltype), function(ct) {
  tf_activity_by_celltype[, ct, drop = FALSE] %>%
    as.data.frame() %>%
    rownames_to_column("TF") %>%
    arrange(desc(.[[2]])) %>%
    head(20) %>%
    mutate(celltype = ct)
}) %>% bind_rows()

write.csv(
  top_tfs_per_celltype,
  file = file.path(output_dir, "top_tfs_per_celltype.csv"),
  row.names = FALSE
)
cat("  - Saved: top_tfs_per_celltype.csv\n")

# ==============================================================================
# Visualizations
# ==============================================================================
cat("\nGenerating visualizations...\n")

# 1. Heatmap of top TFs
# Select top variable TFs
tf_var <- apply(tf_activity_by_celltype, 1, var)
top_tfs <- names(sort(tf_var, decreasing = TRUE))[1:min(50, length(tf_var))]

pdf(file.path(output_dir, "dorothea_tf_heatmap.pdf"), width = 10, height = 12)
pheatmap(
  tf_activity_by_celltype[top_tfs, ],
  scale = "row",
  color = colorRampPalette(rev(brewer.pal(11, "RdBu")))(100),
  main = "Top 50 Variable TF Activities by Cell Type",
  fontsize = 8,
  cluster_cols = TRUE,
  cluster_rows = TRUE
)
dev.off()
cat("  - Saved: dorothea_tf_heatmap.pdf\n")

# 2. UMAP with top TF activities
DefaultAssay(seurat_obj) <- "TF"

# Select 4 interesting TFs for visualization
interesting_tfs <- head(names(sort(tf_var, decreasing = TRUE)), 4)

pdf(file.path(output_dir, "dorothea_tf_umap.pdf"), width = 12, height = 10)
FeaturePlot(
  seurat_obj,
  features = interesting_tfs,
  ncol = 2,
  reduction = "umap"
)
dev.off()
cat("  - Saved: dorothea_tf_umap.pdf\n")

# 3. Violin plots of top TFs
tryCatch({
  pdf(file.path(output_dir, "dorothea_tf_violin.pdf"), width = 14, height = 10)
  VlnPlot(
    seurat_obj,
    features = interesting_tfs,
    ncol = 2,
    pt.size = 0
  )
  dev.off()
  cat("  - Saved: dorothea_tf_violin.pdf\n")
}, error = function(e) {
  # Close PDF device if it's open
  if (length(dev.list()) > 0) dev.off()
  cat("  ! Warning: Violin plot generation failed:", conditionMessage(e), "\n")
  cat("  ! This is not critical - all core results are saved.\n")
})

# ==============================================================================
# Summary
# ==============================================================================
cat("\n========================================\n")
cat("✓ DoRothEA Analysis Complete\n")
cat("========================================\n")
cat(sprintf("Total TFs analyzed: %d\n", nrow(tf_activities_wide)))
cat(sprintf("Cell types: %d\n", ncol(tf_activity_by_celltype)))
cat("\n")

# Print top 5 most variable TFs
cat("Top 5 most variable TFs:\n")
print(head(names(sort(tf_var, decreasing = TRUE)), 5))
cat("\n")

