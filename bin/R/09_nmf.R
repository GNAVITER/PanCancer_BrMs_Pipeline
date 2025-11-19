#!/usr/bin/env Rscript
#
# NMF Analysis - Non-negative Matrix Factorization
# Discovers meta-programs and gene modules
#

suppressPackageStartupMessages({
  library(Seurat)
  library(NMF)
  library(RcppML)
  library(Matrix)
  library(ggplot2)
  library(pheatmap)
  library(RColorBrewer)
  library(dplyr)
  library(tibble)
})

# Helper function for progress tracking
show_progress <- function(step, message) {
  timestamp <- format(Sys.time(), "%H:%M:%S")
  cat(sprintf("\n[%s] %s: %s\n", timestamp, step, message))
  flush.console()
}

# ============================================================================
# Setup
# ============================================================================
show_progress("SETUP", "Starting NMF analysis")

# Input/Output paths
input_rds <- "results/test_output/seurat_qc.rds"
output_dir <- "results/nmf_output"
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# Load Seurat object
show_progress("LOAD", "Loading Seurat object")
seurat_obj <- readRDS(input_rds)
show_progress("LOAD", sprintf("Loaded %d cells x %d genes", 
                              ncol(seurat_obj), nrow(seurat_obj)))

# ============================================================================
# Prepare Expression Matrix
# ============================================================================
show_progress("PREPARE", "Extracting normalized expression matrix")

# Get normalized data (SCT or RNA)
if ("SCT" %in% names(seurat_obj@assays)) {
  show_progress("PREPARE", "Using SCT normalized data")
  DefaultAssay(seurat_obj) <- "SCT"
  if (packageVersion("Seurat") >= "5.0.0") {
    # Check if layers slot exists
    if (.hasSlot(seurat_obj@assays$SCT, "layers") && 
        length(seurat_obj@assays$SCT@layers) > 0) {
      seurat_obj <- JoinLayers(seurat_obj, assay = "SCT")
    }
    expr_matrix <- GetAssayData(seurat_obj, assay = "SCT", layer = "data")
  } else {
    expr_matrix <- GetAssayData(seurat_obj, assay = "SCT", slot = "data")
  }
} else {
  show_progress("PREPARE", "Using RNA normalized data")
  DefaultAssay(seurat_obj) <- "RNA"
  if (packageVersion("Seurat") >= "5.0.0") {
    # Check if layers slot exists
    if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
        length(seurat_obj@assays$RNA@layers) > 0) {
      seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
    }
    expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
  } else {
    expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", slot = "data")
  }
}

show_progress("PREPARE", sprintf("Expression matrix: %d genes x %d cells", 
                                  nrow(expr_matrix), ncol(expr_matrix)))

# Select highly variable genes
show_progress("PREPARE", "Selecting top 2000 highly variable genes")
if ("SCT" %in% names(seurat_obj@assays)) {
  hvgs <- VariableFeatures(seurat_obj, assay = "SCT")
} else {
  hvgs <- VariableFeatures(seurat_obj, assay = "RNA")
}

if (length(hvgs) > 2000) {
  hvgs <- hvgs[1:2000]
}

expr_matrix_hvg <- expr_matrix[hvgs, ]
show_progress("PREPARE", sprintf("Using %d HVGs", length(hvgs)))

# Convert to dense matrix (NMF requires dense)
show_progress("PREPARE", "Converting to dense matrix (may take a moment)...")
expr_dense <- as.matrix(expr_matrix_hvg)

# Ensure non-negative (NMF requirement)
expr_dense[expr_dense < 0] <- 0

# ============================================================================
# Determine Optimal Rank
# ============================================================================
show_progress("RANK", "Testing different ranks (k=4 to k=12)")

# Test ranks
test_ranks <- 4:12
rank_metrics <- list()

for (k in test_ranks) {
  show_progress("RANK", sprintf("Testing rank k=%d", k))
  
  # Run NMF with RcppML (faster)
  nmf_result <- RcppML::nmf(
    A = expr_dense,
    k = k,
    tol = 1e-4,
    maxit = 100,
    verbose = FALSE,
    seed = 42
  )
  
  # Calculate metrics
  W <- nmf_result$w
  H <- nmf_result$h
  reconstruction <- W %*% H
  
  # Frobenius norm of residual
  residual <- expr_dense - reconstruction
  frobenius_norm <- norm(residual, type = "F")
  
  # Sparsity
  sparsity_W <- sum(W == 0) / length(W)
  sparsity_H <- sum(H == 0) / length(H)
  
  rank_metrics[[as.character(k)]] <- list(
    rank = k,
    frobenius = frobenius_norm,
    sparsity_W = sparsity_W,
    sparsity_H = sparsity_H
  )
  
  show_progress("RANK", sprintf("  Frobenius norm: %.2f, Sparsity: W=%.2f%%, H=%.2f%%", 
                                 frobenius_norm, sparsity_W*100, sparsity_H*100))
}

# Convert to dataframe
rank_df <- data.frame(
  rank = sapply(rank_metrics, function(x) x$rank),
  frobenius = sapply(rank_metrics, function(x) x$frobenius),
  sparsity_W = sapply(rank_metrics, function(x) x$sparsity_W),
  sparsity_H = sapply(rank_metrics, function(x) x$sparsity_H)
)

# Save rank selection plot
pdf(file.path(output_dir, "nmf_rank_selection.pdf"), width = 12, height = 5)
par(mfrow = c(1, 2))

# Plot 1: Frobenius norm (elbow plot)
plot(rank_df$rank, rank_df$frobenius, type = "b", pch = 19, col = "steelblue",
     xlab = "Rank (k)", ylab = "Frobenius Norm of Residual",
     main = "NMF Rank Selection: Reconstruction Error", las = 1)
grid()

# Plot 2: Sparsity
plot(rank_df$rank, rank_df$sparsity_W, type = "b", pch = 19, col = "darkgreen",
     xlab = "Rank (k)", ylab = "Sparsity",
     main = "NMF Rank Selection: Sparsity", ylim = c(0, max(c(rank_df$sparsity_W, rank_df$sparsity_H))),
     las = 1)
lines(rank_df$rank, rank_df$sparsity_H, type = "b", pch = 17, col = "darkorange")
legend("topright", legend = c("W (genes)", "H (cells)"), col = c("darkgreen", "darkorange"),
       pch = c(19, 17), lty = 1)
grid()

dev.off()

# Select optimal rank (k=8 as a balanced choice)
optimal_k <- 8
show_progress("RANK", sprintf("Selected optimal rank: k=%d", optimal_k))

# ============================================================================
# Run Final NMF
# ============================================================================
show_progress("NMF", sprintf("Running NMF with k=%d (final)", optimal_k))

nmf_final <- RcppML::nmf(
  A = expr_dense,
  k = optimal_k,
  tol = 1e-5,
  maxit = 200,
  verbose = TRUE,
  seed = 42
)

W_final <- nmf_final$w  # Genes x Programs
H_final <- nmf_final$h  # Programs x Cells

rownames(W_final) <- hvgs
colnames(W_final) <- paste0("MP", 1:optimal_k)
rownames(H_final) <- paste0("MP", 1:optimal_k)
colnames(H_final) <- colnames(expr_dense)

show_progress("NMF", "NMF factorization complete")

# Save matrices
write.csv(W_final, file.path(output_dir, "nmf_W_genes.csv"))
write.csv(H_final, file.path(output_dir, "nmf_H_cells.csv"))
show_progress("SAVE", "Saved W and H matrices")

# ============================================================================
# Add to Seurat Object
# ============================================================================
show_progress("SEURAT", "Adding NMF results to Seurat object")

# Add meta-program scores to Seurat
nmf_scores <- t(H_final)
seurat_obj@meta.data <- cbind(seurat_obj@meta.data, nmf_scores)

# Assign dominant program
dominant_program <- apply(H_final, 2, which.max)
seurat_obj$dominant_metaprogram <- paste0("MP", dominant_program)

# ============================================================================
# Identify Top Genes per Program
# ============================================================================
show_progress("MARKERS", "Identifying top genes for each meta-program")

top_genes_list <- list()
n_top <- 50

for (i in 1:optimal_k) {
  program_name <- paste0("MP", i)
  gene_weights <- W_final[, i]
  top_genes <- names(sort(gene_weights, decreasing = TRUE)[1:n_top])
  top_genes_list[[program_name]] <- top_genes
  
  show_progress("MARKERS", sprintf("  %s: %s, %s, %s, ...", 
                                   program_name, top_genes[1], top_genes[2], top_genes[3]))
}

# Save top genes
top_genes_df <- data.frame(
  Program = rep(names(top_genes_list), each = n_top),
  Rank = rep(1:n_top, times = optimal_k),
  Gene = unlist(top_genes_list)
)
write.csv(top_genes_df, file.path(output_dir, "nmf_top_genes.csv"), row.names = FALSE)

# ============================================================================
# Visualization 1: Heatmap of W matrix (top genes)
# ============================================================================
show_progress("VIZ", "Creating heatmap of top genes per program")

# Get top 20 genes per program for heatmap
top20_per_program <- lapply(1:optimal_k, function(i) {
  gene_weights <- W_final[, i]
  names(sort(gene_weights, decreasing = TRUE)[1:20])
})
genes_for_heatmap <- unique(unlist(top20_per_program))

W_heatmap <- W_final[genes_for_heatmap, ]

# Normalize by row for better visualization
W_heatmap_scaled <- t(scale(t(W_heatmap)))

pdf(file.path(output_dir, "nmf_heatmap_top_genes.pdf"), width = 10, height = 16)
pheatmap(
  W_heatmap_scaled,
  color = colorRampPalette(c("navy", "white", "firebrick3"))(100),
  cluster_rows = TRUE,
  cluster_cols = FALSE,
  show_rownames = TRUE,
  show_colnames = TRUE,
  fontsize_row = 6,
  fontsize_col = 10,
  main = "Top Genes per Meta-Program (Scaled)",
  angle_col = 0
)
dev.off()

# ============================================================================
# Visualization 2: UMAP colored by meta-programs
# ============================================================================
show_progress("VIZ", "Creating UMAP plots colored by meta-program activity")

pdf(file.path(output_dir, "nmf_umap_programs.pdf"), width = 18, height = 12)
FeaturePlot(
  seurat_obj,
  features = paste0("MP", 1:optimal_k),
  ncol = 4,
  pt.size = 0.5,
  order = TRUE,
  cols = c("lightgrey", "red")
) 
dev.off()

# ============================================================================
# Visualization 3: Dominant program per cell
# ============================================================================
show_progress("VIZ", "Creating UMAP colored by dominant meta-program")

# Set colors
program_colors <- brewer.pal(optimal_k, "Set1")
names(program_colors) <- paste0("MP", 1:optimal_k)

pdf(file.path(output_dir, "nmf_umap_dominant.pdf"), width = 12, height = 10)
DimPlot(
  seurat_obj,
  group.by = "dominant_metaprogram",
  cols = program_colors,
  pt.size = 0.8,
  label = TRUE,
  label.size = 5,
  repel = TRUE
) +
  ggtitle("Dominant Meta-Program per Cell") +
  theme(plot.title = element_text(hjust = 0.5, face = "bold", size = 16))
dev.off()

# ============================================================================
# Visualization 4: Program activity by cell type
# ============================================================================
show_progress("VIZ", "Creating heatmap of program activity by cell type")

if ("celltype_major" %in% colnames(seurat_obj@meta.data)) {
  # Calculate mean program activity per cell type
  celltype_col <- "celltype_major"
  program_cols <- paste0("MP", 1:optimal_k)
  
  mean_activity <- seurat_obj@meta.data %>%
    dplyr::select(all_of(c(celltype_col, program_cols))) %>%
    group_by(across(all_of(celltype_col))) %>%
    summarise(across(all_of(program_cols), mean), .groups = "drop") %>%
    tibble::column_to_rownames(celltype_col)
  
  # Scale by column (program)
  mean_activity_scaled <- scale(mean_activity)
  
  pdf(file.path(output_dir, "nmf_heatmap_celltype.pdf"), width = 10, height = 8)
  pheatmap(
    t(mean_activity_scaled),
    color = colorRampPalette(c("navy", "white", "firebrick3"))(100),
    cluster_rows = TRUE,
    cluster_cols = TRUE,
    show_rownames = TRUE,
    show_colnames = TRUE,
    fontsize_row = 10,
    fontsize_col = 10,
    main = "Meta-Program Activity by Cell Type (Scaled)",
    angle_col = 45
  )
  dev.off()
}

# ============================================================================
# Visualization 5: Violin plots
# ============================================================================
show_progress("VIZ", "Creating violin plots of program activity")

if ("celltype_major" %in% colnames(seurat_obj@meta.data)) {
  tryCatch({
    pdf(file.path(output_dir, "nmf_violin_programs.pdf"), width = 20, height = 12)
    VlnPlot(
      seurat_obj,
      features = paste0("MP", 1:optimal_k),
      group.by = "celltype_major",
      ncol = 4,
      pt.size = 0
    )
    dev.off()
    show_progress("VIZ", "Saved violin plots")
  }, error = function(e) {
    dev.off() # Close any open devices
    show_progress("VIZ", "Warning: Violin plot failed (Seurat internal error), skipping")
  })
}

# ============================================================================
# Save Updated Seurat Object
# ============================================================================
show_progress("SAVE", "Saving updated Seurat object with NMF results")
saveRDS(seurat_obj, file.path(output_dir, "seurat_with_nmf.rds"))

# ============================================================================
# Summary
# ============================================================================
show_progress("DONE", "NMF analysis complete!")
cat("\n")
cat("═══════════════════════════════════════════════════════════════\n")
cat("NMF Analysis Summary\n")
cat("═══════════════════════════════════════════════════════════════\n")
cat(sprintf("  Optimal rank: k=%d meta-programs\n", optimal_k))
cat(sprintf("  Genes analyzed: %d HVGs\n", length(hvgs)))
cat(sprintf("  Cells analyzed: %d\n", ncol(expr_dense)))
cat("\n")
cat("Output files:\n")
cat("  - nmf_rank_selection.pdf (rank selection plots)\n")
cat("  - nmf_W_genes.csv (gene weights)\n")
cat("  - nmf_H_cells.csv (cell scores)\n")
cat("  - nmf_top_genes.csv (top 50 genes per program)\n")
cat("  - nmf_heatmap_top_genes.pdf (gene heatmap)\n")
cat("  - nmf_umap_programs.pdf (UMAP by each program)\n")
cat("  - nmf_umap_dominant.pdf (dominant program)\n")
cat("  - nmf_heatmap_celltype.pdf (program x cell type)\n")
cat("  - nmf_violin_programs.pdf (violin plots)\n")
cat("  - seurat_with_nmf.rds (updated Seurat object)\n")
cat("═══════════════════════════════════════════════════════════════\n")
cat("\n")

