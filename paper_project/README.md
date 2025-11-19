## 写作与导出指引

以下流程在本目录 `paper_project/` 下完成。

### 1. 核心文件
- manuscript.md: 主文稿（Markdown，Cursor 可预览）
- template.tex: LaTeX 模板（Times New Roman、双倍行距、1英寸页边距、页眉页脚）
- references.bib: 参考文献数据库（Zotero 自动导出）
- style.csl: 期刊引用样式（EHP/JESEE，自动下载）
- Makefile: 一键导出 pdf/docx/html 与 Overleaf 压缩包
- .cursor/tasks.json: Cursor 内一键构建按钮
- 03_figures/, 04_tables/: 图表资源
- 99_build/: 编译产物输出目录

### 2. 使用 make 构建
- PDF（默认 bioRxiv 样式）
  - 运行：`make pdf`
- Word (.docx，Times 11pt，双倍行距)
  - 运行：`make docx`
- HTML
  - 运行：`make html`
- Overleaf 压缩包（导出 `manuscript.tex` + 资源）
  - 运行：`make overleaf`

切换期刊样式：在命令后加变量 `JOURNAL=BIORXIV|EHP|JESEE`。

示例：
```bash
make JOURNAL=BIORXIV pdf
make JOURNAL=EHP update-csl
```

> 说明：首次构建前 `style.csl` 会自动下载；若需切换期刊或更新样式，运行 `make update-csl JOURNAL=...`。

### 3. 在 Cursor 中一键编译与预览
- 打开 Command Palette，搜索并运行以下任务：
  - Manuscript: Build PDF (EHP)
  - Manuscript: Build DOCX (EHP)
  - Manuscript: Build HTML (EHP)
  - Manuscript: Build PDF (JESEE)
  - Manuscript: Overleaf ZIP
  - Manuscript: Update CSL (switch journal)
- PDF/HTML 输出在 `99_build/`，Cursor 可直接预览 HTML；PDF 可在文件树中打开预览。

### 4. Zotero + Better BibTeX 自动导出 references.bib
1) 安装 Zotero 与插件 Better BibTeX（BBT）。
2) 在 Zotero 中右键你的文库/分组 → 导出文献库 → 选择 “Better BibTeX” 格式，并勾选 “Keep updated（保持自动更新）”。
3) 将导出路径设置为本项目文件：`paper_project/references.bib`，之后每次在 Zotero 更新，`references.bib` 将自动同步。
4) 文中引用请使用标准 Pandoc citekey，例如：`[@smith2019example]`。

### 5. 图表与交叉引用
- 图像放入 `03_figures/`，在文稿中引用：
  ```markdown
  ![示例图说明。](03_figures/figure1.svg){#fig:flow}
  如图 @fig:flow 所示 …
  ```
- 表格放入 `04_tables/` 或直接用 Markdown 表格：
  ```markdown
  Table: 基线特征概览。{#tbl:baseline}
  | 变量 | 值 |
  | --- | --- |
  | 年龄 | 35 (IQR 28–42) |
  参见表 @tbl:baseline
  ```
- 若系统已安装 `pandoc-crossref`，Makefile 将自动启用以生成“Figure 1 / Table 1”式编号；否则退化为普通文本但仍可编译。

### 6. 字体、版式与参考文献
- PDF 使用 Tectonic + XeTeX，字体为 Times New Roman、正文双倍行距、1英寸页边距、含页眉页脚。
- 参考文献使用 CSL 自动格式化（EHP/JESEE）。

### 7. 故障排查
- 未安装 `pandoc` 或 `tectonic`：请通过包管理器安装（macOS 可用 Homebrew: `brew install pandoc tectonic`）。
- `style.csl` 下载失败：检查网络，或改用 `make update-csl JOURNAL=...`。
- 引用不显示：确认 `references.bib` 存在且 citekey 正确，命令包含 `--citeproc`（Makefile 已内置）。

