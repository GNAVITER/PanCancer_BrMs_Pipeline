#!/bin/bash

# Setup Nextflow for PanCancer BrMs Pipeline

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🚀 Nextflow Setup and Verification"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# =============================================================================
# Step 1: Check if Nextflow is installed
# =============================================================================
echo "[1/5] Checking Nextflow installation..."

if command -v nextflow &> /dev/null; then
    VERSION=$(nextflow -version 2>&1 | grep "version" | awk '{print $3}')
    echo "✅ Nextflow is already installed: version $VERSION"
else
    echo "❌ Nextflow not found. Installing..."
    
    # Install via Conda (recommended)
    if command -v conda &> /dev/null; then
        echo "   Installing Nextflow via Conda..."
        conda install -c bioconda nextflow -y
        echo "✅ Nextflow installed via Conda"
    else
        # Install via direct download
        echo "   Installing Nextflow via direct download..."
        curl -s https://get.nextflow.io | bash
        chmod +x nextflow
        mkdir -p ~/.local/bin
        mv nextflow ~/.local/bin/
        export PATH="$HOME/.local/bin:$PATH"
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> ~/.zshrc
        echo "✅ Nextflow installed to ~/.local/bin/"
    fi
fi

# Verify installation
echo ""
nextflow -version
echo ""

# =============================================================================
# Step 2: Check Conda environments
# =============================================================================
echo "[2/5] Checking Conda environments..."

REQUIRED_ENVS=("pancancer_r" "pancancer_python")
MISSING_ENVS=()

for ENV in "${REQUIRED_ENVS[@]}"; do
    if conda env list | grep -q "^${ENV} "; then
        echo "✅ ${ENV} environment exists"
    else
        echo "❌ ${ENV} environment missing"
        MISSING_ENVS+=("$ENV")
    fi
done

if [ ${#MISSING_ENVS[@]} -gt 0 ]; then
    echo ""
    echo "⚠️  Missing environments: ${MISSING_ENVS[@]}"
    echo "   Run: bash environments/setup_environments.sh"
else
    echo "✅ All required Conda environments exist"
fi

echo ""

# =============================================================================
# Step 3: Check Docker (for hybrid/docker profiles)
# =============================================================================
echo "[3/5] Checking Docker setup..."

if ! command -v docker &> /dev/null; then
    echo "❌ Docker not found"
    echo "   Install Docker Desktop: https://www.docker.com/products/docker-desktop"
else
    if ! docker info &> /dev/null; then
        echo "❌ Docker daemon not running"
        echo "   Start Docker Desktop"
    else
        echo "✅ Docker is running"
        
        # Check for Docker image
        if docker images | grep -q "pancancer_brms/full-r-env"; then
            echo "✅ Docker image 'pancancer_brms/full-r-env:latest' exists"
        else
            echo "⚠️  Docker image 'pancancer_brms/full-r-env:latest' not found"
            echo "   Build it: bash docker/build_full_r_env.sh"
            echo "   (Required for hybrid and docker profiles)"
        fi
    fi
fi

echo ""

# =============================================================================
# Step 4: Validate pipeline
# =============================================================================
echo "[4/5] Validating Nextflow pipeline..."

cd "$(dirname "$0")/.."

if [ -f "main.nf" ]; then
    echo "✅ main.nf exists"
    
    # Check syntax
    if nextflow config main.nf -profile standard &> /dev/null; then
        echo "✅ Pipeline syntax is valid"
    else
        echo "❌ Pipeline syntax error"
        nextflow config main.nf -profile standard
    fi
else
    echo "❌ main.nf not found"
fi

# Check config files
CONFIG_FILES=("nextflow.config" "conf/base.config" "conf/standard.config" "conf/hybrid.config" "conf/docker.config")
for FILE in "${CONFIG_FILES[@]}"; do
    if [ -f "$FILE" ]; then
        echo "✅ $FILE exists"
    else
        echo "❌ $FILE missing"
    fi
done

echo ""

# =============================================================================
# Step 5: Check test data
# =============================================================================
echo "[5/5] Checking test data..."

if [ -f "results/test_output/seurat_qc.rds" ]; then
    echo "✅ Test Seurat RDS exists"
    TEST_DATA_READY=true
else
    echo "❌ Test Seurat RDS not found: results/test_output/seurat_qc.rds"
    TEST_DATA_READY=false
fi

if [ -d "/Users/khugjil-devstation/Downloads/google-chrome/CID44971" ]; then
    echo "✅ Raw 10x data exists: CID44971"
else
    echo "⚠️  Raw 10x data not found"
fi

echo ""

# =============================================================================
# Summary
# =============================================================================
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "📊 Setup Summary"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

if [ ${#MISSING_ENVS[@]} -eq 0 ] && [ -f "main.nf" ] && docker info &> /dev/null 2>&1; then
    echo "✅ Nextflow pipeline is ready to run!"
    echo ""
    echo "🚀 Quick Start Commands:"
    echo ""
    if [ "$TEST_DATA_READY" = true ]; then
        echo "   # Test with existing Seurat RDS"
        echo "   nextflow run main.nf -profile hybrid \\"
        echo "     --input results/test_output/seurat_qc.rds \\"
        echo "     --skip_qc \\"
        echo "     --outdir results/nextflow_test"
    else
        echo "   # Run full pipeline"
        echo "   nextflow run main.nf -profile hybrid \\"
        echo "     --input /path/to/10x/data/ \\"
        echo "     --outdir results/nextflow_full"
    fi
    echo ""
    echo "   # View help"
    echo "   nextflow run main.nf --help"
    echo ""
    echo "📚 Documentation:"
    echo "   - Quick Start: NEXTFLOW_QUICKSTART.md"
    echo "   - Implementation: NEXTFLOW_IMPLEMENTATION_COMPLETE.md"
else
    echo "⚠️  Some components are missing:"
    if [ ${#MISSING_ENVS[@]} -gt 0 ]; then
        echo "   - Conda environments: ${MISSING_ENVS[@]}"
        echo "     Fix: bash environments/setup_environments.sh"
    fi
    if ! docker info &> /dev/null 2>&1; then
        echo "   - Docker not running"
        echo "     Fix: Start Docker Desktop"
    fi
    if ! docker images | grep -q "pancancer_brms/full-r-env"; then
        echo "   - Docker image missing (optional for standard profile)"
        echo "     Fix: bash docker/build_full_r_env.sh"
    fi
    echo ""
    echo "   Complete the fixes above, then run this script again."
fi

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"


