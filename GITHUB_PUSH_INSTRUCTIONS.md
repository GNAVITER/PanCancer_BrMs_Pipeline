# GitHub 推送指南

## ✅ 已完成的工作

1. ✅ Git仓库已初始化
2. ✅ Git用户信息已配置（GNAVITER / xiaotontong@outlook.com）
3. ✅ 所有文件已提交（136个文件，57,310行代码）
4. ✅ 远程仓库已添加：`https://github.com/GNAVITER/PanCancer_BrMs_Pipeline.git`
5. ✅ 主分支已设置为 `main`

## 📋 下一步操作

### 步骤1：在GitHub上创建仓库

1. 访问 https://github.com/new
2. 仓库名称：`PanCancer_BrMs_Pipeline`
3. 描述：`Automated single-cell RNA-seq analysis pipeline for pan-cancer brain metastasis research`
4. 选择：**Public** 或 **Private**
5. **重要**：不要勾选以下选项：
   - ❌ Add a README file（我们已有）
   - ❌ Add .gitignore（我们已有）
   - ❌ Choose a license（我们已有MIT License）
6. 点击 **Create repository**

### 步骤2：推送到GitHub

有两种方式可以推送代码：

#### 方式1：使用GitHub CLI（推荐，最简单）

```bash
# 安装GitHub CLI（如果未安装）
brew install gh

# 登录GitHub
gh auth login

# 推送代码
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline
git push -u origin main
```

#### 方式2：使用Personal Access Token（PAT）

1. **创建Personal Access Token**：
   - 访问 https://github.com/settings/tokens
   - 点击 **Generate new token** → **Generate new token (classic)**
   - 名称：`PanCancer_BrMs_Pipeline`
   - 过期时间：选择合适的时间（建议90天或更长）
   - 权限：勾选 `repo`（完整仓库访问权限）
   - 点击 **Generate token**
   - **重要**：复制生成的token（只显示一次！）

2. **推送代码**：
```bash
cd /Users/khugjil-devstation/Projects/PanCancer_BrMs_Pipeline

# 推送时输入用户名和token
git push -u origin main
# Username: GNAVITER
# Password: <粘贴你的Personal Access Token>
```

#### 方式3：配置Git凭据存储（避免每次输入）

```bash
# 配置Git凭据存储
git config --global credential.helper osxkeychain

# 然后推送（第一次会提示输入用户名和token）
git push -u origin main
```

### 步骤3：验证上传

推送成功后，访问：
**https://github.com/GNAVITER/PanCancer_BrMs_Pipeline**

你应该能看到所有136个文件都已上传。

## 🔐 身份验证说明

GitHub已不再支持密码认证，必须使用以下方式之一：

1. **Personal Access Token (PAT)** - 最简单的方式
2. **SSH密钥** - 需要配置SSH密钥对
3. **GitHub CLI** - 自动处理身份验证

## 📊 上传的文件统计

- **总文件数**: 136个
- **总代码行数**: 57,310行
- **主要目录**:
  - `bin/` - 源代码（R/Python脚本）
  - `conf/` - Nextflow配置
  - `docs/` - 文档（25+个文件）
  - `docker/` - Docker配置
  - `environments/` - Conda环境配置
  - `paper_project/` - 论文项目文件

## ⚠️ 注意事项

1. **敏感信息**：`input/samplesheet.csv` 包含本地路径，如果需要可以创建一个示例版本
2. **大文件**：已通过`.gitignore`排除，不会上传（results/, work/, 大型数据库等）
3. **许可证**：已包含MIT License

## 🎉 完成后的操作

上传成功后，建议：

1. 在GitHub仓库页面添加描述和标签
2. 创建第一个Release版本（v1.0.0）
3. 添加GitHub Actions进行CI/CD（可选）
4. 更新README中的GitHub链接

## 📞 需要帮助？

如果遇到问题，可以：
- 查看GitHub文档：https://docs.github.com/en/get-started
- 检查Git配置：`git config --list`
- 查看远程仓库：`git remote -v`

