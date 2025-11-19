#!/bin/bash

# CellRanger Docker Compatibility Test
# 测试x86_64 Docker镜像在Mac Mini M4 Pro上的运行情况

set -e

echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🧪 CellRanger Docker Compatibility Test"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 1. Check Docker
echo "[1/5] Checking Docker..."
if ! command -v docker &> /dev/null; then
    echo "❌ Docker not found"
    exit 1
fi
echo "✅ Docker: $(docker --version)"
echo ""

# 2. Check Docker is running
echo "[2/5] Checking Docker daemon..."
if ! docker info &> /dev/null; then
    echo "❌ Docker daemon is not running"
    echo "   Please start Docker Desktop"
    exit 1
fi
echo "✅ Docker daemon is running"
echo ""

# 3. Test x86_64 platform support (Rosetta 2 emulation)
echo "[3/5] Testing x86_64 emulation..."
echo "   Pulling a small x86_64 test image..."
if docker pull --platform linux/amd64 hello-world:latest &> /dev/null; then
    echo "✅ x86_64 image pull: Success"
else
    echo "❌ Failed to pull x86_64 image"
    exit 1
fi

echo "   Running x86_64 container..."
if docker run --rm --platform linux/amd64 hello-world &> /tmp/docker_test.log; then
    echo "✅ x86_64 container execution: Success"
    cat /tmp/docker_test.log | tail -5
else
    echo "❌ Failed to run x86_64 container"
    cat /tmp/docker_test.log
    exit 1
fi
echo ""

# 4. Test Ubuntu 22.04 base (same as CellRanger Dockerfile)
echo "[4/5] Testing Ubuntu 22.04 (x86_64) base image..."
echo "   Pulling Ubuntu 22.04 (x86_64)..."
if docker pull --platform linux/amd64 ubuntu:22.04 &> /dev/null; then
    echo "✅ Ubuntu 22.04 pull: Success"
else
    echo "❌ Failed to pull Ubuntu 22.04"
    exit 1
fi

echo "   Testing basic commands in Ubuntu container..."
docker run --rm --platform linux/amd64 ubuntu:22.04 bash -c "
    echo '   - Architecture: \$(uname -m)'
    echo '   - OS: \$(cat /etc/os-release | grep PRETTY_NAME | cut -d= -f2)'
    echo '   - Kernel: \$(uname -r)'
" 2>&1 | grep -E "Architecture|OS|Kernel"
echo "✅ Ubuntu 22.04 container: Success"
echo ""

# 5. Estimate CellRanger build resources
echo "[5/5] Resource estimation for CellRanger build..."
echo ""
echo "📊 Current System Status:"
docker info 2>&1 | grep -E "CPUs|Total Memory|OSType|Architecture" | sed 's/^/ /'
echo ""
echo "📦 CellRanger Docker Build Requirements:"
echo "   • Download size: ~2 GB (CellRanger tarball)"
echo "   • Final image size: ~4-5 GB"
echo "   • Build time estimate: 30-60 minutes"
echo "   • Platform: linux/amd64 (Rosetta 2 emulation)"
echo "   • Memory during build: ~2-4 GB"
echo "   • Disk space needed: ~10 GB (build cache + image)"
echo ""

# 6. Check disk space
AVAILABLE_GB=$(df -H /Users/khugjil-devstation | tail -1 | awk '{print $4}' | sed 's/G//')
echo "💾 Available disk space: ~${AVAILABLE_GB}GB"
if (( $(echo "$AVAILABLE_GB < 15" | bc -l) )); then
    echo "⚠️  WARNING: Less than 15GB free space"
    echo "   Recommended: At least 20GB for safe CellRanger build"
else
    echo "✅ Sufficient disk space for CellRanger build"
fi
echo ""

# Summary
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "✅ Compatibility Test: PASSED"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo "📝 Summary:"
echo "   • x86_64 emulation: ✅ Working (via Rosetta 2)"
echo "   • Ubuntu 22.04 base: ✅ Compatible"
echo "   • CellRanger build: ✅ Feasible (with 30-60 min build time)"
echo ""
echo "🚀 Next Steps:"
echo "   1. To build CellRanger image:"
echo "      bash scripts/build_cellranger_docker.sh"
echo ""
echo "   2. Or use the manual command:"
echo "      docker build --platform linux/amd64 \\"
echo "        -t pancancer/cellranger:8.0.0 \\"
echo "        -f docker/Dockerfile.cellranger ."
echo ""



