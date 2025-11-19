#!/usr/bin/env Rscript
# Destiny: Diffusion Map and Trajectory Inference
# Input: Seurat RDS object
# Output: Diffusion map, pseudotime, and trajectory plots

suppressPackageStartupMessages({
  library(Seurat)
  library(destiny)
  library(dplyr)
  library(ggplot2)
  library(SingleCellExperiment)
})

# ==============================================================================
# Helper Function: Progress Tracking
# ==============================================================================
show_progress <- function(step, total, message) {
  percentage <- round((step / total) * 100)
  cat(sprintf("\n[%d/%d] (%d%%) %s\n", step, total, percentage, message))
  cat(sprintf("Time: %s\n", Sys.time()))
}

# ==============================================================================
# Parse Arguments
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript 08_destiny.R <input.rds> <output_dir> <celltype_column>")
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]

start_time <- Sys.time()

cat("========================================\n")
cat("Destiny: Diffusion Map & Trajectory\n")
cat("========================================\n")
cat(sprintf("Input:         %s\n", input_rds))
cat(sprintf("Output dir:    %s\n", output_dir))
cat(sprintf("Cell type col: %s\n", celltype_col))
cat(sprintf("Start time:    %s\n", start_time))
cat("\n")

# Create output directory
if (!dir.exists(output_dir)) {
  dir.create(output_dir, recursive = TRUE)
}

# ==============================================================================
# 1. Load Data
# ==============================================================================
show_progress(1, 6, "Loading Seurat object...")
seurat_obj <- readRDS(input_rds)
cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))
cat(sprintf("  - Cell types: %d\n", 
            length(unique(seurat_obj@meta.data[[celltype_col]]))))

# ==============================================================================
# 2. Prepare Data for Destiny
# ==============================================================================
show_progress(2, 6, "Preparing data for Destiny...")

# Get normalized data
if ("SCT" %in% names(seurat_obj@assays)) {
  cat("  - Using SCT normalized data\n")
  # For Seurat v5, handle layers
  if (packageVersion("Seurat") >= "5.0.0") {
    # Check if layers slot exists
    if (.hasSlot(seurat_obj@assays$SCT, "layers") && 
        length(seurat_obj@assays$SCT@layers) > 0) {
      cat("  - Joining SCT layers...\n")
      seurat_obj <- JoinLayers(seurat_obj, assay = "SCT")
    }
    expr_matrix <- GetAssayData(seurat_obj, assay = "SCT", layer = "data")
  } else {
    # Seurat v4
    expr_matrix <- GetAssayData(seurat_obj, assay = "SCT", slot = "data")
  }
} else {
  cat("  - Using RNA normalized data\n")
  if (packageVersion("Seurat") >= "5.0.0") {
    # Check if layers slot exists
    if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
        length(seurat_obj@assays$RNA@layers) > 0) {
      cat("  - Joining RNA layers...\n")
      seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
    }
    expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
  } else {
    # Seurat v4
    expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", slot = "data")
  }
}

# Use highly variable genes for diffusion map
if ("SCT" %in% names(seurat_obj@assays)) {
  hvgs <- VariableFeatures(seurat_obj, assay = "SCT")
} else {
  hvgs <- VariableFeatures(seurat_obj, assay = "RNA")
}

if (length(hvgs) == 0) {
  cat("  ! Warning: No HVGs found, using top 2000 genes by variance\n")
  gene_vars <- apply(as.matrix(expr_matrix), 1, var)
  hvgs <- names(sort(gene_vars, decreasing = TRUE)[1:2000])
}

cat(sprintf("  - Using %d highly variable genes\n", length(hvgs)))

# Subset matrix
expr_subset <- t(as.matrix(expr_matrix[hvgs, ]))
cat(sprintf("  - Expression matrix: %d cells x %d genes\n", 
            nrow(expr_subset), ncol(expr_subset)))

# ==============================================================================
# 3. Compute Diffusion Map
# ==============================================================================
show_progress(3, 6, "Computing diffusion map...")
cat("  - This may take several minutes...\n")

# Run destiny
dm <- tryCatch({
  DiffusionMap(
    data = expr_subset,
    sigma = "local",  # Local sigma estimation
    k = 30,           # Number of nearest neighbors
    n_eigs = 10       # Number of eigenvectors to compute
  )
}, error = function(e) {
  cat("  ! Error with local sigma, trying global...\n")
  DiffusionMap(
    data = expr_subset,
    k = 30,
    n_eigs = 10
  )
})

cat(sprintf("  - Eigenvalues computed: %d\n", length(eigenvalues(dm))))
cat("  - Top 5 eigenvalues:\n")
print(head(eigenvalues(dm), 5))

# ==============================================================================
# 4. Add to Seurat Object
# ==============================================================================
show_progress(4, 6, "Adding diffusion components to Seurat...")

# Extract diffusion components
dc_coords <- as.data.frame(eigenvectors(dm))
colnames(dc_coords) <- paste0("DC_", 1:ncol(dc_coords))

# Add to Seurat metadata
for (i in 1:min(10, ncol(dc_coords))) {
  col_name <- paste0("DC_", i)
  seurat_obj@meta.data[[col_name]] <- dc_coords[, i]
}

cat(sprintf("  - Added %d diffusion components\n", 
            min(10, ncol(dc_coords))))

# ==============================================================================
# 5. Pseudotime Estimation
# ==============================================================================
show_progress(5, 6, "Estimating pseudotime...")

# Use DC1 as pseudotime (simplest approach)
# In practice, you might want to use DPT (Diffusion Pseudotime)
pseudotime <- dc_coords$DC_1
pseudotime_norm <- (pseudotime - min(pseudotime)) / 
                   (max(pseudotime) - min(pseudotime))

seurat_obj@meta.data$destiny_pseudotime <- pseudotime_norm

cat(sprintf("  - Pseudotime range: %.3f to %.3f\n", 
            min(pseudotime_norm), max(pseudotime_norm)))

# ==============================================================================
# 6. Visualization and Save
# ==============================================================================
show_progress(6, 6, "Generating visualizations...")

# Save updated Seurat object
saveRDS(seurat_obj, 
        file = file.path(output_dir, "seurat_with_destiny.rds"))
cat("  - Saved: seurat_with_destiny.rds\n")

# Save diffusion map coordinates
write.csv(dc_coords, 
          file = file.path(output_dir, "destiny_diffusion_components.csv"),
          row.names = TRUE)
cat("  - Saved: destiny_diffusion_components.csv\n")

# Save pseudotime
write.csv(data.frame(
  cell = colnames(seurat_obj),
  pseudotime = pseudotime_norm,
  celltype = seurat_obj@meta.data[[celltype_col]]
), file = file.path(output_dir, "destiny_pseudotime.csv"), row.names = FALSE)
cat("  - Saved: destiny_pseudotime.csv\n")

# Visualization 1: Diffusion map colored by cell type
pdf(file.path(output_dir, "destiny_diffusion_map_celltype.pdf"),
    width = 12, height = 10)
plot_df <- data.frame(
  DC1 = dc_coords$DC_1,
  DC2 = dc_coords$DC_2,
  DC3 = dc_coords$DC_3,
  celltype = seurat_obj@meta.data[[celltype_col]]
)

p1 <- ggplot(plot_df, aes(x = DC1, y = DC2, color = celltype)) +
  geom_point(size = 1, alpha = 0.6) +
  labs(title = "Diffusion Map - Colored by Cell Type",
       x = "Diffusion Component 1",
       y = "Diffusion Component 2") +
  theme_minimal() +
  theme(legend.position = "right",
        plot.title = element_text(size = 14, face = "bold"))
print(p1)

p2 <- ggplot(plot_df, aes(x = DC1, y = DC3, color = celltype)) +
  geom_point(size = 1, alpha = 0.6) +
  labs(title = "Diffusion Map (DC1 vs DC3) - Colored by Cell Type",
       x = "Diffusion Component 1",
       y = "Diffusion Component 3") +
  theme_minimal() +
  theme(legend.position = "right",
        plot.title = element_text(size = 14, face = "bold"))
print(p2)

p3 <- ggplot(plot_df, aes(x = DC2, y = DC3, color = celltype)) +
  geom_point(size = 1, alpha = 0.6) +
  labs(title = "Diffusion Map (DC2 vs DC3) - Colored by Cell Type",
       x = "Diffusion Component 2",
       y = "Diffusion Component 3") +
  theme_minimal() +
  theme(legend.position = "right",
        plot.title = element_text(size = 14, face = "bold"))
print(p3)
dev.off()
cat("  - Saved: destiny_diffusion_map_celltype.pdf\n")

# Visualization 2: Diffusion map colored by pseudotime
pdf(file.path(output_dir, "destiny_diffusion_map_pseudotime.pdf"),
    width = 12, height = 10)
plot_df$pseudotime <- pseudotime_norm

p4 <- ggplot(plot_df, aes(x = DC1, y = DC2, color = pseudotime)) +
  geom_point(size = 1, alpha = 0.6) +
  scale_color_viridis_c() +
  labs(title = "Diffusion Map - Colored by Pseudotime",
       x = "Diffusion Component 1",
       y = "Diffusion Component 2",
       color = "Pseudotime") +
  theme_minimal() +
  theme(legend.position = "right",
        plot.title = element_text(size = 14, face = "bold"))
print(p4)

p5 <- ggplot(plot_df, aes(x = DC1, y = DC3, color = pseudotime)) +
  geom_point(size = 1, alpha = 0.6) +
  scale_color_viridis_c() +
  labs(title = "Diffusion Map (DC1 vs DC3) - Colored by Pseudotime",
       x = "Diffusion Component 1",
       y = "Diffusion Component 3",
       color = "Pseudotime") +
  theme_minimal() +
  theme(legend.position = "right",
        plot.title = element_text(size = 14, face = "bold"))
print(p5)
dev.off()
cat("  - Saved: destiny_diffusion_map_pseudotime.pdf\n")

# Visualization 3: Pseudotime distribution by cell type
pdf(file.path(output_dir, "destiny_pseudotime_by_celltype.pdf"),
    width = 12, height = 8)
p6 <- ggplot(plot_df, aes(x = celltype, y = pseudotime, fill = celltype)) +
  geom_violin(alpha = 0.7) +
  geom_boxplot(width = 0.1, fill = "white", alpha = 0.5) +
  labs(title = "Pseudotime Distribution by Cell Type",
       x = "Cell Type",
       y = "Pseudotime") +
  theme_minimal() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
        legend.position = "none",
        plot.title = element_text(size = 14, face = "bold"))
print(p6)
dev.off()
cat("  - Saved: destiny_pseudotime_by_celltype.pdf\n")

# Visualization 4: Eigenvalue scree plot
pdf(file.path(output_dir, "destiny_eigenvalue_scree.pdf"),
    width = 10, height = 6)
eigen_df <- data.frame(
  component = 1:length(eigenvalues(dm)),
  eigenvalue = eigenvalues(dm)
)
p7 <- ggplot(eigen_df, aes(x = component, y = eigenvalue)) +
  geom_line(color = "steelblue", size = 1) +
  geom_point(color = "darkblue", size = 2) +
  labs(title = "Diffusion Map Eigenvalue Scree Plot",
       x = "Diffusion Component",
       y = "Eigenvalue") +
  theme_minimal() +
  theme(plot.title = element_text(size = 14, face = "bold"))
print(p7)
dev.off()
cat("  - Saved: destiny_eigenvalue_scree.pdf\n")

# ==============================================================================
# Summary
# ==============================================================================
end_time <- Sys.time()
elapsed <- difftime(end_time, start_time, units = "mins")

cat("\n========================================\n")
cat("✓ Destiny Analysis Complete\n")
cat("========================================\n")
cat(sprintf("Total cells analyzed: %d\n", ncol(seurat_obj)))
cat(sprintf("Diffusion components: %d\n", ncol(dc_coords)))
cat(sprintf("Cell types: %d\n", 
            length(unique(seurat_obj@meta.data[[celltype_col]]))))
cat(sprintf("\nPseudotime summary:\n"))
cat(sprintf("  - Min: %.3f\n", min(pseudotime_norm)))
cat(sprintf("  - Max: %.3f\n", max(pseudotime_norm)))
cat(sprintf("  - Mean: %.3f\n", mean(pseudotime_norm)))
cat(sprintf("  - Median: %.3f\n", median(pseudotime_norm)))
cat(sprintf("\nElapsed time: %.1f minutes\n", as.numeric(elapsed)))
cat(sprintf("End time: %s\n", end_time))
cat("\n")

