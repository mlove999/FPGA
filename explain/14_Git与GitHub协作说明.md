# Git 初始提交与 GitHub 协作

当前工作区 `E:/Desktop/FPGA` 使用 Git 管理，工程基线为初始版本 V1.0，默认分支为 `main`。最终需求文档的 V1.1 是需求版本，不是工程发布编号。

## 仓库范围

提交 `projects/` 正式工程与素材、`reference/` 参考资料、`explain/` 文档、`.agents/` 工作规则及根目录说明。保留正式发布 bit、资源/时序报告和必要验证日志。

根目录 `.gitignore` 排除 `temp/` 开发副本、build/reports/Runs 构建缓存、自动生成 sources.tcl 和本机临时文件。文件仍在电脑上，忽略规则不会删除它们。不要使用 `git add -f temp` 将可再生工作副本一起发布。

## 第一次推送到 GitHub

1. 登录 GitHub，点击右上角 **＋ → New repository**。
2. 填写仓库名，例如 `eg4s20-hdmi-player`，选择可见性。首次创建时不要勾选自动生成 README、.gitignore 或 License，保持远端空仓库。
3. 复制页面给出的 HTTPS 仓库地址，将下面的 `YOUR_USERNAME`、`YOUR_REPOSITORY` 替换成实际值：

```powershell
Set-Location 'E:/Desktop/FPGA'
git remote add origin https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.git
git push -u origin main
```

Git Credential Manager 若打开浏览器认证，登录目标 GitHub 账号并授权。GitHub 不支持用账号登录密码作为 Git HTTPS 密码；如果必须手动认证，使用有该仓库写权限的个人访问令牌，不要把令牌写进远端 URL、源码或文档。

仓库中包含第三方原始手册和厂家例程/IP。团队交接可先使用 Private 仓库；改成公开仓库前核实这些资料的分发授权，不能把自行选择的许可证套用到厂家文件。

确认上传：

```powershell
git remote -v
git status
git log -1 --oneline
```

GitHub 页面应能看到根目录 README、projects、reference、explain 和 .agents，temp 不在远端。

## 常见情况

- `remote origin already exists`：先执行 `git remote -v` 核对地址；确需修改时执行 `git remote set-url origin https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.git`。
- `Repository not found`：确认仓库已经创建、URL 拼写正确、认证账号有访问权限。
- 远端已含 README 导致拒绝推送：不要直接 force push。先 `git fetch origin`、核对远端内容，再决定合并；新建空仓库是首次推送最容易的方式。
- 权限或认证失败：核对登录账号和仓库写权限，必要时重新通过凭据管理器认证。
- 网络连接失败：先确认本机可以访问 GitHub，不要反复创建新的本地提交来解决连接问题。

## 日常协作

```powershell
git status
git diff
git add README.md explain projects .agents
git commit -m "Describe the completed change"
git push
```

reference 如有经过审核的新增归档，单独加入具体文件。提交前确认没有混入账户凭据、临时产物或无关改动。

其他开发者获取工作区：

```powershell
git clone https://github.com/YOUR_USERNAME/YOUR_REPOSITORY.git
```

克隆后先阅读[开发者指南](13_开发者快速上手与工作区指南.md)，安装工具并在 temp 建立候选副本，运行 prepare_workspace.py 修正本机路径。Git clone 不自动安装 TD/XSim，也不自动下载到 FPGA。

Git 提交与工程发布是不同步骤：新功能仍先在 temp 开发和验证，取得明确批准后同步 projects，再提交正式改动；Git push 不代表上板、Flash 或最终功能验收通过。
