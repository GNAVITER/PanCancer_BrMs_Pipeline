#!/bin/bash

################################################################################
# 等待 Docker 构建完成并验证结果
################################################################################

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
BLUE='\033[0;34m'
NC='\033[0m'

LOG_FILE="build.log"
IMAGE_NAME="pancancer_brms/full-r-env:latest"
CHECK_INTERVAL=60  # 每60秒检查一次

echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo -e "${BLUE}等待 Docker 镜像构建完成${NC}"
echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
echo ""
echo "检查间隔: ${CHECK_INTERVAL} 秒"
echo "日志文件: $LOG_FILE"
echo "目标镜像: $IMAGE_NAME"
echo ""
echo -e "${YELLOW}按 Ctrl+C 可以随时停止监控${NC}"
echo ""

check_count=0

while true; do
    check_count=$((check_count + 1))
    current_time=$(date "+%H:%M:%S")
    
    # 检查构建进程是否还在运行
    if ps aux | grep -q "[d]ocker build.*Dockerfile.full-r-env"; then
        # 获取日志大小和行数
        if [ -f "$LOG_FILE" ]; then
            log_size=$(du -h "$LOG_FILE" | cut -f1)
            log_lines=$(wc -l < "$LOG_FILE")
            last_line=$(tail -1 "$LOG_FILE" | cut -c1-80)
            
            echo -e "${GREEN}[$current_time]${NC} 检查 #${check_count}: ⏳ 构建中 | 日志: ${log_size} (${log_lines} 行)"
            echo "  最新: $last_line"
        else
            echo -e "${GREEN}[$current_time]${NC} 检查 #${check_count}: ⏳ 构建中（等待日志...）"
        fi
    else
        # 构建进程已停止
        echo ""
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo -e "${YELLOW}构建进程已停止${NC}"
        echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
        echo ""
        
        # 检查镜像是否存在
        if docker images | grep -q "pancancer_brms/full-r-env.*latest"; then
            echo -e "${GREEN}✅ 镜像构建成功！${NC}"
            echo ""
            docker images | grep "pancancer_brms/full-r-env"
            echo ""
            
            # 检查日志中是否有错误
            if grep -qi "error" "$LOG_FILE" | tail -10; then
                echo -e "${YELLOW}⚠️  日志中发现错误信息，请检查:${NC}"
                echo "  grep -i error $LOG_FILE"
            fi
            
            echo ""
            echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
            echo -e "${GREEN}下一步:${NC}"
            echo -e "${BLUE}━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━${NC}"
            echo ""
            echo "1. 测试镜像:"
            echo "   bash run_full_r_env.sh"
            echo ""
            echo "2. 验证关键包:"
            echo "   docker run --rm $IMAGE_NAME R -e \"library(CellChat); cat('✅ CellChat works!\\\n')\""
            echo ""
            echo "3. 查看详细日志:"
            echo "   tail -100 $LOG_FILE"
            echo ""
            
            exit 0
        else
            echo -e "${RED}❌ 构建失败 - 镜像未创建${NC}"
            echo ""
            echo "检查日志末尾的错误信息:"
            echo ""
            tail -50 "$LOG_FILE"
            echo ""
            echo -e "${YELLOW}完整日志:${NC}"
            echo "  cat $LOG_FILE"
            echo ""
            exit 1
        fi
    fi
    
    sleep $CHECK_INTERVAL
done



