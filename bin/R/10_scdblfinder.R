#!/usr/bin/env Rscript
# ============================================================================
# scDblFinder - Doublet Detection (Seurat v5 Compatible)
# ============================================================================
# Description:
#   - Detects and removes doublets using scDblFinder
#   - Native support for Seurat v5
#   - Faster and more accurate than DoubletFinder
#   - Based on machine learning approach
# ============================================================================

# ============================================================================
# CRITICAL PERFORMANCE OPTIMIZATION: Install glmGamPoi
# ============================================================================
# glmGamPoi makes SCTransform 5-10x faster!
cat("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("⚡ Performance Optimization: Checking glmGamPoi\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

if (!requireNamespace("glmGamPoi", quietly = TRUE)) {
  cat("Installing glmGamPoi for 5-10x faster SCTransform...\n")
  BiocManager::install("glmGamPoi", update = FALSE, ask = FALSE, quiet = TRUE)
  cat("✅ glmGamPoi installed successfully!\n\n")
} else {
  cat("✅ glmGamPoi already installed (version: ", 
      as.character(packageVersion("glmGamPoi")), ")\n\n")
}

# ============================================================================
# Load Libraries
# ============================================================================
suppressPackageStartupMessages({
  library(Seurat)
  library(scDblFinder)
  library(SingleCellExperiment)
  library(ggplot2)
  library(dplyr)
})

# ============================================================================
# Helper Function: Progress Indicator
# ============================================================================
show_progress <- function(message, start_time = NULL) {
  if (!is.null(start_time)) {
    elapsed <- round(difftime(Sys.time(), start_time, units = "secs"), 1)
    cat(sprintf("\n✅ %s [Elapsed: %s seconds]\n", message, elapsed))
  } else {
    cat(sprintf("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"))
    cat(sprintf("▶ %s\n", message))
    cat(sprintf("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n"))
  }
}

# ============================================================================
# Parameters
# ============================================================================
input_rds <- "results/test_output/seurat_qc.rds"
output_dir <- "results/scdblfinder_output"
output_rds <- file.path(output_dir, "seurat_filtered.rds")

# Create output directory
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# ============================================================================
# Overall Timer
# ============================================================================
overall_start <- Sys.time()
cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║           scDblFinder - Doublet Detection Analysis                       ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat(sprintf("Start Time: %s\n", format(overall_start, "%Y-%m-%d %H:%M:%S")))
cat(sprintf("Input: %s\n", input_rds))
cat(sprintf("Output: %s\n\n", output_dir))

# ============================================================================
# Step 1: Load Seurat Object
# ============================================================================
show_progress("Step 1/6: Loading Seurat Object")
step_start <- Sys.time()

seurat_obj <- readRDS(input_rds)
cat(sprintf("  Cells: %d\n", ncol(seurat_obj)))
cat(sprintf("  Genes: %d\n", nrow(seurat_obj)))
cat(sprintf("  Assays: %s\n", paste(names(seurat_obj@assays), collapse=", ")))

show_progress("Seurat object loaded", step_start)

# ============================================================================
# Step 2: Convert to SingleCellExperiment
# ============================================================================
show_progress("Step 2/6: Converting to SingleCellExperiment")
step_start <- Sys.time()

# Use RNA assay for doublet detection
DefaultAssay(seurat_obj) <- "RNA"

# Handle Seurat v5 layers if needed
if (packageVersion("Seurat") >= "5.0.0") {
  if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
      length(seurat_obj@assays$RNA@layers) > 0) {
    cat("  Joining RNA layers for Seurat v5...\n")
    seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
  }
}

# Convert to SingleCellExperiment
sce <- as.SingleCellExperiment(seurat_obj, assay = "RNA")

cat(sprintf("  SCE dimensions: %d genes x %d cells\n", nrow(sce), ncol(sce)))

show_progress("Conversion complete", step_start)

# ============================================================================
# Step 3: Run scDblFinder
# ============================================================================
show_progress("Step 3/6: Running scDblFinder")
step_start <- Sys.time()

cat("  This may take 2-5 minutes...\n")

# Run scDblFinder
sce <- scDblFinder(
  sce,
  samples = NULL,  # Single sample
  clusters = TRUE, # Use clusters
  returnType = "sce",
  verbose = TRUE
)

show_progress("scDblFinder complete", step_start)

# ============================================================================
# Step 4: Extract Results and Add to Seurat
# ============================================================================
show_progress("Step 4/6: Extracting Results")
step_start <- Sys.time()

# Get doublet scores and classifications
doublet_score <- sce$scDblFinder.score
doublet_class <- sce$scDblFinder.class

# Add to Seurat object
seurat_obj$scDblFinder.score <- doublet_score
seurat_obj$scDblFinder.class <- doublet_class

# Count doublets
n_doublets <- sum(doublet_class == "doublet")
n_singlets <- sum(doublet_class == "singlet")
doublet_rate <- n_doublets / ncol(seurat_obj) * 100

cat(sprintf("  Total cells: %d\n", ncol(seurat_obj)))
cat(sprintf("  Singlets: %d (%.1f%%)\n", n_singlets, n_singlets/ncol(seurat_obj)*100))
cat(sprintf("  Doublets: %d (%.1f%%)\n", n_doublets, doublet_rate))

show_progress("Results extracted", step_start)

# ============================================================================
# Step 5: Generate Visualizations
# ============================================================================
show_progress("Step 5/6: Generating Visualizations")
step_start <- Sys.time()

pdf(file.path(output_dir, "scdblfinder_results.pdf"), width = 14, height = 10)

# 1. UMAP colored by doublet classification
p1 <- DimPlot(seurat_obj, 
              reduction = "umap", 
              group.by = "scDblFinder.class",
              cols = c("singlet" = "#377EB8", "doublet" = "#E41A1C"),
              pt.size = 0.5) +
  ggtitle(sprintf("Doublet Detection by scDblFinder\n%d doublets (%.1f%%)", 
                  n_doublets, doublet_rate)) +
  theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"),
        legend.position = "right")
print(p1)

# 2. UMAP colored by doublet score
p2 <- FeaturePlot(seurat_obj, 
                  features = "scDblFinder.score",
                  reduction = "umap",
                  pt.size = 0.5) +
  scale_color_viridis_c(option = "plasma") +
  ggtitle("Doublet Score Distribution") +
  theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"))
print(p2)

# 3. Doublet score distribution (density plot)
p3 <- ggplot(seurat_obj@meta.data, aes(x = scDblFinder.score, fill = scDblFinder.class)) +
  geom_density(alpha = 0.6) +
  scale_fill_manual(values = c("singlet" = "#377EB8", "doublet" = "#E41A1C")) +
  labs(title = "Doublet Score Distribution",
       x = "scDblFinder Score",
       y = "Density",
       fill = "Classification") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"),
        legend.position = "right")
print(p3)

# 4. Doublet score by cluster (with error handling)
if ("seurat_clusters" %in% colnames(seurat_obj@meta.data)) {
  tryCatch({
    p4 <- VlnPlot(seurat_obj, 
                  features = "scDblFinder.score",
                  group.by = "seurat_clusters",
                  pt.size = 0.1) +
      ggtitle("Doublet Score by Cluster") +
      theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"),
            axis.text.x = element_text(angle = 0))
    print(p4)
  }, error = function(e) {
    cat("  ⚠️  VlnPlot failed (known Seurat v5 issue), skipping...\n")
    # Alternative: manual violin plot
    p4 <- ggplot(seurat_obj@meta.data, 
                 aes(x = seurat_clusters, y = scDblFinder.score, fill = seurat_clusters)) +
      geom_violin(trim = FALSE, scale = "width") +
      geom_boxplot(width = 0.1, outlier.shape = NA) +
      labs(title = "Doublet Score by Cluster",
           x = "Cluster",
           y = "scDblFinder Score") +
      theme_classic() +
      theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"),
            legend.position = "none")
    print(p4)
  })
}

# 5. Doublet proportion by cluster
if ("seurat_clusters" %in% colnames(seurat_obj@meta.data)) {
  doublet_by_cluster <- seurat_obj@meta.data %>%
    group_by(seurat_clusters, scDblFinder.class) %>%
    summarize(count = n(), .groups = "drop") %>%
    group_by(seurat_clusters) %>%
    mutate(proportion = count / sum(count) * 100)
  
  p5 <- ggplot(doublet_by_cluster, aes(x = seurat_clusters, y = proportion, fill = scDblFinder.class)) +
    geom_bar(stat = "identity") +
    scale_fill_manual(values = c("singlet" = "#377EB8", "doublet" = "#E41A1C")) +
    labs(title = "Doublet Proportion by Cluster",
         x = "Cluster",
         y = "Proportion (%)",
         fill = "Classification") +
    theme_classic() +
    theme(plot.title = element_text(hjust = 0.5, size = 16, face = "bold"),
          axis.text.x = element_text(angle = 45, hjust = 1))
  print(p5)
}

# 6. Summary bar plot
summary_data <- data.frame(
  Category = c("Singlets", "Doublets"),
  Count = c(n_singlets, n_doublets),
  Percentage = c(n_singlets/ncol(seurat_obj)*100, doublet_rate)
)

p6 <- ggplot(summary_data, aes(x = Category, y = Count, fill = Category)) +
  geom_bar(stat = "identity", width = 0.6) +
  geom_text(aes(label = sprintf("%d\n(%.1f%%)", Count, Percentage)),
            vjust = -0.5, size = 6, fontface = "bold") +
  scale_fill_manual(values = c("Singlets" = "#377EB8", "Doublets" = "#E41A1C")) +
  labs(title = "Doublet Detection Summary",
       x = "",
       y = "Number of Cells") +
  theme_classic() +
  theme(plot.title = element_text(hjust = 0.5, size = 18, face = "bold"),
        axis.text.x = element_text(size = 14, face = "bold"),
        axis.text.y = element_text(size = 12),
        legend.position = "none") +
  ylim(0, max(summary_data$Count) * 1.15)
print(p6)

dev.off()

cat(sprintf("  Saved: %s\n", file.path(output_dir, "scdblfinder_results.pdf")))

show_progress("Visualizations complete", step_start)

# ============================================================================
# Step 6: Save Results
# ============================================================================
show_progress("Step 6/6: Saving Results")
step_start <- Sys.time()

# Save filtered object (singlets only)
seurat_filtered <- subset(seurat_obj, subset = scDblFinder.class == "singlet")
saveRDS(seurat_filtered, output_rds)
cat(sprintf("  Filtered object saved: %s\n", output_rds))
cat(sprintf("  Cells after filtering: %d\n", ncol(seurat_filtered)))

# Save full object with doublet annotations
saveRDS(seurat_obj, file.path(output_dir, "seurat_with_doublets.rds"))
cat(sprintf("  Full object (with doublets) saved: %s\n", 
            file.path(output_dir, "seurat_with_doublets.rds")))

# Save doublet detection results as CSV
doublet_results <- data.frame(
  cell_barcode = colnames(seurat_obj),
  scDblFinder_score = seurat_obj$scDblFinder.score,
  scDblFinder_class = seurat_obj$scDblFinder.class,
  cluster = seurat_obj$seurat_clusters,
  row.names = NULL
)
write.csv(doublet_results, 
          file.path(output_dir, "doublet_results.csv"),
          row.names = FALSE)
cat(sprintf("  Results table saved: %s\n", 
            file.path(output_dir, "doublet_results.csv")))

show_progress("All results saved", step_start)

# ============================================================================
# Final Summary
# ============================================================================
overall_elapsed <- round(difftime(Sys.time(), overall_start, units = "mins"), 2)

cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║                    scDblFinder Analysis Complete!                        ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("scDblFinder Summary\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")
cat(sprintf("Total Runtime:        %.2f minutes\n", overall_elapsed))
cat(sprintf("Input Cells:          %d\n", ncol(seurat_obj)))
cat(sprintf("Detected Doublets:    %d (%.1f%%)\n", n_doublets, doublet_rate))
cat(sprintf("Remaining Singlets:   %d (%.1f%%)\n", n_singlets, n_singlets/ncol(seurat_obj)*100))
cat("\n")
cat("Output Files:\n")
cat(sprintf("  - Filtered RDS:     %s\n", output_rds))
cat(sprintf("  - Full RDS:         %s\n", file.path(output_dir, "seurat_with_doublets.rds")))
cat(sprintf("  - Results CSV:      %s\n", file.path(output_dir, "doublet_results.csv")))
cat(sprintf("  - Visualizations:   %s\n", file.path(output_dir, "scdblfinder_results.pdf")))
cat("\n")

# Print cluster-wise doublet rates if available
if ("seurat_clusters" %in% colnames(seurat_obj@meta.data)) {
  cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
  cat("Doublet Rate by Cluster\n")
  cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")
  
  cluster_summary <- seurat_obj@meta.data %>%
    group_by(seurat_clusters) %>%
    summarize(
      total = n(),
      doublets = sum(scDblFinder.class == "doublet"),
      doublet_rate = doublets / total * 100,
      .groups = "drop"
    ) %>%
    arrange(desc(doublet_rate))
  
  for (i in 1:nrow(cluster_summary)) {
    cat(sprintf("  Cluster %s: %d/%d (%.1f%%) doublets\n",
                cluster_summary$seurat_clusters[i],
                cluster_summary$doublets[i],
                cluster_summary$total[i],
                cluster_summary$doublet_rate[i]))
  }
  cat("\n")
}

cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ scDblFinder analysis complete!\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

