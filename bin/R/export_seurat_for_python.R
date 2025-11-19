#!/usr/bin/env Rscript
# Export Seurat object as matrices and metadata for Python
# Creates files that can be loaded into AnnData

suppressPackageStartupMessages({
  library(Seurat)
  library(Matrix)
})

args <- commandArgs(trailingOnly = TRUE)
if (length(args) < 2) {
  stop("Usage: Rscript export_seurat_for_python.R <input.rds> <output_dir>")
}

input_rds <- args[1]
output_dir <- args[2]

cat("Exporting Seurat object for Python\n")
cat(sprintf("Input:  %s\n", input_rds))
cat(sprintf("Output: %s\n", output_dir))

# Create output directory
dir.create(output_dir, recursive = TRUE, showWarnings = FALSE)

# Load Seurat object
cat("\nLoading Seurat object...\n")
seurat_obj <- readRDS(input_rds)
cat(sprintf("  - %d cells x %d genes\n", ncol(seurat_obj), nrow(seurat_obj)))

# Get expression data (prefer SCTransform if available, for best quality)
cat("\nExporting expression data...\n")

# Determine which assay to use (prefer SCT > normalized RNA > raw counts)
use_assay <- "RNA"
if ("SCT" %in% names(seurat_obj@assays)) {
  use_assay <- "SCT"
  cat("  - ✅ Using SCT assay (SCTransform normalized data)\n")
} else if ("RNA" %in% names(seurat_obj@assays)) {
  cat("  - Using RNA assay\n")
} else {
  stop("No RNA or SCT assay found")
}

# Check Seurat version
if (packageVersion("Seurat") >= "5.0.0") {
  cat("  - Detected Seurat v5\n")
  
  # SCT and RNA assays have different structures
  if (use_assay == "SCT") {
    # SCT assay uses Seurat v4-style structure (no layers)
    cat("  - SCT assay detected, using v4-style data extraction\n")
    
    # Try to get data slot directly
    tryCatch({
      expr_matrix <- GetAssayData(seurat_obj, assay = "SCT", slot = "data")
      cat("  - Successfully extracted SCT data\n")
    }, error = function(e) {
      cat("  - Trying alternative method for SCT data...\n")
      expr_matrix <- seurat_obj@assays$SCT@data
    })
  } else {
    # RNA assay in Seurat v5 uses layers
    # Join layers if necessary
    if (.hasSlot(seurat_obj@assays$RNA, "layers") && 
        length(seurat_obj@assays$RNA@layers) > 0) {
      cat("  - Joining RNA layers...\n")
      seurat_obj <- JoinLayers(seurat_obj, assay = "RNA")
    }
    
    # Get data layer (normalized data)
    if ("data" %in% names(seurat_obj@assays$RNA@layers)) {
      cat("  - Extracting data layer (normalized)\n")
      expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
    } else if ("counts" %in% names(seurat_obj@assays$RNA@layers)) {
      cat("  - WARNING: data layer not found, normalizing counts with LogNormalize...\n")
      seurat_obj <- NormalizeData(seurat_obj, assay = "RNA", normalization.method = "LogNormalize")
      expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", layer = "data")
    } else {
      stop("No suitable data layer found in RNA assay")
    }
  }
} else {
  cat("  - Detected Seurat v4 or earlier\n")
  
  if ("data" %in% slotNames(seurat_obj@assays[[use_assay]])) {
    cat("  - Extracting data slot (normalized/transformed)\n")
    expr_matrix <- GetAssayData(seurat_obj, assay = use_assay, slot = "data")
  } else if ("counts" %in% slotNames(seurat_obj@assays[[use_assay]])) {
    if (use_assay == "RNA") {
      cat("  - WARNING: data slot not found, normalizing counts with LogNormalize...\n")
      seurat_obj <- NormalizeData(seurat_obj, assay = "RNA", normalization.method = "LogNormalize")
      expr_matrix <- GetAssayData(seurat_obj, assay = "RNA", slot = "data")
    } else {
      stop("SCT assay should have a data slot")
    }
  } else {
    stop("No suitable data slot found")
  }
}

cat(sprintf("  - Expression matrix: %d genes x %d cells\n", 
            nrow(expr_matrix), ncol(expr_matrix)))

# Save as sparse matrix (Market Matrix format)
cat("  - Saving expression matrix (MTX format)...\n")
writeMM(expr_matrix, file.path(output_dir, "expression.mtx"))

# Save gene names
writeLines(rownames(expr_matrix), file.path(output_dir, "genes.txt"))

# Save cell barcodes
writeLines(colnames(expr_matrix), file.path(output_dir, "barcodes.txt"))

# Export metadata
cat("\nExporting metadata...\n")
metadata <- seurat_obj@meta.data
write.csv(metadata, file.path(output_dir, "metadata.csv"), row.names = TRUE)
cat(sprintf("  - Metadata: %d cells x %d features\n", 
            nrow(metadata), ncol(metadata)))

# Export UMAP if available
if ("umap" %in% names(seurat_obj@reductions)) {
  cat("\nExporting UMAP coordinates...\n")
  umap_coords <- Embeddings(seurat_obj, reduction = "umap")
  write.csv(umap_coords, file.path(output_dir, "umap_coords.csv"), row.names = TRUE)
  cat("  - UMAP exported\n")
}

cat("\n✓ Export complete!\n")
cat(sprintf("\nFiles created in %s:\n", output_dir))
if (use_assay == "SCT") {
  cat("  - expression.mtx (SCTransform v2 normalized expression, variance-stabilized)\n")
} else {
  cat("  - expression.mtx (LogNormalize normalized expression, log-transformed)\n")
}
cat("  - genes.txt (gene names)\n")
cat("  - barcodes.txt (cell barcodes)\n")
cat("  - metadata.csv (cell metadata)\n")
if ("umap" %in% names(seurat_obj@reductions)) {
  cat("  - umap_coords.csv (UMAP coordinates)\n")
}
cat(sprintf("\nData source: %s assay\n", use_assay))

