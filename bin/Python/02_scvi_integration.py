#!/usr/bin/env python3
"""
scVI Integration and Batch Correction
Input: AnnData H5AD object
Output: scVI-corrected H5AD object with latent representation
"""

import sys
import warnings
warnings.filterwarnings('ignore')

import scanpy as sc
import scvi
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
import seaborn as sns

# Set random seed for reproducibility
scvi.settings.seed = 42

def run_scvi_integration(input_h5ad, output_h5ad, batch_key=None, n_latent=30, max_epochs=None):
    """
    Run scVI integration pipeline
    
    Parameters:
    -----------
    input_h5ad : str
        Path to input H5AD file
    output_h5ad : str
        Path to output H5AD file
    batch_key : str or None
        Column in adata.obs for batch correction (None for single-sample)
    n_latent : int
        Dimensionality of latent space (default: 30)
    max_epochs : int or None
        Maximum training epochs (default: auto)
    """
    
    print("=" * 60)
    print("scVI Integration Pipeline")
    print("=" * 60)
    print(f"Input:  {input_h5ad}")
    print(f"Output: {output_h5ad}")
    print(f"Batch key: {batch_key if batch_key else 'None (single-sample denoising)'}")
    print()
    
    # =========================================================================
    # 1. Load Data
    # =========================================================================
    print("[1/6] Loading AnnData object...")
    adata = sc.read_h5ad(input_h5ad)
    print(f"  - {adata.n_obs} cells x {adata.n_vars} genes")
    print(f"  - Obs columns: {list(adata.obs.columns)}")
    
    # =========================================================================
    # 2. Preprocessing
    # =========================================================================
    print("\n[2/6] Preprocessing...")
    
    # Ensure raw counts are available
    if 'counts' in adata.layers:
        print("  - Using 'counts' layer")
        adata.X = adata.layers['counts'].copy()
    elif np.allclose(adata.X.data % 1, 0):  # Check if counts
        print("  - Main layer appears to be counts")
    else:
        print("  ⚠ Warning: Main layer may not be raw counts!")
    
    # Filter genes (keep genes in at least 10 cells)
    sc.pp.filter_genes(adata, min_cells=10)
    print(f"  - After gene filtering: {adata.n_vars} genes")
    
    # Calculate QC metrics
    sc.pp.calculate_qc_metrics(adata, inplace=True)
    
    # Store raw counts
    adata.layers['counts'] = adata.X.copy()
    
    # =========================================================================
    # 3. Setup scVI Model
    # =========================================================================
    print("\n[3/6] Setting up scVI model...")
    
    # Setup anndata for scVI
    if batch_key and batch_key in adata.obs.columns:
        print(f"  - Using batch key: {batch_key}")
        scvi.model.SCVI.setup_anndata(
            adata,
            layer='counts',
            batch_key=batch_key
        )
    else:
        print("  - No batch correction (single-sample mode)")
        scvi.model.SCVI.setup_anndata(
            adata,
            layer='counts'
        )
    
    # Create model
    model = scvi.model.SCVI(
        adata,
        n_latent=n_latent,
        n_layers=2,
        gene_likelihood='nb'  # Negative binomial
    )
    
    print(f"  - Model created with {n_latent} latent dimensions")
    
    # =========================================================================
    # 4. Train Model
    # =========================================================================
    print("\n[4/6] Training scVI model...")
    
    # Auto-determine epochs if not specified
    if max_epochs is None:
        max_epochs = min(round((20000 / adata.n_obs) * 400), 400)
    
    print(f"  - Training for {max_epochs} epochs...")
    model.train(
        max_epochs=max_epochs,
        train_size=0.9,
        early_stopping=True,
        early_stopping_patience=15
    )
    
    # Get training history
    train_loss = model.history['elbo_train'][1:]
    val_loss = model.history['elbo_validation'][1:]
    
    print(f"  ✓ Training complete")
    print(f"    Final train loss: {train_loss[-1]:.2f}")
    print(f"    Final validation loss: {val_loss[-1]:.2f}")
    
    # =========================================================================
    # 5. Generate Corrected Data
    # =========================================================================
    print("\n[5/6] Generating scVI outputs...")
    
    # Get latent representation
    adata.obsm['X_scvi'] = model.get_latent_representation()
    print(f"  - Latent representation: {adata.obsm['X_scvi'].shape}")
    
    # Get denoised/normalized expression
    adata.layers['scvi_normalized'] = model.get_normalized_expression(
        library_size=1e4
    )
    print("  - Denoised expression added to layers['scvi_normalized']")
    
    # Compute UMAP on latent space
    sc.pp.neighbors(adata, use_rep='X_scvi', n_neighbors=15)
    sc.tl.umap(adata)
    print("  - UMAP computed on scVI latent space")
    
    # Leiden clustering
    sc.tl.leiden(adata, resolution=0.5, key_added='leiden_scvi')
    n_clusters = len(adata.obs['leiden_scvi'].unique())
    print(f"  - Leiden clustering: {n_clusters} clusters")
    
    # =========================================================================
    # 6. Save Output
    # =========================================================================
    print("\n[6/6] Saving results...")
    
    # Add metadata
    adata.uns['scvi'] = {
        'n_latent': n_latent,
        'max_epochs': max_epochs,
        'batch_key': batch_key if batch_key else 'None',
        'model_state': 'trained'
    }
    
    # Save AnnData
    adata.write_h5ad(output_h5ad)
    
    import os
    file_size = os.path.getsize(output_h5ad) / 1024**2
    print(f"  - Saved: {output_h5ad} ({file_size:.2f} MB)")
    
    # =========================================================================
    # Summary
    # =========================================================================
    print("\n" + "=" * 60)
    print("✓ scVI Integration Complete")
    print("=" * 60)
    print(f"Output object: {adata.n_obs} cells x {adata.n_vars} genes")
    print(f"Latent dimensions: {adata.obsm['X_scvi'].shape[1]}")
    print(f"Clusters: {n_clusters}")
    print(f"Available layers: {list(adata.layers.keys())}")
    print(f"Available obsm: {list(adata.obsm.keys())}")
    print()

if __name__ == "__main__":
    if len(sys.argv) < 3:
        print("Usage: python 02_scvi_integration.py <input.h5ad> <output.h5ad> [batch_key] [n_latent]")
        sys.exit(1)
    
    input_file = sys.argv[1]
    output_file = sys.argv[2]
    batch_key = sys.argv[3] if len(sys.argv) > 3 else None
    n_latent = int(sys.argv[4]) if len(sys.argv) > 4 else 30
    
    run_scvi_integration(input_file, output_file, batch_key, n_latent)

