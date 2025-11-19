#!/usr/bin/env python3
"""
pySCENIC Visualization Script
使用已生成的pySCENIC结果创建高质量可视化
"""

import os
import sys
import pandas as pd
import numpy as np
import scanpy as sc
import matplotlib.pyplot as plt
import seaborn as sns
from datetime import datetime

# 设置输出样式
plt.rcParams['figure.dpi'] = 300
plt.rcParams['savefig.dpi'] = 300
plt.rcParams['font.size'] = 10
sns.set_style("whitegrid")

def log(msg):
    timestamp = datetime.now().strftime("[%H:%M:%S]")
    print(f"{timestamp} {msg}", flush=True)

def main():
    log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    log("🎨 pySCENIC Visualization")
    log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    
    # Paths
    export_dir = "results/python_export"
    pyscenic_dir = "results/pyscenic_output"
    viz_dir = os.path.join(pyscenic_dir, "visualizations")
    os.makedirs(viz_dir, exist_ok=True)
    
    log(f"Output directory: {viz_dir}")
    
    # ============================================================================
    # Load data
    # ============================================================================
    log("\n[1/7] Loading data...")
    
    # Load metadata
    metadata = pd.read_csv(os.path.join(export_dir, "metadata.csv"), index_col=0)
    log(f"  - Metadata: {metadata.shape}")
    
    # Load UMAP
    umap_coords = pd.read_csv(os.path.join(export_dir, "umap_coords.csv"), index_col=0)
    log(f"  - UMAP: {umap_coords.shape}")
    
    # Load AUC matrix
    auc_mtx = pd.read_csv(os.path.join(pyscenic_dir, "auc_matrix.csv"), index_col=0)
    log(f"  - AUC matrix: {auc_mtx.shape}")
    log(f"  - AUC index: {auc_mtx.index[:3].tolist()}")
    log(f"  - AUC columns: {auc_mtx.columns[:3].tolist()}")
    
    # Load regulons info
    regulons_df = pd.read_csv(os.path.join(pyscenic_dir, "regulons_with_motifs.csv"))
    log(f"  - Regulons: {len(regulons_df)} entries")
    
    # ============================================================================
    # Prepare data
    # ============================================================================
    log("\n[2/7] Preparing data...")
    
    # Create AnnData object for easier manipulation
    adata = sc.AnnData(X=np.zeros((len(metadata), 100)))  # Dummy X
    adata.obs = metadata
    adata.obsm['X_umap'] = umap_coords.values
    
    # Add AUC matrix - check dimensions
    log(f"  - AUC matrix shape: {auc_mtx.shape}")
    log(f"  - Expected cells: {adata.n_obs}")
    
    # Determine correct orientation
    if auc_mtx.shape[0] == adata.n_obs:
        # Already cells × regulons
        adata.obsm['regulon_activity'] = auc_mtx.values
        log(f"  ✓ AUC matrix is cells × regulons: {auc_mtx.shape}")
    elif auc_mtx.shape[1] == adata.n_obs:
        # regulons × cells, need transpose
        adata.obsm['regulon_activity'] = auc_mtx.T.values
        log(f"  ✓ Transposed AUC matrix to cells × regulons: {auc_mtx.T.shape}")
    else:
        log(f"  ❌ ERROR: AUC matrix dimensions don't match!")
        return
    
    regulon_names = auc_mtx.columns.tolist() if auc_mtx.shape[0] == adata.n_obs else auc_mtx.index.tolist()
    log(f"  - Regulon names: {len(regulon_names)}")
    
    # ============================================================================
    # Visualization 1: Top regulons heatmap
    # ============================================================================
    log("\n[3/7] Creating top regulons heatmap...")
    
    fig, ax = plt.subplots(figsize=(14, 10))
    
    # Get top 20 regulons by variance
    auc_var = np.var(adata.obsm['regulon_activity'], axis=0)
    top_idx = np.argsort(auc_var)[-20:][::-1]
    top_regulons = [regulon_names[i] for i in top_idx]
    
    # Create heatmap data
    heatmap_data = adata.obsm['regulon_activity'][:, top_idx]
    
    # Sort by cell type if available
    if 'celltype_major' in adata.obs.columns:
        sort_idx = np.argsort(adata.obs['celltype_major'].values)
        heatmap_data = heatmap_data[sort_idx, :]
        
        # Add cell type colors
        cell_types = adata.obs['celltype_major'].values[sort_idx]
        unique_types = sorted(set(cell_types))
        colors = plt.cm.tab10(np.linspace(0, 1, len(unique_types)))
        type_to_color = {ct: colors[i] for i, ct in enumerate(unique_types)}
        cell_colors = [type_to_color[ct] for ct in cell_types]
        
        # Plot with cell type annotation
        from matplotlib.patches import Rectangle
        im = ax.imshow(heatmap_data.T, aspect='auto', cmap='RdBu_r', vmin=-1, vmax=1)
        ax.set_yticks(range(len(top_regulons)))
        ax.set_yticklabels(top_regulons, fontsize=8)
        ax.set_xlabel('Cells (sorted by cell type)', fontsize=10)
        ax.set_ylabel('Top 20 Regulons', fontsize=10)
        ax.set_title('Top 20 Regulons Activity Heatmap', fontsize=12, fontweight='bold')
        
        # Add colorbar
        cbar = plt.colorbar(im, ax=ax)
        cbar.set_label('AUC Score', rotation=270, labelpad=20)
    else:
        im = ax.imshow(heatmap_data.T, aspect='auto', cmap='RdBu_r')
        ax.set_yticks(range(len(top_regulons)))
        ax.set_yticklabels(top_regulons, fontsize=8)
        ax.set_xlabel('Cells', fontsize=10)
        ax.set_ylabel('Top 20 Regulons', fontsize=10)
        ax.set_title('Top 20 Regulons Activity Heatmap', fontsize=12, fontweight='bold')
        plt.colorbar(im, ax=ax, label='AUC Score')
    
    plt.tight_layout()
    plt.savefig(os.path.join(viz_dir, "01_top_regulons_heatmap.pdf"), bbox_inches='tight')
    plt.close()
    log(f"  ✓ Saved: 01_top_regulons_heatmap.pdf")
    
    # ============================================================================
    # Visualization 2: Mean regulon activity by cell type
    # ============================================================================
    log("\n[4/7] Creating mean regulon activity by cell type...")
    
    if 'celltype_major' in adata.obs.columns:
        # Calculate mean activity per cell type
        mean_activity = pd.DataFrame(
            adata.obsm['regulon_activity'],
            index=adata.obs_names,
            columns=regulon_names
        ).groupby(adata.obs['celltype_major']).mean()
        
        # Plot top regulons per cell type
        fig, ax = plt.subplots(figsize=(16, 10))
        
        # Get top 25 regulons
        top_idx = np.argsort(np.var(mean_activity.values, axis=0))[-25:][::-1]
        plot_data = mean_activity.iloc[:, top_idx]
        
        im = ax.imshow(plot_data.T, aspect='auto', cmap='viridis')
        ax.set_yticks(range(len(plot_data.columns)))
        ax.set_yticklabels(plot_data.columns, fontsize=8)
        ax.set_xticks(range(len(plot_data.index)))
        ax.set_xticklabels(plot_data.index, rotation=45, ha='right', fontsize=9)
        ax.set_xlabel('Cell Type', fontsize=11, fontweight='bold')
        ax.set_ylabel('Regulon', fontsize=11, fontweight='bold')
        ax.set_title('Mean Regulon Activity by Cell Type (Top 25)', fontsize=13, fontweight='bold')
        
        cbar = plt.colorbar(im, ax=ax)
        cbar.set_label('Mean AUC Score', rotation=270, labelpad=20, fontsize=10)
        
        plt.tight_layout()
        plt.savefig(os.path.join(viz_dir, "02_mean_activity_by_celltype.pdf"), bbox_inches='tight')
        plt.close()
        log(f"  ✓ Saved: 02_mean_activity_by_celltype.pdf")
        
        # Save as CSV
        mean_activity.to_csv(os.path.join(pyscenic_dir, "mean_regulon_activity_by_celltype.csv"))
        log(f"  ✓ Saved: mean_regulon_activity_by_celltype.csv")
    else:
        log(f"  ⚠ Skipped: No celltype_major column in metadata")
    
    # ============================================================================
    # Visualization 3: UMAP with top regulon activities
    # ============================================================================
    log("\n[5/7] Creating UMAP plots with regulon activities...")
    
    # Select top 6 regulons by variance
    auc_var = np.var(adata.obsm['regulon_activity'], axis=0)
    top6_idx = np.argsort(auc_var)[-6:][::-1]
    top6_regulons = [regulon_names[i] for i in top6_idx]
    
    fig, axes = plt.subplots(2, 3, figsize=(18, 12))
    axes = axes.flatten()
    
    for i, regulon in enumerate(top6_regulons):
        ax = axes[i]
        idx = regulon_names.index(regulon)
        activity = adata.obsm['regulon_activity'][:, idx]
        
        scatter = ax.scatter(
            adata.obsm['X_umap'][:, 0],
            adata.obsm['X_umap'][:, 1],
            c=activity,
            cmap='viridis',
            s=10,
            alpha=0.8
        )
        ax.set_xlabel('UMAP 1', fontsize=10)
        ax.set_ylabel('UMAP 2', fontsize=10)
        ax.set_title(f'{regulon}\nActivity', fontsize=11, fontweight='bold')
        plt.colorbar(scatter, ax=ax, label='AUC')
    
    plt.suptitle('Top 6 Regulon Activities on UMAP', fontsize=14, fontweight='bold', y=0.995)
    plt.tight_layout()
    plt.savefig(os.path.join(viz_dir, "03_umap_top_regulons.pdf"), bbox_inches='tight')
    plt.close()
    log(f"  ✓ Saved: 03_umap_top_regulons.pdf")
    
    # ============================================================================
    # Visualization 4: Regulon network (top regulons)
    # ============================================================================
    log("\n[6/7] Creating regulon network visualization...")
    
    # Load adjacencies
    adj_file = os.path.join(pyscenic_dir, "adjacencies.csv")
    if os.path.exists(adj_file):
        # Read only first 100k lines for speed
        adj = pd.read_csv(adj_file, nrows=100000)
        log(f"  - Loaded {len(adj)} adjacencies (subset)")
        
        # Filter for top regulons
        top10_regulons = [regulon_names[i] for i in np.argsort(auc_var)[-10:][::-1]]
        adj_top = adj[adj['TF'].isin(top10_regulons)]
        
        # Count targets per TF
        tf_counts = adj_top['TF'].value_counts()
        
        fig, ax = plt.subplots(figsize=(12, 8))
        bars = ax.barh(range(len(tf_counts)), tf_counts.values, color='steelblue')
        ax.set_yticks(range(len(tf_counts)))
        ax.set_yticklabels(tf_counts.index, fontsize=10)
        ax.set_xlabel('Number of Target Genes', fontsize=11, fontweight='bold')
        ax.set_ylabel('Transcription Factor', fontsize=11, fontweight='bold')
        ax.set_title('Top 10 Regulons: Target Gene Counts', fontsize=13, fontweight='bold')
        ax.grid(axis='x', alpha=0.3)
        
        # Add value labels
        for i, (bar, val) in enumerate(zip(bars, tf_counts.values)):
            ax.text(val + max(tf_counts.values)*0.01, i, f'{val:,}', 
                   va='center', fontsize=9)
        
        plt.tight_layout()
        plt.savefig(os.path.join(viz_dir, "04_regulon_target_counts.pdf"), bbox_inches='tight')
        plt.close()
        log(f"  ✓ Saved: 04_regulon_target_counts.pdf")
    else:
        log(f"  ⚠ Skipped: adjacencies.csv not found")
    
    # ============================================================================
    # Visualization 5: Regulon activity distribution
    # ============================================================================
    log("\n[7/7] Creating regulon activity distribution...")
    
    fig, axes = plt.subplots(2, 2, figsize=(14, 10))
    
    # 1. Overall distribution
    ax = axes[0, 0]
    all_activities = adata.obsm['regulon_activity'].flatten()
    ax.hist(all_activities, bins=50, color='steelblue', alpha=0.7, edgecolor='black')
    ax.set_xlabel('AUC Score', fontsize=10)
    ax.set_ylabel('Frequency', fontsize=10)
    ax.set_title('Overall Regulon Activity Distribution', fontsize=11, fontweight='bold')
    ax.grid(alpha=0.3)
    
    # 2. Top regulon comparison
    ax = axes[0, 1]
    top5_idx = np.argsort(auc_var)[-5:][::-1]
    violin_data = [adata.obsm['regulon_activity'][:, i] for i in top5_idx]
    violin_labels = [regulon_names[i].split('(')[0][:15] for i in top5_idx]
    
    parts = ax.violinplot(violin_data, positions=range(len(violin_labels)), showmeans=True)
    ax.set_xticks(range(len(violin_labels)))
    ax.set_xticklabels(violin_labels, rotation=45, ha='right', fontsize=9)
    ax.set_ylabel('AUC Score', fontsize=10)
    ax.set_title('Top 5 Regulons Activity Distribution', fontsize=11, fontweight='bold')
    ax.grid(alpha=0.3)
    
    # 3. Activity by cell type (if available)
    if 'celltype_major' in adata.obs.columns:
        ax = axes[1, 0]
        cell_types = adata.obs['celltype_major'].unique()
        mean_acts = [adata.obsm['regulon_activity'][adata.obs['celltype_major'] == ct].mean() 
                     for ct in cell_types]
        bars = ax.bar(range(len(cell_types)), mean_acts, color='coral', alpha=0.7, edgecolor='black')
        ax.set_xticks(range(len(cell_types)))
        ax.set_xticklabels(cell_types, rotation=45, ha='right', fontsize=9)
        ax.set_ylabel('Mean AUC Score', fontsize=10)
        ax.set_title('Mean Regulon Activity by Cell Type', fontsize=11, fontweight='bold')
        ax.grid(alpha=0.3)
    else:
        axes[1, 0].text(0.5, 0.5, 'Cell type info\nnot available', 
                       ha='center', va='center', fontsize=12)
        axes[1, 0].axis('off')
    
    # 4. Summary statistics
    ax = axes[1, 1]
    ax.axis('off')
    
    summary_text = f"""
    pySCENIC Analysis Summary
    ━━━━━━━━━━━━━━━━━━━━━━━━━━━━━
    
    Total Regulons: {len(regulon_names)}
    Total Cells: {adata.n_obs:,}
    
    AUC Statistics:
    • Mean: {np.mean(all_activities):.3f}
    • Median: {np.median(all_activities):.3f}
    • Std Dev: {np.std(all_activities):.3f}
    • Min: {np.min(all_activities):.3f}
    • Max: {np.max(all_activities):.3f}
    
    Top 3 Most Variable Regulons:
    • {regulon_names[np.argsort(auc_var)[-1]].split('(')[0]}
    • {regulon_names[np.argsort(auc_var)[-2]].split('(')[0]}
    • {regulon_names[np.argsort(auc_var)[-3]].split('(')[0]}
    """
    
    ax.text(0.1, 0.9, summary_text, fontsize=10, verticalalignment='top',
           fontfamily='monospace', bbox=dict(boxstyle='round', facecolor='wheat', alpha=0.3))
    
    plt.suptitle('Regulon Activity Analysis Summary', fontsize=14, fontweight='bold', y=0.995)
    plt.tight_layout()
    plt.savefig(os.path.join(viz_dir, "05_activity_summary.pdf"), bbox_inches='tight')
    plt.close()
    log(f"  ✓ Saved: 05_activity_summary.pdf")
    
    # ============================================================================
    # Summary
    # ============================================================================
    log("\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    log("✅ Visualization Complete!")
    log("━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
    log(f"\n📊 Generated {len([f for f in os.listdir(viz_dir) if f.endswith('.pdf')])} PDF files")
    log(f"📁 Output directory: {viz_dir}")
    log("")
    log("Files created:")
    for f in sorted(os.listdir(viz_dir)):
        if f.endswith('.pdf'):
            size = os.path.getsize(os.path.join(viz_dir, f)) / 1024
            log(f"  • {f} ({size:.1f} KB)")

if __name__ == "__main__":
    main()



