#!/usr/bin/env Rscript
# ============================================================================
# enrichR - Gene Set Enrichment Analysis
# ============================================================================
# Description:
#   - Performs functional enrichment analysis using enrichR
#   - Analyzes marker genes from different cell types
#   - Tests against multiple databases (GO, KEGG, Reactome, etc.)
#   - Generates enrichment plots and tables
# ============================================================================

# ============================================================================
# Load Libraries
# ============================================================================
suppressPackageStartupMessages({
  library(Seurat)
  library(enrichR)
  library(ggplot2)
  library(dplyr)
  library(tidyr)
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
output_dir <- "results/enrichr_output"

# enrichR databases to query
dbs <- c(
  "GO_Biological_Process_2023",
  "GO_Cellular_Component_2023",
  "GO_Molecular_Function_2023",
  "KEGG_2021_Human",
  "Reactome_2022",
  "WikiPathway_2023_Human",
  "MSigDB_Hallmark_2020"
)

# Create output directory
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# ============================================================================
# Overall Timer
# ============================================================================
overall_start <- Sys.time()
cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║              enrichR - Gene Set Enrichment Analysis                      ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat(sprintf("Start Time: %s\n", format(overall_start, "%Y-%m-%d %H:%M:%S")))
cat(sprintf("Input: %s\n", input_rds))
cat(sprintf("Output: %s\n\n", output_dir))

# ============================================================================
# Step 1: Load Seurat Object
# ============================================================================
show_progress("Step 1/5: Loading Seurat Object")
step_start <- Sys.time()

seurat_obj <- readRDS(input_rds)
cat(sprintf("  Cells: %d\n", ncol(seurat_obj)))
cat(sprintf("  Cell types: %s\n", paste(unique(seurat_obj$celltype_major), collapse=", ")))

show_progress("Seurat object loaded", step_start)

# ============================================================================
# Step 2: Find Marker Genes
# ============================================================================
show_progress("Step 2/5: Finding Marker Genes for Each Cell Type")
step_start <- Sys.time()

# Set default assay to RNA
DefaultAssay(seurat_obj) <- "RNA"

# Handle Seurat v5 layers and ensure data layer exists
if (packageVersion("Seurat") >= "5.0.0") {
  cat("  Preparing Seurat v5 for FindMarkers...\n")
  
  # Join layers
  if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
      length(seurat_obj@assays$RNA@layers) > 0) {
    cat("  Joining RNA layers...\n")
    seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
  }
  
  # Normalize data to create 'data' layer
  cat("  Normalizing data...\n")
  seurat_obj <- NormalizeData(seurat_obj, assay = "RNA", normalization.method = "LogNormalize", verbose = FALSE)
}

# Set identity to cell type
Idents(seurat_obj) <- "celltype_major"

cat("  Running FindAllMarkers (this may take a few minutes)...\n")

# Find markers for all cell types
all_markers <- FindAllMarkers(
  seurat_obj,
  only.pos = TRUE,
  min.pct = 0.25,
  logfc.threshold = 0.5,
  verbose = FALSE,
  test.use = "wilcox"  # Use wilcoxon test (more robust)
)

cat(sprintf("  Found %d marker genes across all cell types\n", nrow(all_markers)))

# Save all markers
write.csv(all_markers, 
          file.path(output_dir, "all_markers.csv"),
          row.names = FALSE)

show_progress("Marker genes identified", step_start)

# ============================================================================
# Step 3: Prepare Gene Lists
# ============================================================================
show_progress("Step 3/5: Preparing Gene Lists for enrichR")
step_start <- Sys.time()

# Get top markers for each cell type
celltypes <- unique(all_markers$cluster)
gene_lists <- list()

for (ct in celltypes) {
  ct_markers <- all_markers %>%
    filter(cluster == ct) %>%
    arrange(desc(avg_log2FC)) %>%
    head(100)  # Top 100 markers
  
  gene_lists[[ct]] <- ct_markers$gene
  cat(sprintf("  %s: %d genes\n", ct, length(gene_lists[[ct]])))
}

show_progress("Gene lists prepared", step_start)

# ============================================================================
# Step 4: Run enrichR Analysis
# ============================================================================
show_progress("Step 4/5: Running enrichR Analysis")
step_start <- Sys.time()

cat(sprintf("  Querying %d databases...\n", length(dbs)))
cat("  This may take 3-5 minutes...\n")

# Set enrichR website
setEnrichrSite("Enrichr")

# Check available databases
available_dbs <- listEnrichrDbs()
cat(sprintf("  Total available databases: %d\n", nrow(available_dbs)))

# Run enrichR for each cell type
all_enrichments <- list()

for (ct in names(gene_lists)) {
  cat(sprintf("\n  Analyzing %s...\n", ct))
  
  tryCatch({
    enrichment <- enrichr(gene_lists[[ct]], databases = dbs)
    all_enrichments[[ct]] <- enrichment
    
    # Count significant results (P.value < 0.05)
    n_sig <- sum(sapply(enrichment, function(x) sum(x$P.value < 0.05, na.rm = TRUE)))
    cat(sprintf("    Found %d significant enrichments\n", n_sig))
    
  }, error = function(e) {
    cat(sprintf("    ⚠️  Error: %s\n", e$message))
    all_enrichments[[ct]] <- NULL
  })
}

show_progress("enrichR analysis complete", step_start)

# ============================================================================
# Step 5: Generate Visualizations and Save Results
# ============================================================================
show_progress("Step 5/5: Generating Visualizations")
step_start <- Sys.time()

pdf(file.path(output_dir, "enrichr_results.pdf"), width = 14, height = 10)

for (ct in names(all_enrichments)) {
  if (is.null(all_enrichments[[ct]])) next
  
  cat(sprintf("  Visualizing %s...\n", ct))
  
  # Save each database result as CSV
  for (db_name in names(all_enrichments[[ct]])) {
    db_result <- all_enrichments[[ct]][[db_name]]
    
    if (nrow(db_result) > 0) {
      # Clean database name for filename
      db_clean <- gsub("[^A-Za-z0-9]", "_", db_name)
      ct_clean <- gsub("[^A-Za-z0-9]", "_", ct)
      
      write.csv(db_result,
                file.path(output_dir, sprintf("%s_%s.csv", ct_clean, db_clean)),
                row.names = FALSE)
      
      # Plot top 10 terms if significant results exist
      db_sig <- db_result %>%
        filter(P.value < 0.05) %>%
        arrange(P.value) %>%
        head(10)
      
      if (nrow(db_sig) > 0) {
        # Create bar plot
        db_sig$Term_short <- substr(db_sig$Term, 1, 60)
        db_sig$negLog10P <- -log10(db_sig$P.value)
        
        p <- ggplot(db_sig, aes(x = reorder(Term_short, negLog10P), y = negLog10P)) +
          geom_bar(stat = "identity", fill = "steelblue") +
          coord_flip() +
          labs(title = sprintf("%s - %s (Top 10)", ct, db_name),
               x = "",
               y = "-log10(P-value)") +
          theme_classic() +
          theme(plot.title = element_text(hjust = 0.5, size = 12, face = "bold"),
                axis.text.y = element_text(size = 9))
        
        print(p)
      }
    }
  }
}

dev.off()

cat(sprintf("  Saved: %s\n", file.path(output_dir, "enrichr_results.pdf")))

show_progress("Visualizations complete", step_start)

# ============================================================================
# Generate Summary Report
# ============================================================================
cat("\nGenerating summary report...\n")

summary_file <- file.path(output_dir, "enrichment_summary.txt")
sink(summary_file)

cat("enrichR Enrichment Analysis Summary\n")
cat("=====================================\n\n")
cat(sprintf("Analysis Date: %s\n", Sys.Date()))
cat(sprintf("Input: %s\n", input_rds))
cat(sprintf("Cell Types Analyzed: %d\n", length(all_enrichments)))
cat(sprintf("Databases Queried: %d\n\n", length(dbs)))

cat("Databases:\n")
for (db in dbs) {
  cat(sprintf("  - %s\n", db))
}
cat("\n")

cat("Summary by Cell Type:\n")
cat("---------------------\n\n")

for (ct in names(all_enrichments)) {
  if (is.null(all_enrichments[[ct]])) {
    cat(sprintf("%s: ERROR - No results\n\n", ct))
    next
  }
  
  cat(sprintf("%s:\n", ct))
  cat(sprintf("  Input genes: %d\n", length(gene_lists[[ct]])))
  
  for (db_name in names(all_enrichments[[ct]])) {
    db_result <- all_enrichments[[ct]][[db_name]]
    n_total <- nrow(db_result)
    n_sig <- sum(db_result$P.value < 0.05, na.rm = TRUE)
    
    cat(sprintf("  %s: %d significant / %d total\n", db_name, n_sig, n_total))
    
    # Show top 3 terms
    if (n_sig > 0) {
      top3 <- db_result %>%
        filter(P.value < 0.05) %>%
        arrange(P.value) %>%
        head(3)
      
      for (i in 1:nrow(top3)) {
        cat(sprintf("    %d. %s (P = %.2e)\n", i, 
                    substr(top3$Term[i], 1, 50), 
                    top3$P.value[i]))
      }
    }
  }
  cat("\n")
}

sink()

cat(sprintf("  Summary saved: %s\n", summary_file))

# ============================================================================
# Final Summary
# ============================================================================
overall_elapsed <- round(difftime(Sys.time(), overall_start, units = "mins"), 2)

cat("\n")
cat("╔══════════════════════════════════════════════════════════════════════════╗\n")
cat("║                    enrichR Analysis Complete!                            ║\n")
cat("╚══════════════════════════════════════════════════════════════════════════╝\n")
cat("\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("enrichR Summary\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")
cat(sprintf("Total Runtime:        %.2f minutes\n", overall_elapsed))
cat(sprintf("Cell Types Analyzed:  %d\n", length(all_enrichments)))
cat(sprintf("Databases Queried:    %d\n", length(dbs)))
cat(sprintf("Total Marker Genes:   %d\n", nrow(all_markers)))
cat("\n")
cat("Output Files:\n")
cat(sprintf("  - Summary:            %s\n", summary_file))
cat(sprintf("  - All markers:        %s\n", file.path(output_dir, "all_markers.csv")))
cat(sprintf("  - Visualizations:     %s\n", file.path(output_dir, "enrichr_results.pdf")))
cat(sprintf("  - Individual CSVs:    %s/*.csv\n", output_dir))
cat("\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
cat("✅ enrichR analysis complete!\n")
cat("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n")

