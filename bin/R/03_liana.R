#!/usr/bin/env Rscript
# LIANA: Multi-method Cell-Cell Communication Inference
# Input: Seurat RDS object
# Output: LIANA results (CSV + RDS)

suppressPackageStartupMessages({
  library(Seurat)
  library(liana)
  library(dplyr)
  library(ggplot2)
  library(tibble)
  library(stringr)
})

# ==============================================================================
# Parse Arguments
# ==============================================================================
args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 3) {
  stop("Usage: Rscript 03_liana.R <input.rds> <output_dir> <celltype_column>")
}

input_rds <- args[1]
output_dir <- args[2]
celltype_col <- args[3]  # e.g., "celltype_major"

cat("========================================\n")
cat("LIANA Cell-Cell Communication Analysis\n")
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
cat("[1/5] Loading Seurat object...\n")
seurat_obj <- readRDS(input_rds)

cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# Check if celltype column exists
if (!celltype_col %in% colnames(seurat_obj@meta.data)) {
  stop(sprintf("Cell type column '%s' not found in metadata!", celltype_col))
}

# Get cell type counts
celltype_counts <- table(seurat_obj@meta.data[[celltype_col]])
cat("  - Cell types:\n")
print(celltype_counts)

# ==============================================================================
# 2. Prepare Data for LIANA
# ==============================================================================
cat("\n[2/5] Preparing data for LIANA...\n")

# Check Seurat version
seurat_version <- packageVersion("Seurat")
cat(sprintf("  - Seurat version: %s\n", seurat_version))

# LIANA expects Seurat object with cell type in 'ident' or specific column
# Set active identity to cell type
Idents(seurat_obj) <- celltype_col

# Handle Seurat v5 layer system
if (seurat_version >= "5.0.0") {
  cat("  - Detected Seurat v5, handling layers...\n")
  
  # Check available assays
  available_assays <- names(seurat_obj@assays)
  cat(sprintf("  - Available assays: %s\n", paste(available_assays, collapse = ", ")))
  
  # Join layers if RNA assay has multiple layers
  if ("RNA" %in% available_assays) {
    if (length(seurat_obj@assays$RNA@layers) > 0) {
      cat("  - Joining RNA layers...\n")
      seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
    }
  }
  
  # Ensure normalized data is available
  if (!"data" %in% names(seurat_obj@assays$RNA@layers)) {
    cat("  - Normalizing data...\n")
    seurat_obj <- NormalizeData(seurat_obj, assay = "RNA")
  }
} else {
  # Seurat v4
  if (!"data" %in% slotNames(seurat_obj@assays$RNA)) {
    cat("  - Normalizing data...\n")
    seurat_obj <- NormalizeData(seurat_obj)
  }
}

cat("  ✓ Data prepared\n")

# ==============================================================================
# 3. Run LIANA (Multi-method)
# ==============================================================================
cat("\n[3/5] Running LIANA multi-method consensus...\n")

# Run LIANA with all available methods
# Methods included:
#   - cellphonedb: Most widely used method, permutation-based
#   - natmi: Network analysis approach
#   - logfc: Expression-based scoring
#   - sca: SingleCellSignalR approach
#   - connectome: Tissue-specific communication
#   - cytotalk: CytoTalk method (if available)
cat("  - Running all available LIANA methods...\n")
cat("  - Methods: cellphonedb, natmi, logfc, sca, connectome\n")
liana_results <- liana_wrap(
  seurat_obj,
  method = c('cellphonedb', 'natmi', 'logfc', 'sca', 'connectome'),
  resource = 'Consensus',  # Use consensus ligand-receptor database
  assay = 'RNA',
  idents_col = celltype_col,
  verbose = TRUE
)

cat(sprintf("  - Total interactions detected: %d\n", nrow(liana_results)))

# ==============================================================================
# 4. Generate Consensus Results
# ==============================================================================
cat("\n[4/5] Computing consensus scores...\n")

# Aggregate methods using rank aggregation
liana_aggregated <- liana_aggregate(liana_results)

cat(sprintf("  - Aggregated interactions: %d\n", nrow(liana_aggregated)))

# Get top interactions (aggregate rank < 0.01)
top_interactions <- liana_aggregated %>%
  filter(aggregate_rank < 0.01) %>%
  arrange(aggregate_rank)

cat(sprintf("  - High-confidence interactions: %d\n", nrow(top_interactions)))

# ==============================================================================
# 5. Save Results
# ==============================================================================
cat("\n[5/5] Saving results...\n")

# Save full results
write.csv(liana_results, 
          file = file.path(output_dir, "liana_results_full.csv"),
          row.names = FALSE)
cat("  - Saved: liana_results_full.csv\n")

# Save aggregated results
write.csv(liana_aggregated,
          file = file.path(output_dir, "liana_results_aggregated.csv"),
          row.names = FALSE)
cat("  - Saved: liana_results_aggregated.csv\n")

# Save top interactions
write.csv(top_interactions,
          file = file.path(output_dir, "liana_top_interactions.csv"),
          row.names = FALSE)
cat("  - Saved: liana_top_interactions.csv\n")

# Save as RDS for downstream use
saveRDS(list(
  full = liana_results,
  aggregated = liana_aggregated,
  top = top_interactions
), file = file.path(output_dir, "liana_results.rds"))
cat("  - Saved: liana_results.rds\n")

# ==============================================================================
# Generate Visualizations
# ==============================================================================
cat("\n[Bonus] Generating visualizations...\n")

# 1. Dotplot of top interactions
tryCatch({
  if (nrow(top_interactions) > 0) {
    # Use liana_dotplot with proper parameters
    abbr_map <- c(
      "B-cells" = "B",
      "CAFs" = "CAF",
      "Cancer Epithelial" = "Cancer",
      "Endothelial" = "Endo",
      "Myeloid" = "My",
      "Normal Epithelial" = "NormEpi",
      "Plasmablasts" = "Plasma",
      "PVL" = "PVL",
      "T-cells" = "T"
    )

    liana_plot_df <- liana_aggregated %>%
      mutate(
        source = dplyr::recode(source, !!!abbr_map, .default = source),
        target = dplyr::recode(target, !!!abbr_map, .default = target)
      )

    p_dot <- liana_dotplot(
      liana_plot_df,
      ntop = 20
    ) +
      scale_x_discrete(labels = function(x) str_wrap(x, width = 28)) +
      labs(
        title = "Top 20 Ligand-Receptor Interactions",
        x = "Ligand-Receptor Pair",
        y = "Cell Pair"
      ) +
      theme(
        axis.text.x = element_text(angle = 60, hjust = 1, size = 11),
        axis.text.y = element_text(size = 10),
        legend.position = "bottom",
        legend.title = element_text(size = 11, face = "bold"),
        legend.text = element_text(size = 10),
        legend.box.margin = margin(t = 8, r = 8, b = 8, l = 8),
        plot.title = element_text(hjust = 0.5, face = "bold", size = 14),
        plot.margin = unit(c(1.8, 1.2, 1.5, 1.2), "cm")
      )
    
    ggsave(
      filename = file.path(output_dir, "liana_dotplot_top20.pdf"),
      plot = p_dot,
      width = 22,
      height = 12
    )
    cat("  - Saved: liana_dotplot_top20.pdf\n")
  }
}, error = function(e) {
  cat("  ! Warning: Dotplot generation failed:", conditionMessage(e), "\n")
  cat("  ! Reason:", class(e)[1], "\n")
})

# 2. Heatmap of interaction frequency
tryCatch({
  if (nrow(liana_aggregated) > 0) {
    # Create a simple heatmap using ggplot2 instead of heat_freq
    # Count interactions per cell type pair
    interaction_counts <- liana_aggregated %>%
      filter(aggregate_rank < 0.05) %>%
      group_by(source, target) %>%
      summarise(n_interactions = n(), .groups = "drop")
    
    if (nrow(interaction_counts) > 0) {
      p_heat <- ggplot(interaction_counts, 
                       aes(x = target, y = source, fill = n_interactions)) +
        geom_tile() +
        scale_fill_gradient(low = "white", high = "darkred") +
        labs(title = "Interaction Frequency Between Cell Types",
             x = "Target Cell Type",
             y = "Source Cell Type",
             fill = "# Interactions") +
        theme_minimal() +
        theme(axis.text.x = element_text(angle = 45, hjust = 1, size = 10),
              axis.text.y = element_text(size = 10))
      
      ggsave(
        filename = file.path(output_dir, "liana_heatmap_frequency.pdf"),
        plot = p_heat,
        width = 12,
        height = 10
      )
      cat("  - Saved: liana_heatmap_frequency.pdf\n")
    } else {
      cat("  ! Info: No interactions pass aggregate_rank < 0.05 threshold for heatmap\n")
    }
  }
}, error = function(e) {
  cat("  ! Warning: Heatmap generation failed:", conditionMessage(e), "\n")
  cat("  ! Reason:", class(e)[1], "\n")
})

# 3. Barplot of top interactions
tryCatch({
  if (nrow(top_interactions) > 0 && nrow(top_interactions) >= 20) {
    # Create interaction labels
    top_30_data <- head(top_interactions, 30) %>%
      mutate(interaction_label = paste(source, "→", target, 
                                       ligand.complex, "-", receptor.complex))
    
    p_bar <- ggplot(top_30_data, 
                    aes(x = reorder(interaction_label, -aggregate_rank),
                        y = -log10(aggregate_rank + 1e-10))) +
      geom_bar(stat = "identity", fill = "steelblue") +
      coord_flip() +
      labs(title = "Top 30 Cell-Cell Interactions (5-Method Consensus)",
           x = "Interaction",
           y = "-log10(Aggregate Rank)") +
      theme_minimal() +
      theme(axis.text.y = element_text(size = 7))
    
    ggsave(
      filename = file.path(output_dir, "liana_top30_barplot.pdf"),
      plot = p_bar,
      width = 12,
      height = 14
    )
    cat("  - Saved: liana_top30_barplot.pdf\n")
  } else if (nrow(top_interactions) > 0) {
    cat("  ! Info: Only", nrow(top_interactions), "top interactions, need at least 20 for barplot\n")
  }
}, error = function(e) {
  cat("  ! Warning: Barplot generation failed:", conditionMessage(e), "\n")
  cat("  ! Reason:", class(e)[1], "\n")
})

# ==============================================================================
# Summary
# ==============================================================================
cat("\n========================================\n")
cat("✓ LIANA Analysis Complete\n")
cat("========================================\n")
cat(sprintf("Total interactions: %d\n", nrow(liana_results)))
cat(sprintf("Aggregated interactions: %d\n", nrow(liana_aggregated)))
cat(sprintf("High-confidence (rank < 0.01): %d\n", nrow(top_interactions)))
cat("\n")

# Print top 5 interactions
if (nrow(top_interactions) > 0) {
  cat("Top 5 interactions:\n")
  # Check which column names are present
  available_cols <- colnames(top_interactions)
  
  # Define columns to display
  display_cols <- c("source", "target")
  if ("ligand.complex" %in% available_cols) {
    display_cols <- c(display_cols, "ligand.complex", "receptor.complex")
  } else if ("ligand_complex" %in% available_cols) {
    display_cols <- c(display_cols, "ligand_complex", "receptor_complex")
  }
  display_cols <- c(display_cols, "aggregate_rank")
  
  # Print top 5
  top_5 <- top_interactions[1:min(5, nrow(top_interactions)), display_cols]
  print(top_5, row.names = FALSE)
  
  # Additional summary statistics
  cat("\n")
  cat("Summary of top interactions:\n")
  cat(sprintf("  - Median aggregate rank: %.2e\n", 
              median(top_interactions$aggregate_rank)))
  cat(sprintf("  - Min aggregate rank: %.2e\n", 
              min(top_interactions$aggregate_rank)))
  cat(sprintf("  - Max aggregate rank: %.2e\n", 
              max(top_interactions$aggregate_rank)))
}
