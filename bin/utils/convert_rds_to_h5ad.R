#!/usr/bin/env Rscript
# Convert Seurat RDS object to AnnData H5AD format
# Usage: Rscript convert_rds_to_h5ad.R <input.rds> <output.h5ad>

suppressPackageStartupMessages({
  library(Seurat)
  library(SeuratObject)
  library(reticulate)
  library(sceasy)
})

# Parse command line arguments
args <- commandArgs(trailingOnly = TRUE)
if (length(args) != 2) {
  stop("Usage: Rscript convert_rds_to_h5ad.R <input.rds> <output.h5ad>")
}

input_rds <- args[1]
output_h5ad <- args[2]

# Validate input
if (!file.exists(input_rds)) {
  stop(sprintf("Input file not found: %s", input_rds))
}

cat(sprintf("Converting RDS to H5AD...\n"))
cat(sprintf("  Input:  %s\n", input_rds))
cat(sprintf("  Output: %s\n", output_h5ad))

# Read Seurat object
cat("\n[1/3] Reading Seurat object...\n")
seurat_obj <- readRDS(input_rds)
cat(sprintf("  - %d cells, %d features\n", ncol(seurat_obj), nrow(seurat_obj)))

# Check for required assays
if (!"RNA" %in% names(seurat_obj@assays)) {
  stop("Seurat object must contain 'RNA' assay")
}

# Prepare metadata
cat("\n[2/3] Preparing metadata...\n")
meta_cols <- colnames(seurat_obj@meta.data)
cat(sprintf("  - %d metadata columns\n", length(meta_cols)))

# Check for dimensionality reductions
reductions <- names(seurat_obj@reductions)
if (length(reductions) > 0) {
  cat(sprintf("  - Found reductions: %s\n", paste(reductions, collapse = ", ")))
}

# Convert using sceasy
cat("\n[3/3] Converting to H5AD format...\n")
tryCatch({
  sceasy::convertFormat(
    seurat_obj,
    from = "seurat",
    to = "anndata",
    outFile = output_h5ad,
    main_layer = "counts",  # Use raw counts as main layer
    transfer_layers = TRUE,  # Transfer normalized data
    drop_single_values = FALSE
  )
  cat("✓ Conversion successful!\n")
}, error = function(e) {
  cat(sprintf("✗ Conversion failed: %s\n", e$message))
  
  # Fallback: manual conversion using anndata2ri
  cat("\nAttempting fallback conversion with anndata2ri...\n")
  
  # Activate anndata2ri
  anndata2ri <- import("anndata2ri")
  anndata2ri$activate()
  
  # Convert to SingleCellExperiment first
  sce <- as.SingleCellExperiment(seurat_obj)
  
  # Convert to AnnData
  ad <- import("anndata")
  adata <- anndata2ri$py$rpy2py(sce)
  
  # Save
  adata$write_h5ad(output_h5ad)
  cat("✓ Fallback conversion successful!\n")
})

# Verify output
if (file.exists(output_h5ad)) {
  file_size <- file.info(output_h5ad)$size / 1024^2  # MB
  cat(sprintf("\n✓ Output file created: %s (%.2f MB)\n", output_h5ad, file_size))
} else {
  stop("Output file was not created!")
}

cat("\n========================================\n")
cat("Conversion completed successfully!\n")
cat("========================================\n")

