# Docker 方案

## 为什么需要 Docker？

CellChat 无法在 macOS 26 (ARM64) + Clang 21 环境中原生安装，因为其依赖的 BiocParallel 包与新版编译器不兼容。

Docker 提供了一个隔离的环境，可以使用兼容的编译器和依赖。

---

## 快速使用

### CellChat Docker

```bash
# 从项目根目录运行
bash docker/run_cellchat_docker.sh
```

在 Docker R 会话中：
```r
library(CellChat)
# 您的 CellChat 分析代码
```

数据目录自动挂载到容器的 `/data` 路径。

---

## 文件说明

| 文件 | 说明 |
|-----|------|
| `Dockerfile.cellchat` | CellChat 专用镜像 |
| `Dockerfile.complete` | 完整分析环境镜像 |
| `docker-compose.yml` | Docker Compose 配置 |
| `run_cellchat_docker.sh` | 启动 CellChat 容器 |
| `build_complete_docker.sh` | 构建完整环境 |
| `docker-entrypoint.sh` | 容器入口脚本 |

---

## 完整环境 Docker

如需完全 Docker 化的分析环境：

```bash
cd docker
bash build_complete_docker.sh
```

---

更多信息请参考主 README.md



