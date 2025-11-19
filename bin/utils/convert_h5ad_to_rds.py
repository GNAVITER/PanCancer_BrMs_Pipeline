#!/usr/bin/env python3
"""
Convert AnnData H5AD object to Seurat RDS format
Usage: python convert_h5ad_to_rds.py <input.h5ad> <output.rds>
"""

import sys
import os
import warnings
warnings.filterwarnings('ignore')

import anndata as ad
import pandas as pd
import numpy as np

# Import anndata2ri for conversion
try:
    import anndata2ri
    from rpy2.robjects import r, pandas2ri
    from rpy2.robjects.conversion import localconverter
except ImportError:
    print("Error: anndata2ri or rpy2 not installed!")
    print("Install with: pip install anndata2ri rpy2")
    sys.exit(1)

def convert_h5ad_to_rds(input_h5ad: str, output_rds: str):
    """Convert H5AD to RDS format"""
    
    # Validate input
    if not os.path.exists(input_h5ad):
        raise FileNotFoundError(f"Input file not found: {input_h5ad}")
    
    print(f"Converting H5AD to RDS...")
    print(f"  Input:  {input_h5ad}")
    print(f"  Output: {output_rds}")
    
    # Read AnnData object
    print("\n[1/4] Reading H5AD object...")
    adata = ad.read_h5ad(input_h5ad)
    print(f"  - {adata.n_obs} cells, {adata.n_vars} features")
    print(f"  - Layers: {list(adata.layers.keys())}")
    print(f"  - Obs columns: {list(adata.obs.columns)}")
    
    # Clean up object for conversion
    print("\n[2/4] Preparing for conversion...")
    
    # Ensure counts are in .X or .layers['counts']
    if 'counts' in adata.layers:
        print("  - Using 'counts' layer as raw data")
    elif scipy.sparse.issparse(adata.X):
        print("  - Main matrix is sparse")
    
    # Check for embeddings
    if len(adata.obsm.keys()) > 0:
        print(f"  - Found embeddings: {list(adata.obsm.keys())}")
    
    # Activate conversion
    print("\n[3/4] Converting to R Seurat object...")
    anndata2ri.activate()
    
    try:
        # Convert AnnData to R
        with localconverter(anndata2ri.converter):
            r_adata = anndata2ri.py2rpy(adata)
        
        # Load Seurat in R and convert
        r('''
        library(Seurat)
        library(SeuratObject)
        
        convert_sce_to_seurat <- function(sce, output_file) {
            # Convert SingleCellExperiment to Seurat
            seurat_obj <- as.Seurat(sce, counts = "counts", data = "logcounts")
            
            # Save as RDS
            saveRDS(seurat_obj, file = output_file)
            
            return(TRUE)
        }
        ''')
        
        # Call conversion function
        result = r['convert_sce_to_seurat'](r_adata, output_rds)
        
        print("✓ Conversion successful!")
        
    except Exception as e:
        print(f"✗ Conversion failed: {e}")
        print("\nAttempting alternative method...")
        
        # Alternative: Save as CSV and reconstruct in R
        temp_dir = os.path.dirname(output_rds)
        temp_matrix = os.path.join(temp_dir, "temp_matrix.csv")
        temp_meta = os.path.join(temp_dir, "temp_metadata.csv")
        
        # Save matrix (use dense for compatibility)
        print("  - Saving expression matrix...")
        if scipy.sparse.issparse(adata.X):
            pd.DataFrame(adata.X.toarray(), 
                        index=adata.obs_names, 
                        columns=adata.var_names).T.to_csv(temp_matrix)
        else:
            pd.DataFrame(adata.X, 
                        index=adata.obs_names, 
                        columns=adata.var_names).T.to_csv(temp_matrix)
        
        # Save metadata
        print("  - Saving metadata...")
        adata.obs.to_csv(temp_meta)
        
        # Reconstruct in R
        r(f'''
        library(Seurat)
        
        # Read data
        expr_matrix <- read.csv("{temp_matrix}", row.names = 1, check.names = FALSE)
        metadata <- read.csv("{temp_meta}", row.names = 1)
        
        # Create Seurat object
        seurat_obj <- CreateSeuratObject(
            counts = expr_matrix,
            meta.data = metadata
        )
        
        # Save
        saveRDS(seurat_obj, file = "{output_rds}")
        
        # Clean up temp files
        file.remove("{temp_matrix}")
        file.remove("{temp_meta}")
        ''')
        
        print("✓ Alternative conversion successful!")
    
    # Verify output
    print("\n[4/4] Verifying output...")
    if os.path.exists(output_rds):
        file_size = os.path.getsize(output_rds) / 1024**2  # MB
        print(f"✓ Output file created: {output_rds} ({file_size:.2f} MB)")
    else:
        raise FileNotFoundError("Output file was not created!")
    
    print("\n========================================")
    print("Conversion completed successfully!")
    print("========================================")

if __name__ == "__main__":
    if len(sys.argv) != 3:
        print("Usage: python convert_h5ad_to_rds.py <input.h5ad> <output.rds>")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    
    convert_h5ad_to_rds(input_file, output_file)

