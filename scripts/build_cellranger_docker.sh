#!/bin/bash

# Build CellRanger Docker Image
# WARNING: This will take 30-60 minutes and download ~2GB

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🏗️  Building CellRanger Docker Image"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# Check Docker
if ! command -v docker &> /dev/null; then
    echo "❌ Docker not found. Please install Docker Desktop."
    exit 1
fi

if ! docker info &> /dev/null; then
    echo "❌ Docker daemon is not running. Please start Docker Desktop."
    exit 1
fi

echo "📋 Build Information:"
echo "   • Image name: pancancer/cellranger:8.0.0"
echo "   • Platform: linux/amd64 (x86_64 emulation)"
echo "   • Download size: ~2 GB"
echo "   • Final image size: ~5 GB"
echo "   • Estimated time: 30-60 minutes"
echo ""

# Confirm
read -p "❓ Continue with build? (y/N): " -n 1 -r
echo
if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo "❌ Build cancelled"
    exit 0
fi

echo ""
echo "🚀 Starting build..."
echo "   Log: docker/cellranger_build.log"
echo ""

# Build
docker build \
    --platform linux/amd64 \
    -t pancancer/cellranger:8.0.0 \
    -f docker/Dockerfile.cellranger \
    . 2>&1 | tee docker/cellranger_build.log

# Verify
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Build Complete"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📊 Image Info:"
docker images | grep cellranger
echo ""

echo "🧪 Testing installation..."
docker run --rm --platform linux/amd64 pancancer/cellranger:8.0.0 cellranger --version
echo ""

echo "✅ CellRanger is ready to use!"
echo ""
echo "📝 Usage examples:"
echo ""
echo "   1. Interactive shell:"
echo "      docker run -it --rm --platform linux/amd64 \\"
echo "        -v /path/to/data:/data \\"
echo "        pancancer/cellranger:8.0.0 /bin/bash"
echo ""
echo "   2. Run cellranger count:"
echo "      docker run --rm --platform linux/amd64 \\"
echo "        -v /path/to/fastqs:/fastqs \\"
echo "        -v /path/to/output:/output \\"
echo "        -v /path/to/reference:/reference \\"
echo "        --memory=20g --cpus=8 \\"
echo "        pancancer/cellranger:8.0.0 \\"
echo "        cellranger count \\"
echo "          --id=sample01 \\"
echo "          --fastqs=/fastqs \\"
echo "          --transcriptome=/reference/refdata-gex-GRCh38-2020-A \\"
echo "          --localcores=8 \\"
echo "          --localmem=20"
echo ""



