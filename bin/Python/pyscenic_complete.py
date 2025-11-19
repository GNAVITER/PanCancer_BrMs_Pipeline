#!/usr/bin/env python3
"""
Complete pySCENIC workflow with cisTarget motif enrichment
Uses loom format to avoid DataFrame performance issues
"""

import sys
import os
from datetime import datetime

# Setup logging to both console and file
class Logger:
    def __init__(self, log_file=None):
        self.terminal = sys.stdout
        self.log_file = log_file
        if self.log_file:
            self.file = open(self.log_file, 'w', buffering=1)
    
    def write(self, message):
        self.terminal.write(message)
        self.terminal.flush()
        if self.log_file:
            self.file.write(message)
            self.file.flush()
    
    def flush(self):
        self.terminal.flush()
        if self.log_file:
            self.file.flush()

import warnings
warnings.filterwarnings('ignore')

import numpy as np
import pandas as pd
import scanpy as sc
import loompy as lp
from arboreto.algo import grnboost2
from arboreto.utils import load_tf_names
from ctxcore.rnkdb import FeatherRankingDatabase as RankingDatabase
from pyscenic.utils import modules_from_adjacencies
from pyscenic.prune import prune2df, df2regulons
from pyscenic.aucell import aucell
from scipy.io import mmread
from scipy.sparse import csr_matrix

import matplotlib
matplotlib.use('Agg')  # Non-interactive backend
import matplotlib.pyplot as plt
import seaborn as sns
sns.set_style("whitegrid")

def log(msg):
    """Print with timestamp"""
    timestamp = datetime.now().strftime("%H:%M:%S")
    print(f"[{timestamp}] {msg}", flush=True)

def main():
    """Main pySCENIC workflow - wrapped to avoid multiprocessing issues"""
    log("="*70)
    log("pySCENIC Complete Workflow (with cisTarget)")
    log("="*70)

    if len(sys.argv) < 5:
        log("Usage: python pyscenic_complete.py <export_dir> <output_dir> <celltype_col> <db_dir>")
        sys.exit(1)

    export_dir = sys.argv[1]
    output_dir = sys.argv[2]
    celltype_col = sys.argv[3]
    db_dir = sys.argv[4]

    os.makedirs(output_dir, exist_ok=True)

    # Setup dual logging (console + file)
    log_file = os.path.join(output_dir, "pyscenic_run.log")
    sys.stdout = Logger(log_file)
    sys.stderr = sys.stdout  # Redirect errors to same log

    log(f"Output directory: {output_dir}")
    log(f"Log file: {log_file}")

    # Check for cisTarget database (prefer extended version)
    db_file_extended = os.path.join(db_dir, "hg38_10kbp_up_10kbp_down_full_tx_v10_clust.genes_vs_motifs.rankings.feather")
    db_file_standard = os.path.join(db_dir, "hg38_500bp_up_100bp_down_full_tx_v10_clust.genes_vs_motifs.rankings.feather")

    if os.path.exists(db_file_extended):
        db_file = db_file_extended
        version = "Extended (10kb)"
    elif os.path.exists(db_file_standard):
        db_file = db_file_standard
        version = "Standard (500bp)"
    else:
        log(f"\n⚠️  cisTarget database not found!")
        log(f"  Expected: {os.path.basename(db_file_extended)}")
        log(f"       or: {os.path.basename(db_file_standard)}")
        log("Please wait for download to complete or download manually.")
        sys.exit(1)

    log(f"\n✓ cisTarget database found: {os.path.basename(db_file)}")
    log(f"  Version: {version}")
    log(f"  Size: {os.path.getsize(db_file) / 1024 / 1024 / 1024:.2f} GB")

    # ============================================================================
    # Step 1: Load Data and Create Loom File
    # ============================================================================
    log("\n[1/6] Loading data and creating loom file...")

    # Load sparse matrix
    log("  - Loading MTX...")
    counts = mmread(os.path.join(export_dir, "expression.mtx")).T
    counts = csr_matrix(counts)
    log(f"    Shape: {counts.shape}")

    # Load genes and barcodes
    genes = pd.read_csv(os.path.join(export_dir, "genes.txt"), 
                        header=None, names=['gene_name'])
    barcodes = pd.read_csv(os.path.join(export_dir, "barcodes.txt"),
                          header=None, names=['barcode'])

    # Load metadata
    metadata = pd.read_csv(os.path.join(export_dir, "metadata.csv"), 
                          index_col=0)

    log(f"  - Genes: {len(genes)}")
    log(f"  - Cells: {len(barcodes)}")

    # Create loom file (this is the KEY to avoid DataFrame issues)
    loom_file = os.path.join(output_dir, "input_data.loom")
    log(f"  - Creating loom file: {os.path.basename(loom_file)}")

    # Prepare row and column attributes
    row_attrs = {
        "Gene": genes['gene_name'].values
    }

    col_attrs = {
        "CellID": barcodes['barcode'].values
    }

    # Add metadata columns
    for col in metadata.columns:
        if col in barcodes['barcode'].values or col == 'barcode':
            continue
        col_attrs[col] = metadata[col].values

    # Create loom
    lp.create(
        filename=loom_file,
        layers=counts.T.tocoo(),  # loom expects genes x cells
        row_attrs=row_attrs,
        col_attrs=col_attrs
    )

    log(f"✓ Loom file created")

    # ============================================================================
    # Step 2: Load as AnnData for filtering
    # ============================================================================
    log("\n[2/6] Loading and filtering...")

    adata = sc.read_loom(loom_file)
    log(f"  - Loaded: {adata.n_obs} cells x {adata.n_vars} genes")
    
    # Ensure gene names are set correctly (critical for GRNBoost2)
    if 'Gene' in adata.var.columns:
        adata.var_names = adata.var['Gene'].values
        log(f"  - Gene names set from 'Gene' column")
    log(f"  - First 5 genes: {list(adata.var_names[:5])}")

    # Basic filtering
    sc.pp.filter_genes(adata, min_cells=10)
    log(f"  - After filtering: {adata.n_vars} genes")
    log(f"  - First 5 genes after filtering: {list(adata.var_names[:5])}")

    # Save filtered loom
    filtered_loom = os.path.join(output_dir, "filtered_data.loom")
    adata.write_loom(filtered_loom)
    log(f"  - Saved filtered loom")

    # ============================================================================
    # Step 3: GRNBoost2 (using loom)
    # ============================================================================
    log("\n[3/6] Running GRNBoost2...")
    log("  ⚠  This step takes 15-20 minutes")

    # Load TF list
    tf_list_file = os.path.join(db_dir, "allTFs_hg38.txt")
    if os.path.exists(tf_list_file):
        log(f"  - Loading TF list from: {os.path.basename(tf_list_file)}")
        with open(tf_list_file, 'r') as f:
            tf_names = [line.strip() for line in f if line.strip()]
        log(f"  - Total TFs in database: {len(tf_names)}")
    else:
        log("  - Using built-in TF list (subset)")
        tf_names = [
            'TP53', 'MYC', 'JUN', 'FOS', 'STAT3', 'NFKB1', 'RELA', 
            'SP1', 'CEBPB', 'IRF1', 'FOXP3', 'RUNX1', 'ETS1', 'GATA3',
            'TBX21', 'PAX5', 'BCL6', 'E2F1', 'HIF1A', 'STAT1', 'STAT5A',
            'STAT5B', 'STAT6', 'IRF4', 'IRF8', 'FOXO1', 'FOXO3', 'SMAD3',
            'SMAD4', 'TCF7', 'LEF1', 'CTNNB1', 'NOTCH1', 'RBPJ', 'HES1',
            'SOX2', 'SOX4', 'SOX9', 'NANOG', 'POU5F1', 'KLF4', 'ZEB1',
            'ZEB2', 'TWIST1', 'SNAI1', 'SNAI2', 'VHL', 'EPAS1',
            'CEBPA', 'CEBPD', 'IRF2', 'IRF3', 'IRF5', 'IRF7', 'IRF9',
            'STAT2', 'STAT4', 'FOXO4', 'FOXM1', 'FOXP1', 'FOXP2',
            'SOX10', 'SOX11', 'SOX17', 'GATA1', 'GATA2', 'GATA4',
            'GATA5', 'GATA6', 'ETS2', 'ELF1', 'ELF3', 'ELF4'
        ]

    # Filter TFs present in data
    log(f"  - Checking TF overlap with gene names...")
    log(f"  - Total TFs to check: {len(tf_names)}")
    log(f"  - Sample TFs: {tf_names[:10]}")
    log(f"  - Sample gene names: {list(adata.var_names[:10])}")
    
    available_tfs = [tf for tf in tf_names if tf in adata.var_names]
    log(f"  - TFs available in data: {len(available_tfs)}")
    
    if len(available_tfs) == 0:
        log(f"  ❌ ERROR: No TFs found in gene names!")
        log(f"  - This usually means gene names were not properly set")
        log(f"  - Trying alternative: using genes.txt directly")
        available_tfs = [tf for tf in tf_names if tf in genes['gene_name'].values]
        log(f"  - TFs found in original gene list: {len(available_tfs)}")
        if len(available_tfs) > 0:
            log(f"  - Using original gene list as backup")
    
    if len(available_tfs) > 0:
        log(f"  - Sample available TFs: {available_tfs[:10]}")

    # Convert to expression matrix for GRNBoost2
    # Use sparse matrix directly
    expr_matrix = adata.X
    if hasattr(expr_matrix, 'todense'):
        # Convert small chunks at a time
        log("  - Converting to dense matrix (this might take a while)...")
        expr_matrix = expr_matrix.toarray()

    # CRITICAL FIX: arboreto expects DataFrame with rows=cells, columns=genes!
    gene_names_list = [str(g) for g in adata.var_names]
    cell_names_list = [str(c) for c in adata.obs_names]
    available_tfs_str = [str(tf) for tf in available_tfs]
    
    # Create DataFrame: rows=cells, columns=genes (arboreto format!)
    expr_df = pd.DataFrame(
        expr_matrix,  # NO TRANSPOSE! cells x genes
        index=cell_names_list,   # Cells as rows
        columns=gene_names_list  # Genes as columns ← arboreto reads this!
    )
    
    # Critical debug information
    log(f"  - DataFrame shape (cells x genes): {expr_df.shape}")
    log(f"  - DataFrame columns (genes) type: {type(expr_df.columns)}")
    log(f"  - First 5 DataFrame genes (columns): {list(expr_df.columns[:5])}")
    log(f"  - available_tfs_str type: {type(available_tfs_str)}")
    log(f"  - available_tfs_str length: {len(available_tfs_str)}")
    log(f"  - First 5 available_tfs: {available_tfs_str[:5]}")
    
    # Test intersection manually (arboreto uses expr_df.columns for gene names!)
    manual_intersection = [tf for tf in available_tfs_str if tf in expr_df.columns]
    log(f"  - Manual intersection test: {len(manual_intersection)} TFs")
    if len(manual_intersection) > 0:
        log(f"  - Sample intersected TFs: {manual_intersection[:10]}")
    else:
        log(f"  ❌ CRITICAL: No TF overlap between available_tfs_str and expr_df.columns")
        log(f"  - Checking if expr_df.columns is string-based...")
        log(f"  - expr_df.columns dtype: {expr_df.columns.dtype}")

    log("  - Running GRNBoost2...")
    log("  - Using local multi-threaded mode (avoiding Dask multiprocessing issues on macOS)")
    log("  - This will take 15-25 minutes...")

    try:
        # CRITICAL FIX: Use 'local' mode to avoid Dask multiprocessing serialization issues
        # GRNBoost2 will use local multi-threading which works better on macOS
        adjacencies = grnboost2(
            expression_data=expr_df,
            tf_names=available_tfs_str,  # Use explicit string list
            verbose=True,
            seed=42
            # Don't pass client_or_address - use default local threading
        )
        
        log(f"✓ GRNBoost2 completed: {len(adjacencies)} TF-target pairs")
    except Exception as e:
        log(f"❌ GRNBoost2 failed: {str(e)}")
        log(f"   Error type: {type(e).__name__}")
        import traceback
        log("   Full traceback:")
        traceback.print_exc()
        sys.exit(1)

    # Save
    adj_file = os.path.join(output_dir, "adjacencies.csv")
    adjacencies.to_csv(adj_file, index=False)
    log(f"  - Saved: {os.path.basename(adj_file)}")

    # ============================================================================
    # Step 4: cisTarget motif enrichment
    # ============================================================================
    log("\n[4/6] Running cisTarget motif enrichment...")
    log("  ⚠  This step takes 30-60 minutes")

    # Load ranking database
    log("  - Loading cisTarget database...")
    db = RankingDatabase(
        fname=db_file,
        name='hg38_500bp_up_100bp_down'
    )
    log("  - Database loaded")

    # Create modules
    log("  - Creating modules...")
    modules = list(modules_from_adjacencies(adjacencies, expr_df))
    log(f"    Modules: {len(modules)}")

    # Prune modules using cisTarget
    log("  - Pruning with cisTarget (this is the long step)...")

    # Load motif annotation
    motif_anno_file = os.path.join(db_dir, "motifs-v10-nr.hgnc-m0.001-o0.0.tbl")
    if not os.path.exists(motif_anno_file):
        log(f"  ⚠️  Motif annotation not found: {motif_anno_file}")
        motif_anno_file = None
    else:
        log(f"  - Using motif annotation: {os.path.basename(motif_anno_file)}")

    # Use 10 workers to match GRNBoost2 and maximize 12-core utilization
    # CRITICAL FIX: Updated parameter names for pySCENIC API
    df = prune2df(
        rnkdbs=[db],  # Renamed from 'dbs' to 'rnkdbs'
        modules=modules,
        motif_annotations_fname=motif_anno_file,  # Renamed from 'motif_anno_fn'
        num_workers=10,  # Maximize parallelization on 12-core system
        client_or_address='local'  # Use local threading to avoid multiprocessing issues
    )

    log(f"✓ Motif enrichment complete: {len(df)} regulons")

    # Save
    regulons_file = os.path.join(output_dir, "regulons_with_motifs.csv")
    df.to_csv(regulons_file)
    log(f"  - Saved: {os.path.basename(regulons_file)}")

    # Convert to regulon format
    regulons = df2regulons(df)
    log(f"  - Final regulons: {len(regulons)}")

    # ============================================================================
    # Step 5: AUCell
    # ============================================================================
    log("\n[5/6] Computing regulon activities (AUCell)...")

    # CRITICAL FIX: Updated parameter names for pySCENIC API
    auc_mtx = aucell(
        exp_mtx=expr_df,
        signatures=regulons,  # Renamed from 'regulons' to 'signatures'
        num_workers=10  # Use 10 workers for maximum parallelization
    )

    # CRITICAL FIX: Check actual dimensions
    log(f"  - AUCell output shape: {auc_mtx.shape}")
    log(f"  - AUCell index (should be regulons): {len(auc_mtx.index)} items")
    log(f"  - AUCell columns (should be cells): {len(auc_mtx.columns)} items")
    
    # AUCell returns regulons × cells, so shape[0]=regulons, shape[1]=cells
    log(f"✓ AUCell complete: {auc_mtx.shape[0]} regulons x {auc_mtx.shape[1]} cells")

    # Save
    auc_file = os.path.join(output_dir, "auc_matrix.csv")
    auc_mtx.to_csv(auc_file)
    log(f"  - Saved: {os.path.basename(auc_file)}")

    # Add to AnnData - need to transpose to cells × regulons
    # auc_mtx is regulons × cells, we need cells × regulons for obsm
    regulon_activity = auc_mtx.T  # Now cells × regulons
    log(f"  - Transposed for AnnData: {regulon_activity.shape} (cells x regulons)")
    adata.obsm['regulon_activity'] = regulon_activity.values

    # Mean by cell type
    if celltype_col in adata.obs.columns:
        mean_auc = regulon_activity.groupby(adata.obs[celltype_col]).mean()
    
        mean_file = os.path.join(output_dir, "mean_regulon_activity_by_celltype.csv")
        mean_auc.to_csv(mean_file)
        log(f"  - Saved: {os.path.basename(mean_file)}")

    # ============================================================================
    # Step 6: Visualizations
    # ============================================================================
    log("\n[6/6] Generating visualizations...")

    # Save final AnnData
    output_h5ad = os.path.join(output_dir, "pyscenic_complete_results.h5ad")
    adata.write_h5ad(output_h5ad)
    log(f"  - Saved: {os.path.basename(output_h5ad)}")

    # Create comprehensive visualizations
    log("  - Creating visualizations...")

    # 1. UMAP colored by cell type
    fig, ax = plt.subplots(figsize=(12, 10))
    sc.pl.umap(
        adata,
        color=celltype_col,
        ax=ax,
        show=False,
        legend_loc='right margin',
        legend_fontsize=10,
        title='Cell Types (UMAP)'
    )
    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_umap_celltypes.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_umap_celltypes.pdf")

    # 2. Top 10 TFs heatmap across cell types
    top_tfs = auc_mtx.var(axis=0).sort_values(ascending=False).head(10).index
    plt.figure(figsize=(14, 10))
    sns.heatmap(
        auc_mtx[top_tfs].T,
        cmap='viridis',
        yticklabels=top_tfs,
        xticklabels=False,
        cbar_kws={'label': 'AUC Score'}
    )
    plt.title('Top 10 Most Variable TFs Across Cells', fontsize=14, fontweight='bold')
    plt.xlabel('Cells', fontsize=12)
    plt.ylabel('Transcription Factors', fontsize=12)
    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_top_tfs_heatmap.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_top_tfs_heatmap.pdf")

    # 3. TF activity by cell type (violin plot)
    fig, axes = plt.subplots(2, 5, figsize=(20, 8))
    axes = axes.flatten()
    for idx, tf in enumerate(top_tfs):
        if idx < 10:
            adata_temp = adata.copy()
            adata_temp.obs[tf] = auc_mtx[tf].values
            sc.pl.violin(
                adata_temp,
                keys=tf,
                groupby=celltype_col,
                ax=axes[idx],
                show=False,
                rotation=45
            )
            axes[idx].set_title(tf, fontsize=10, fontweight='bold')
    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_tf_activity_violins.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_tf_activity_violins.pdf")

    # 4. Number of regulons per cell type
    regulon_counts = pd.DataFrame({
        'celltype': adata.obs[celltype_col],
        'n_regulons': (auc_mtx > auc_mtx.quantile(0.75, axis=0)).sum(axis=1)
    })
    plt.figure(figsize=(12, 6))
    sns.boxplot(data=regulon_counts, x='celltype', y='n_regulons')
    plt.xticks(rotation=45, ha='right')
    plt.title('Active Regulons per Cell Type', fontsize=14, fontweight='bold')
    plt.xlabel('Cell Type', fontsize=12)
    plt.ylabel('Number of Active Regulons', fontsize=12)
    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_regulons_per_celltype.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_regulons_per_celltype.pdf")

    # 5. UMAP colored by top TFs
    fig, axes = plt.subplots(2, 3, figsize=(18, 12))
    axes = axes.flatten()
    for idx, tf in enumerate(top_tfs[:6]):
        adata_temp = adata.copy()
        adata_temp.obs[tf] = auc_mtx[tf].values
        sc.pl.umap(
            adata_temp,
            color=tf,
            ax=axes[idx],
            show=False,
            title=f'{tf} Activity',
            cmap='RdYlBu_r',
            vmin=0,
            vmax=auc_mtx[tf].quantile(0.95)
        )
    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_umap_top_tfs.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_umap_top_tfs.pdf")

    # 6. Summary statistics plot
    fig, axes = plt.subplots(1, 3, figsize=(18, 5))

    # Number of regulons
    axes[0].hist(len(regulons), bins=30, color='steelblue', edgecolor='black')
    axes[0].set_xlabel('Number of Regulons', fontsize=12)
    axes[0].set_ylabel('Frequency', fontsize=12)
    axes[0].set_title(f'Total Regulons: {len(regulons)}', fontsize=12, fontweight='bold')
    axes[0].axvline(len(regulons), color='red', linestyle='--', label=f'n={len(regulons)}')
    axes[0].legend()

    # Regulon sizes
    regulon_sizes = [len(regulons[tf]) for tf in regulons]
    axes[1].hist(regulon_sizes, bins=30, color='darkgreen', edgecolor='black')
    axes[1].set_xlabel('Regulon Size (# genes)', fontsize=12)
    axes[1].set_ylabel('Frequency', fontsize=12)
    axes[1].set_title(f'Median Regulon Size: {np.median(regulon_sizes):.0f}', fontsize=12, fontweight='bold')
    axes[1].axvline(np.median(regulon_sizes), color='red', linestyle='--', label=f'median={np.median(regulon_sizes):.0f}')
    axes[1].legend()

    # AUC distribution
    axes[2].hist(auc_mtx.values.flatten(), bins=50, color='orange', edgecolor='black')
    axes[2].set_xlabel('AUC Score', fontsize=12)
    axes[2].set_ylabel('Frequency', fontsize=12)
    axes[2].set_title(f'AUC Score Distribution', fontsize=12, fontweight='bold')
    axes[2].axvline(auc_mtx.values.mean(), color='red', linestyle='--', label=f'mean={auc_mtx.values.mean():.3f}')
    axes[2].legend()

    plt.tight_layout()
    plt.savefig(os.path.join(output_dir, "scenic_summary_statistics.pdf"), dpi=300, bbox_inches='tight')
    plt.close()
    log("  - Saved: scenic_summary_statistics.pdf")

    log(f"✓ Generated 6 comprehensive visualizations")

    log("\n" + "="*70)
    log("✓ pySCENIC Complete Analysis Finished!")
    log("="*70)
    log(f"\nResults saved to: {output_dir}")
    log(f"  - {len(regulons)} regulons identified (with cisTarget motif validation)")
    log(f"  - AUC matrix: {auc_mtx.shape[0]} cells x {auc_mtx.shape[1]} TFs")
    log(f"  - 6 high-quality visualization PDFs generated (300 DPI)")
    log(f"  - Complete results in: pyscenic_complete_results.h5ad")
    log("="*70)


if __name__ == "__main__":
    main()
