#!/bin/bash
# GitHub上传脚本
# 使用方法: bash upload_to_github.sh YOUR_GITHUB_USERNAME

set -e

GITHUB_USERNAME=$1

if [ -z "$GITHUB_USERNAME" ]; then
    echo "❌ 错误: 请提供GitHub用户名"
    echo "使用方法: bash upload_to_github.sh YOUR_GITHUB_USERNAME"
    exit 1
fi

echo "🚀 开始准备上传到GitHub..."
echo ""

# 检查git配置
if [ -z "$(git config user.name)" ] || [ -z "$(git config user.email)" ]; then
    echo "⚠️  警告: Git用户信息未配置"
    echo "请先运行:"
    echo "  git config --global user.name 'Your Name'"
    echo "  git config --global user.email 'your.email@example.com'"
    exit 1
fi

# 检查是否已有远程仓库
if git remote get-url origin &>/dev/null; then
    echo "⚠️  已存在远程仓库，跳过添加"
else
    echo "📦 添加远程仓库..."
    git remote add origin https://github.com/${GITHUB_USERNAME}/PanCancer_BrMs_Pipeline.git
fi

# 检查是否有未提交的更改
if [ -n "$(git status --porcelain)" ]; then
    echo "📝 发现未提交的更改，正在添加..."
    git add .
    echo "💾 创建提交..."
    git commit -m "Initial commit: PanCancer Brain Metastasis Single-Cell Analysis Pipeline

- Complete Nextflow pipeline with 15 integrated tools
- Comprehensive documentation (150+ pages)
- Docker and Conda environment support
- Production-ready codebase"
else
    echo "✅ 所有更改已提交"
fi

# 设置主分支
git branch -M main 2>/dev/null || true

# 推送到GitHub
echo "⬆️  推送到GitHub..."
echo "⚠️  注意: 如果仓库不存在，请先在GitHub上创建仓库: https://github.com/new"
read -p "按Enter继续，或Ctrl+C取消..."

git push -u origin main

echo ""
echo "✅ 上传完成！"
echo "🌐 访问: https://github.com/${GITHUB_USERNAME}/PanCancer_BrMs_Pipeline"

