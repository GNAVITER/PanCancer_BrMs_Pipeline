#!/usr/bin/env nextflow

/*
 * ============================================================================
 * PanCancer Brain Metastasis Single-Cell Analysis Pipeline
 * ============================================================================
 * 
 * A comprehensive automated pipeline for single-cell transcriptomics analysis
 * of pan-cancer brain metastasis samples.
 * 
 * Author: PanCancer BrMs Project
 * Version: 1.0.0
 * Platform: Mac Mini M4 Pro / Linux / HPC
 * 
 * Tools Integrated (15 tools):
 *   - Seurat QC & Clustering
 *   - InferCNV (CNV inference)
 *   - CellChat (cell communication)
 *   - LIANA (multi-method CCC)
 *   - NicheNet (ligand-target prediction)
 *   - DoRothEA (TF activity)
 *   - pySCENIC (GRN inference)
 *   - Destiny (pseudotime)
 *   - NMF (meta-programs)
 *   - scDblFinder (doublet detection)
 *   - enrichR (functional enrichment)
 *   - Gseapy (enrichment analysis)
 *   - CopyKAT (CNV classification)
 *   - CINmetrics (chromosomal instability)
 *   - scVI (batch integration, optional)
 */

nextflow.enable.dsl = 2

// =============================================================================
// Help Message
// =============================================================================

def helpMessage() {
    log.info"""
    ============================================================================
    PanCancer BrMs Pipeline v${workflow.manifest.version}
    ============================================================================
    
    Usage:
      nextflow run main.nf -profile standard --input /path/to/data
    
    Mandatory arguments:
      --input               Path to input data directory (10x MTX format)
                            OR path to Seurat RDS file
      -profile              Configuration profile (standard, docker, hybrid)
    
    Optional arguments:
      --outdir              Output directory (default: ${params.outdir})
      --sample_id           Sample ID (default: auto-detect from path)
      --celltype_column     Metadata column for cell types (default: ${params.celltype_column})
      --max_memory          Maximum memory (default: ${params.max_memory})
      --max_cpus            Maximum CPUs (default: ${params.max_cpus})
      
    Tool switches (set to false to disable):
      --run_seurat          Run Seurat QC (default: ${params.run_seurat})
      --run_scdblfinder     Run scDblFinder (default: ${params.run_scdblfinder})
      --run_infercnv        Run InferCNV (default: ${params.run_infercnv})
      --run_cellchat        Run CellChat (default: ${params.run_cellchat})
      --run_liana           Run LIANA (default: ${params.run_liana})
      --run_nichenet        Run NicheNet (default: ${params.run_nichenet})
      --run_dorothea        Run DoRothEA (default: ${params.run_dorothea})
      --run_destiny         Run Destiny (default: ${params.run_destiny})
      --run_nmf             Run NMF (default: ${params.run_nmf})
      --run_enrichr         Run enrichR (default: ${params.run_enrichr})
      --run_gsva            Run GSVA (default: ${params.run_gsva})
      --run_copykat         Run CopyKAT (default: ${params.run_copykat})
      --run_cinmetrics      Run CINmetrics (default: ${params.run_cinmetrics})
      --run_pyscenic        Run pySCENIC (default: ${params.run_pyscenic})
      --run_gseapy          Run Gseapy (default: ${params.run_gseapy})
      --run_scvi            Run scVI (default: ${params.run_scvi})
    
    Advanced options:
      --skip_qc             Skip QC (use existing Seurat object)
      --threads             Number of threads per process (default: 4)
      --pyscenic_db         Path to pySCENIC databases (default: data/pyscenic_databases)
    
    Examples:
      # Run full pipeline with 10x data
      nextflow run main.nf -profile standard --input /path/to/CID44971/
      
      # Run with existing Seurat RDS
      nextflow run main.nf -profile standard --input results/test_output/seurat_qc.rds --skip_qc
      
      # Run only specific tools
      nextflow run main.nf --run_cellchat --run_liana --run_pyscenic \\
        --run_seurat=false --run_infercnv=false
      
      # Use Docker for problematic tools
      nextflow run main.nf -profile hybrid --input /path/to/data
    
    ============================================================================
    """.stripIndent()
}

if (params.help) {
    helpMessage()
    exit 0
}

// =============================================================================
// Parameter Summary
// =============================================================================

log.info """
============================================================================
PanCancer BrMs Pipeline v${workflow.manifest.version}
============================================================================
Input            : ${params.input}
Output directory : ${params.outdir}
Sample ID        : ${params.sample_id}
Profile          : ${workflow.profile}
Max memory       : ${params.max_memory}
Max CPUs         : ${params.max_cpus}
Threads          : ${params.threads}

Enabled tools:
  Seurat QC      : ${params.run_seurat}
  scDblFinder    : ${params.run_scdblfinder}
  InferCNV       : ${params.run_infercnv}
  CellChat       : ${params.run_cellchat}
  LIANA          : ${params.run_liana}
  NicheNet       : ${params.run_nichenet}
  DoRothEA       : ${params.run_dorothea}
  Destiny        : ${params.run_destiny}
  NMF            : ${params.run_nmf}
  enrichR        : ${params.run_enrichr}
  GSVA           : ${params.run_gsva}
  CopyKAT        : ${params.run_copykat}
  CINmetrics     : ${params.run_cinmetrics}
  pySCENIC       : ${params.run_pyscenic}
  Gseapy         : ${params.run_gseapy}
  scVI           : ${params.run_scvi}
============================================================================
""".stripIndent()

// =============================================================================
// PROCESS DEFINITIONS
// =============================================================================

/*
 * PROCESS 01: Seurat QC and Clustering
 */
process SEURAT_QC {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/01_seurat_qc", mode: 'copy'
    
    input:
    tuple val(sample_id), path(input_data)
    
    output:
    tuple val(sample_id), path("seurat_qc.rds"), emit: rds
    path "*.pdf", optional: true
    path "*.csv", optional: true
    
    when:
    params.run_seurat && !params.skip_qc
    
    script:
    """
    Rscript ${projectDir}/bin/R/01_seurat_qc.R \\
        ${input_data} \\
        seurat_qc.rds \\
        ${sample_id}
    """
}

/*
 * PROCESS 10: scDblFinder - Doublet Detection
 */
process SCDBLFINDER {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/10_scdblfinder", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_doublets_removed.rds"), emit: rds
    path "*.pdf"
    path "*.csv"
    
    when:
    params.run_scdblfinder
    
    script:
    """
    Rscript ${projectDir}/bin/R/10_scdblfinder.R \\
        ${rds_file} \\
        .
    """
}

/*
 * PROCESS 06: InferCNV Analysis
 */
process INFERCNV {
    tag "$sample_id"
    label 'process_high'
    label 'process_long'
    publishDir "${params.outdir}/06_infercnv", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("infercnv_obj.rds"), emit: results
    path "*.txt"
    path "*.png", optional: true
    path "*.pdf", optional: true
    
    when:
    params.run_infercnv
    
    script:
    def ref_celltypes = params.infercnv_ref_celltypes ?: "Oligodendrocytes,OPCs"
    """
    Rscript ${projectDir}/bin/R/06_infercnv.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column} \\
        "${ref_celltypes}"
    """
}

/*
 * PROCESS 04: CellChat Network Analysis
 */
process CELLCHAT {
    tag "$sample_id"
    label 'process_medium'
    label 'use_docker'
    publishDir "${params.outdir}/04_cellchat", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("cellchat_object.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_cellchat
    
    script:
    """
    Rscript ${projectDir}/bin/R/04_cellchat_improved.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 03: LIANA Multi-method Cell Communication
 */
process LIANA {
    tag "$sample_id"
    label 'process_high'
    label 'use_docker'
    publishDir "${params.outdir}/03_liana", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("liana_results.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_liana
    
    script:
    """
    Rscript ${projectDir}/bin/R/03_liana.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 05: NicheNet Ligand-Target Prediction
 */
process NICHENET {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/05_nichenet", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("nichenet_results.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_nichenet
    
    script:
    def sender = params.nichenet_sender ?: "CAFs"
    def receiver = params.nichenet_receiver ?: "Endothelial"
    """
    Rscript ${projectDir}/bin/R/05_nichenet.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column} \\
        "${sender}" \\
        "${receiver}"
    """
}

/*
 * PROCESS 07: DoRothEA TF Activity
 */
process DOROTHEA {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/07_dorothea", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_tf_activity.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_dorothea
    
    script:
    """
    Rscript ${projectDir}/bin/R/07_dorothea.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 08: Destiny - Diffusion Maps & Pseudotime
 */
process DESTINY {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/08_destiny", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_destiny.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_destiny
    
    script:
    """
    Rscript ${projectDir}/bin/R/08_destiny.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 09: NMF - Meta-program Discovery
 */
process NMF {
    tag "$sample_id"
    label 'process_high'
    publishDir "${params.outdir}/09_nmf", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_nmf.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_nmf
    
    script:
    """
    Rscript ${projectDir}/bin/R/09_nmf.R \\
        ${rds_file} \\
        .
    """
}

/*
 * PROCESS 12: enrichR - Functional Enrichment
 */
process ENRICHR {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/12_enrichr", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("enrichr_results.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_enrichr
    
    script:
    """
    Rscript ${projectDir}/bin/R/12_enrichr.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 11: GSVA - Gene Set Variation Analysis
 */
process GSVA {
    tag "$sample_id"
    label 'process_medium'
    label 'use_docker'
    publishDir "${params.outdir}/11_gsva", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_gsva.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    path "*.gmt", optional: true
    
    when:
    params.run_gsva
    
    script:
    """
    Rscript ${projectDir}/bin/R/11_gsva.R \\
        ${rds_file} \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 14: CopyKAT - CNV Classification
 */
process COPYKAT {
    tag "$sample_id"
    label 'process_high'
    label 'process_long'
    label 'use_docker'
    publishDir "${params.outdir}/14_copykat", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_copykat.rds"), emit: rds
    path "copykat_results.txt"
    path "*.pdf"
    
    when:
    params.run_copykat
    
    script:
    """
    Rscript ${projectDir}/bin/R/14_copykat.R \\
        ${rds_file} \\
        . \\
        ${sample_id}
    """
}

/*
 * PROCESS 15: CINmetrics - Chromosomal Instability
 */
process CINMETRICS {
    tag "$sample_id"
    label 'process_low'
    publishDir "${params.outdir}/15_cinmetrics", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), path("seurat_with_cin_metrics.rds"), emit: results
    path "*.csv"
    path "*.pdf"
    
    when:
    params.run_cinmetrics
    
    script:
    """
    Rscript ${projectDir}/bin/R/15_cinmetrics_from_copykat.R \\
        ${rds_file} \\
        .
    """
}

/*
 * PROCESS: Export Seurat for Python
 */
process EXPORT_FOR_PYTHON {
    tag "$sample_id"
    label 'process_low'
    publishDir "${params.outdir}/python_export", mode: 'copy'
    
    input:
    tuple val(sample_id), path(rds_file)
    
    output:
    tuple val(sample_id), 
          path("expression.mtx"), 
          path("metadata.csv"), 
          path("umap_coords.csv"), 
          path("genes.csv"), emit: data
    
    when:
    params.run_pyscenic || params.run_gseapy
    
    script:
    """
    Rscript ${projectDir}/bin/R/export_seurat_for_python.R \\
        ${rds_file} \\
        .
    """
}

/*
 * PROCESS: pySCENIC - GRN Inference
 */
process PYSCENIC {
    tag "$sample_id"
    label 'process_high'
    label 'process_long'
    publishDir "${params.outdir}/pyscenic_output", mode: 'copy'
    
    input:
    tuple val(sample_id), path(mtx), path(metadata), path(umap), path(genes)
    
    output:
    tuple val(sample_id), path("adjacencies.csv"), emit: adjacencies
    tuple val(sample_id), path("regulons_with_motifs.csv"), emit: regulons
    tuple val(sample_id), path("auc_matrix.csv"), emit: auc
    path "*.loom"
    path "*.pdf", optional: true
    
    when:
    params.run_pyscenic
    
    script:
    def db_dir = params.pyscenic_db ?: "${projectDir}/data/pyscenic_databases"
    """
    python ${projectDir}/bin/Python/pyscenic_complete.py \\
        . \\
        . \\
        ${params.celltype_column} \\
        ${db_dir}
    
    # Generate visualizations
    python ${projectDir}/bin/Python/pyscenic_visualize.py
    """
}

/*
 * PROCESS 13: Gseapy - Enrichment Analysis
 */
process GSEAPY {
    tag "$sample_id"
    label 'process_medium'
    publishDir "${params.outdir}/gseapy_output", mode: 'copy'
    
    input:
    tuple val(sample_id), path(mtx), path(metadata), path(umap), path(genes)
    
    output:
    path "*.csv"
    path "*.pdf"
    path "*.png", optional: true
    
    when:
    params.run_gseapy
    
    script:
    """
    python ${projectDir}/bin/Python/13_gseapy_enrichment.py \\
        . \\
        . \\
        ${params.celltype_column}
    """
}

/*
 * PROCESS 02: scVI - Batch Integration (Optional)
 */
process SCVI {
    tag "$sample_id"
    label 'process_high'
    publishDir "${params.outdir}/02_scvi", mode: 'copy'
    
    input:
    tuple val(sample_id), path(mtx), path(metadata), path(umap), path(genes)
    
    output:
    tuple val(sample_id), path("scvi_integrated.h5ad"), emit: h5ad
    path "*.pdf", optional: true
    
    when:
    params.run_scvi
    
    script:
    """
    python ${projectDir}/bin/Python/02_scvi_integration.py \\
        . \\
        . \\
        batch \\
        ${params.scvi_n_latent}
    """
}

// =============================================================================
// WORKFLOW DEFINITIONS
// =============================================================================

/*
 * WORKFLOW: Main Pipeline
 */
workflow {
    // =========================================================================
    // Input Handling
    // =========================================================================
    
    def sample_id = params.sample_id ?: file(params.input).name.replaceAll(/\/$/, '')
    
    ch_input = Channel.value([sample_id, file(params.input)])
    
    // =========================================================================
    // Stage 1: QC and Preprocessing
    // =========================================================================
    
    if (params.skip_qc) {
        // Use existing Seurat RDS
        ch_seurat = Channel.value([sample_id, file(params.input)])
    } else {
        // Run Seurat QC
        SEURAT_QC(ch_input)
        ch_seurat = SEURAT_QC.out.rds
    }
    
    // Optional: Doublet detection (should run early)
    if (params.run_scdblfinder) {
        SCDBLFINDER(ch_seurat)
        ch_seurat_clean = SCDBLFINDER.out.rds
    } else {
        ch_seurat_clean = ch_seurat
    }
    
    // =========================================================================
    // Stage 2: CNV Analysis (Independent)
    // =========================================================================
    
    if (params.run_infercnv) {
        INFERCNV(ch_seurat_clean)
    }
    
    if (params.run_copykat) {
        COPYKAT(ch_seurat_clean)
        ch_copykat_rds = COPYKAT.out.rds
        
        // CINmetrics depends on CopyKAT
        if (params.run_cinmetrics) {
            CINMETRICS(ch_copykat_rds)
        }
    }
    
    // =========================================================================
    // Stage 3: Cell Communication (Independent)
    // =========================================================================
    
    if (params.run_cellchat) {
        CELLCHAT(ch_seurat_clean)
    }
    
    if (params.run_liana) {
        LIANA(ch_seurat_clean)
    }
    
    if (params.run_nichenet) {
        NICHENET(ch_seurat_clean)
    }
    
    // =========================================================================
    // Stage 4: Regulatory Networks (Independent)
    // =========================================================================
    
    if (params.run_dorothea) {
        DOROTHEA(ch_seurat_clean)
    }
    
    // =========================================================================
    // Stage 5: Trajectory & Meta-programs (Independent)
    // =========================================================================
    
    if (params.run_destiny) {
        DESTINY(ch_seurat_clean)
    }
    
    if (params.run_nmf) {
        NMF(ch_seurat_clean)
    }
    
    // =========================================================================
    // Stage 6: Functional Enrichment (Independent)
    // =========================================================================
    
    if (params.run_enrichr) {
        ENRICHR(ch_seurat_clean)
    }
    
    if (params.run_gsva) {
        GSVA(ch_seurat_clean)
    }
    
    // =========================================================================
    // Stage 7: Python-based Analyses (Requires Export)
    // =========================================================================
    
    if (params.run_pyscenic || params.run_gseapy || params.run_scvi) {
        EXPORT_FOR_PYTHON(ch_seurat_clean)
        ch_python_data = EXPORT_FOR_PYTHON.out.data
        
        if (params.run_pyscenic) {
            PYSCENIC(ch_python_data)
        }
        
        if (params.run_gseapy) {
            GSEAPY(ch_python_data)
        }
        
        if (params.run_scvi) {
            SCVI(ch_python_data)
        }
    }
}

/*
 * WORKFLOW: Completion Handler
 */
workflow.onComplete {
    def status = workflow.success ? '✅ SUCCESS' : '❌ FAILED'
    def duration = workflow.duration
    
    log.info """
    ============================================================================
    Pipeline Execution Summary
    ============================================================================
    Status           : ${status}
    Start time       : ${workflow.start}
    Completion time  : ${workflow.complete}
    Duration         : ${duration}
    Output directory : ${params.outdir}
    
    Results:
    ============================================================================
    """.stripIndent()
    
    if (workflow.success) {
        log.info """
    ✅ All tasks completed successfully!
    
    📁 Results are available in: ${params.outdir}/
    
    Key outputs:
      - Seurat QC:      ${params.outdir}/01_seurat_qc/
      - Cell Comms:     ${params.outdir}/03_liana/ & 04_cellchat/
      - CNV Analysis:   ${params.outdir}/06_infercnv/ & 14_copykat/
      - GRN Inference:  ${params.outdir}/pyscenic_output/
      - Enrichment:     ${params.outdir}/11_gsva/ & 12_enrichr/ & gseapy_output/
    
    📊 Next steps:
      1. Review QC metrics and clustering results
      2. Examine cell communication networks
      3. Analyze regulatory networks and TF activities
      4. Integrate findings for publication
    
    ============================================================================
        """.stripIndent()
    } else {
        log.info """
    ❌ Pipeline failed!
    
    Error report : ${workflow.errorReport}
    Error message: ${workflow.errorMessage}
    
    💡 Troubleshooting:
      1. Check log files in: work/
      2. Review error messages above
      3. Verify input data integrity
      4. Check resource availability (memory/CPU)
      5. Try running individual tools manually for debugging
    
    ============================================================================
        """.stripIndent()
    }
}

/*
 * WORKFLOW: Error Handler
 */
workflow.onError {
    log.error """
    ============================================================================
    ❌ Pipeline Error
    ============================================================================
    Error message: ${workflow.errorMessage}
    Error report : ${workflow.errorReport}
    
    Failed task:
      Name  : ${task?.name}
      Status: ${task?.exitStatus}
      Folder: ${task?.workDir}
    
    ============================================================================
    """.stripIndent()
}
