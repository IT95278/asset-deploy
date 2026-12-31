# asset-deploy

asset-collector 一键部署工具

**多仓库文档入口**（四库文档与状态标注）：[`../asset-parser/docs/README.md`](../asset-parser/docs/README.md)

## 简介

目标机器无需任何依赖，只需一行命令即可自动下载运行最新版本。

## 安全模型（fail-closed）

三个一键脚本（bat/ps1/sh）在执行下载的二进制前**必须通过 SHA256 校验**，否则拒绝运行（exit 2）。校验来源按优先级：

1. 环境变量 `ASSET_DEPLOY_SHA256=<hash>`（发布方/运维固定的哈希，最强）；
2. 下载服务器上与二进制同目录发布的 `asset-collector.exe.sha256` / `asset-collector.sha256` / `asset-collector-legacy.sha256`（sha256sum 格式：`<hash>  <文件名>`；FreeBSD 用 `bin/freebsd/asset-collector`，Linux ARMv7 用 `bin/linux-armv7/asset-collector`，Linux ARM64 用 `bin/linux-arm64/asset-collector`，Linux x86_64 按目标机 glibc 选用现代版/legacy，见下文「平台自动选择」）；
3. 显式逃生开关 `ASSET_DEPLOY_ALLOW_UNVERIFIED=1`（接受未校验二进制，仅限临时调试）。

**发布新版本时的义务**：把 `<binary>.sha256`（sha256sum 格式）与二进制一起上传到所有下载镜像。缓存命中（哈希一致）时跳过下载；哈希不匹配时删除本地缓存并拒绝执行。

脚本产物统一落地在 `%LOCALAPPDATA%\asset-collector`（Windows）/ `~/.cache/asset-collector`（Linux）；采集输出的 XML/DB 也在这里，无需自行做缓存。

## 平台自动选择（FreeBSD / Linux）

`run_asset_collector.sh` 在任何下载/哈希校验之前先判断 `uname -s`：

- **FreeBSD**（TrueNAS CORE 13.3 等）：输出 `Detected FreeBSD → using asset-collector (freebsd)`，只从
  `platforms.freebsd` 的 URL 列表（`bin/freebsd/asset-collector` 与同名 `.sha256`）下载，**不执行**
  `getconf`/`ldd` glibc 探测，也**不会**回退到 Linux ELF（FreeBSD 上 `Exec format error` 不可运行）；
  `ASSET_DEPLOY_LINUX_VARIANT` 对 FreeBSD 无效。产物为 FreeBSD 13.3 amd64 ELF，仅依赖 FreeBSD base
  共享库（`libc.so.7`/`libc++.so.1`/`libcxxrt.so.1`/`libthr.so.3`/`libm.so.5`/`libgcc_s.so.1`）。
- **Linux**：先看 `uname -m`：`armv7l`/`armv8l`/`armv6l` 直接选择 ARMv7 hard-float 版本
  （`bin/linux-armv7/asset-collector`，缓存 `~/.cache/asset-collector/asset-collector-armv7`）；
  `aarch64`/`arm64` 直接选择 ARM64 版本（`bin/linux-arm64/asset-collector`，缓存
  `~/.cache/asset-collector/asset-collector-arm64`）；`x86_64`/`amd64` 继续按下面「Linux 四版本自动选择」探测 glibc
  选择现代版或 legacy；其它架构打印清晰错误并以退出码 2 结束。

两个平台都使用 fail-closed 的 `.sha256` 校验与独立缓存路径（FreeBSD 为
`~/.cache/asset-collector/asset-collector`，对应下载目录 `bin/freebsd`；ARMv7 为
`~/.cache/asset-collector/asset-collector-armv7`，对应 `bin/linux-armv7`；ARM64 为
`~/.cache/asset-collector/asset-collector-arm64`，对应 `bin/linux-arm64`，不会与 x86 Linux 镜像混淆）。

## Linux 四版本自动选择（ARMv7 / ARM64 / CentOS 7 glibc 2.17）

Linux 发布四个可执行文件（同一源码、同一 CLI/采集行为）：

| 文件 | 最低运行环境 | 说明 |
|---|---|---|
| `asset-collector` | **glibc ≥ 2.38**（Ubuntu 24.04 等现代发行版） | 现代构建（GCC 14，动态 libstdc++/libgcc），x86_64 |
| `asset-collector-legacy` | **glibc ≥ 2.17**（CentOS 7 / RHEL 7 等旧系统） | glibc 2.17 sysroot 构建，静态链接 libstdc++/libgcc，`objdump -T` 无 GLIBCXX/CXXABI 动态依赖，x86_64 |
| `linux-armv7/asset-collector` | **glibc ≥ 2.17，ARMv7-A hard-float**（QNAP TS-X31XU 等 `armv7l`） | GCC 14 交叉 + glibc 2.17 armhf sysroot，静态链接 libstdc++/libgcc，内嵌交叉编译 smartctl；ELF32 ARM EABI5 hard-float，无 GLIBCXX/CXXABI 动态依赖；QTS 深度适配 |
| `linux-arm64/asset-collector` | **glibc ≥ 2.17，AArch64**（`aarch64`/`arm64`） | GCC 14 交叉 + glibc 2.17 aarch64 sysroot，静态链接 libstdc++/libgcc，内嵌交叉编译 smartctl；ELF64 AArch64，无 GLIBCXX/CXXABI 动态依赖；QTS 深度适配 |

`run_asset_collector.sh` 在**任何下载/哈希校验之前**先判断架构并探测本机 libc 并打印选择结果：

1. `uname -s = Linux` 时先看 `uname -m`：`armv7l`/`armv8l`/`armv6l` → `bin/linux-armv7/asset-collector`
   （输出形如 `Detected Linux/armv7l → using asset-collector (armv7 hard-float)`，不进入 glibc 探测）；
   `aarch64`/`arm64` → `bin/linux-arm64/asset-collector`（输出形如 `Detected Linux/aarch64 → using asset-collector (arm64 / aarch64)`）；
   `x86_64`/`amd64` 继续下面步骤；其它架构报错退出 2。
2. x86_64 优先 `getconf GNU_LIBC_VERSION`；失败或输出不是 glibc 时回退 `ldd --version`（兼容 BusyBox/旧系统，命令缺失或报错不会中断脚本）。
3. glibc 版本满足 `MODERN_MIN_GLIBC_MAJOR.MINOR`（脚本内常量，当前为 `2.38`）→ 使用 `asset-collector`，否则 → `asset-collector-legacy`；输出形如
   `Detected glibc 2.17 → using asset-collector-legacy`。
4. 检测不到 libc 版本、或检测到 musl（Alpine 等）时，打印提示并**回退 legacy**（glibc 2.17 基线对老系统覆盖最广；musl 不是 glibc，若 legacy 也无法启动会明确提示需改用 glibc 环境）。
5. 排障/测试可用环境变量强制选择（跳过探测，仍会校验对应版本的 `.sha256`）：
   `ASSET_DEPLOY_LINUX_VARIANT=modern|legacy`（大小写不敏感；其他值打印警告后回到自动探测；仅对 x86_64 生效，
   ARMv7/ARM64 上设置会打印忽略提示）。

SHA256、下载 URL、缓存路径都跟随选中的变体：x86_64 的 `~/.cache/asset-collector/asset-collector`
与 `~/.cache/asset-collector/asset-collector-legacy`、ARMv7 的 `~/.cache/asset-collector/asset-collector-armv7`、
ARM64 的 `~/.cache/asset-collector/asset-collector-arm64` 各自独立；缓存命中时比较的是**所选版本**的已发布哈希，
旧的或不匹配的缓存会被重新下载并校验。
Windows 的 ps1/bat 脚本不受影响（仍只有 `asset-collector.exe`）。
FreeBSD、ARMv7、ARM64 与 x86 Linux 的 URL 列表分别由 `deploy-config.json` 的
`platforms.freebsd` / `platforms.linux_armv7` / `platforms.linux_arm64` / `platforms.linux` 生成（模板中的
`FREEBSD_BASE_URLS` / `ARMV7_BASE_URLS` / `ARM64_BASE_URLS` / `BASE_URLS`）；设置 `ASSET_DEPLOY_RELEASE_URL` 时四者都指向该地址。

## 权限（管理员 / root）

**SMART 属性、健康度、部分序列号需要管理员权限才能读取**（`IOCTL_ATA_PASS_THROUGH` 等接口的访问控制），
非提权运行这些字段会留空 —— 脚本和采集器自己都会给出提示。

Windows 版 `asset-collector.exe` 内嵌 `requireAdministrator` UAC 清单，直接启动即要求提权；
Linux 二进制无清单，以 root 运行才有完整 SMART。因此三个脚本**默认请求提权**：Windows 弹 UAC，
Linux 走 `sudo`。设计上只提权**那个已通过 SHA256 校验的二进制**，脚本本身（下载 + 校验）始终以普通权限运行，
不用管理员权限去碰网络。

| 平台 | 行为 |
|---|---|
| Windows（bat / ps1） | 已在管理员会话中则直接用（无需第二次 UAC）；否则 `Start-Process -Verb RunAs` 提权运行二进制，子进程退出码回传给调用方（仅一次 UAC） |
| Linux / FreeBSD（sh） | 已是 root 则直接用；否则 `sudo -E` 运行二进制（`-E` 保留 `HOME`，缓存与输出仍在调用者的家目录）。管道执行时 `sudo` 的密码从 `/dev/tty` 读取，不会被管道吃掉。FreeBSD 未安装 `sudo` 时降级为普通权限运行（SMART/DCMD 字段留空） |

**被拒绝或不可用时不会失败**：UAC 被拒、`sudo` 需要密码但没有终端、系统里没有 `sudo` —— 都会打印原因并
**降级为普通权限继续采集**（只是 SMART 字段为空）。Windows 的降级路径会为该次启动设置
`__COMPAT_LAYER=RunAsInvoker`，让带 `requireAdministrator` 清单的采集器以调用者令牌运行并打印标准用户提示。

关闭自动提权：

```powershell
$env:ASSET_DEPLOY_ELEVATE = "0"
```
```bash
export ASSET_DEPLOY_ELEVATE=0
```

> 权衡说明：默认提权等于去掉了"每一步都由人确认"这道闸门 —— 脚本下载并校验过的二进制会直接以管理员身份运行。
> 校验是 fail-closed 的，但哈希与二进制来自同一台服务器，除非用 `ASSET_DEPLOY_SHA256` 固定哈希。
> 想保留人工闸门就设 `ASSET_DEPLOY_ELEVATE=0`：脚本不会自动提权，而是以 `RunAsInvoker` 兼容层按当前权限降级采集；
> 需要完整 SMART 时请再自行以管理员身份启动。

## 使用方式

**Windows (PowerShell - 推荐):**
```powershell
$tmp = Join-Path $env:TEMP "run_asset_collector.ps1"; irm https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.ps1 -OutFile $tmp; & $tmp
```

**Windows (批处理 - 兼容老系统):**
```batch
curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.bat -o %TEMP%\run_asset_collector.bat && %TEMP%\run_asset_collector.bat
```

> 说明：上面是**原始模式**（每次都会重新下载启动脚本，保证拿到最新版本）。
> 默认不会上传到服务端；如需上传请追加 `--upload` 参数（见「参数透传」）。

**带 HWiNFO 主报告一起上传**：先用 `HWiNFO64` 导出本机报告（`<计算机名>.XML`）到某个目录，
**在那个目录里**打开终端再跑上面的命令——启动脚本会发现该目录的主报告并交给采集器，与本机名
匹配的那份（新者优先）会在 `--upload` 激活时随 `-ip.xml` 一起上传；启动目录是盘符根目录
（如 `G:\`）也可以。也可以显式传 `--attach-dir <主报告所在目录>`。

**Linux (Bash):**
```bash
curl -fsSL https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.sh | bash
```

## 自定义下载地址

**Windows (PowerShell):**
```powershell
$env:ASSET_DEPLOY_RELEASE_URL = "https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/windows"
irm https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.ps1 | iex
```

**Windows (批处理):**
```batch
set ASSET_DEPLOY_RELEASE_URL=https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/windows
curl -fsSL https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.bat -o %TEMP%\run_asset_collector.bat && %TEMP%\run_asset_collector.bat
```

**Linux (Bash):**
```bash
export ASSET_DEPLOY_RELEASE_URL="https://raw.githubusercontent.com/IT95278/asset-deploy/main/bin/linux"
curl -fsSL https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.sh | bash
```

## CDN/镜像加速下载（推荐）

默认会**优先使用 CDN 镜像**下载（失败自动回落到 GitHub raw / ghproxy）。

- 关闭 CDN（强制 raw 优先）：

**Windows (PowerShell):**
```powershell
$env:ASSET_DEPLOY_USE_CDN = "0"
irm https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.ps1 | iex
```

**Windows (BAT):**
```batch
set ASSET_DEPLOY_USE_CDN=0
curl -fsSL https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.bat -o %TEMP%\run_asset_collector.bat && %TEMP%\run_asset_collector.bat
```

**Linux (Bash):**
```bash
export ASSET_DEPLOY_USE_CDN=0
curl -fsSL https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.sh | bash
```

## 优势

- ✅ **真正一行命令** - 目标机器无需任何依赖
- ✅ **多格式支持** - PowerShell 和批处理双版本支持
- ✅ **下载即校验** - 二进制 SHA256 校验 fail-closed（见上文安全模型），多镜像故障切换
- ✅ **托管链路清晰** - 终端二进制由 GitHub 托管分发（SHA256 校验兜底），代码与产物同源可追溯
- ✅ **自动更新** - 每次运行自动获取最新版本
- ✅ **跨平台支持** - 支持 Windows、Linux（x86_64 现代版/legacy、ARMv7 armhf 与 ARM64 aarch64，含 QNAP TS-X31XU）与 FreeBSD（TrueNAS CORE 13.3）

## 构建交付（更新 bin）

`asset-deploy` 仓库本身主要存放“编译好的 asset-collector 二进制”与部署脚本，不包含独立构建流程。
推荐在工作区根执行发布列车 `python scripts/publish_release.py`（见根 `README.md`「发布与版本清单」）：
它复制两侧构建产物、更新 `.sha256`、同步 `HWiNFO64/dll` 副本，并回写 `release-bom.json` 与
`docs/architecture/COMPATIBILITY-MATRIX.md`。自检：`python scripts/check_conventions.py`（C40/C41）与
Windows/Linux 门禁。

**二进制与 `.sha256` 必须成对替换**（发布列车会自动处理）。手工应急时命令如下：

```powershell
# Windows（PowerShell）
$h = (Get-FileHash -Algorithm SHA256 "bin\windows\asset-collector.exe").Hash.ToLower()
Set-Content -NoNewline -Encoding ascii "bin\windows\asset-collector.exe.sha256" "$h  asset-collector.exe`n"
```

```bash
# Linux / WSL（注意 sha256sum 默认带 `*`，格式必须是两个空格 + 纯文件名）
( cd bin/linux && printf '%s  asset-collector\n' "$(sha256sum asset-collector | cut -d' ' -f1)" > asset-collector.sha256 )
( cd bin/linux && printf '%s  asset-collector-legacy\n' "$(sha256sum asset-collector-legacy | cut -d' ' -f1)" > asset-collector-legacy.sha256 )
( cd bin/linux-armv7 && printf '%s  asset-collector\n' "$(sha256sum asset-collector | cut -d' ' -f1)" > asset-collector.sha256 )
```

### 部署脚本模板（禁止手改生成物）

`run_asset_collector.{ps1,bat,sh}` 由共享模板与配置生成，不要直接编辑：

- 模板：`templates/run_asset_collector.{ps1,sh,bat}.tmpl`（公网仓库统一维护）
- 本仓配置：`deploy-config.json`（GitHub/CDN 镜像列表、无默认上传目标）
- 重新生成（工作区根）：`python scripts/generate_deploy_scripts.py`（会同时生成 `asset-deploy-IT`，若该目录存在）
- 修改配置或模板后必须重新生成并提交六个脚本；`check_conventions.py` C42 检查生成物不漂移。

### 为什么必须重生成哈希

客户端判断"要不要更新"的依据就是**发布的 `.sha256`**（不是版本号）：本地二进制哈希与它一致 → 跳过下载；不一致 → 重新下载并校验。所以哈希一旦与二进制脱节：

| 情况 | 客户端表现 |
|---|---|
| 换了二进制、`.sha256` 没换（还是旧哈希） | 已装机器本地哈希与旧哈希一致 → **永远跳过下载，静默停在旧版本**；新机器下载后校验失败 → `SECURITY REFUSAL` 退出 |
| `.sha256` 换了、二进制没换 | 所有机器每次运行都重下一遍（约 7 MB），校验总能过 |

两种都不报服务端错误，只在终端上表现，所以"改二进制必改哈希"必须当成同一步操作。

> 取不到哈希时脚本会打印每个下载地址的 HTTP 状态码（404 单独给解释），便于区分"没发布哈希"和"地址/分支写错"。

## 参数透传

三个启动脚本都会把你传入的参数原样透传给 `asset-collector`。  
例如你希望客户直接上传到服务端：

**PowerShell:**
```powershell
$tmp = Join-Path $env:TEMP "run_asset_collector.ps1"; irm https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.ps1 -OutFile $tmp; & $tmp --upload http://127.0.0.1:35500/upload
```

**BAT:**
```batch
curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.bat -o %TEMP%\run_asset_collector.bat && %TEMP%\run_asset_collector.bat --upload http://127.0.0.1:35500/upload
```

**Bash:**
```bash
./run_asset_collector.sh --upload http://127.0.0.1:35500/upload
```

> 不带 `--quick` 时为普通模式，会提示输入责任人/资产编号/备注（即登记信息）。

默认建议先用 HTTP 本地联调：`http://<server-ip>:35500/upload`（`asset-ingest` 默认监听 35500）。
若你改为自签名 HTTPS，客户端请设置 `ASSET_TLS_INSECURE=1` 或 `ASSET_TLS_CA_PATH`。

### 局域网联调（客户端指向你的机器）

在 `<server-ip>` 上运行 `asset-ingest` 后，客户端一条命令即可采集并上传：

```bash
# Linux 客户端；注意 `bash -s -- --upload` 里的 `--` 不能省略，否则报 bash: --: invalid option
curl -fsSL https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.sh | bash -s -- --upload http://<server-ip>:35500/upload
```

```powershell
# Windows 客户端（快速模式跳过登记）
$tmp = Join-Path $env:TEMP "run_asset_collector.ps1"; irm https://gh-proxy.org/https://raw.githubusercontent.com/IT95278/asset-deploy/main/run_asset_collector.ps1 -OutFile $tmp; & $tmp --quick --upload http://<server-ip>:35500/upload
```

若服务端启用了 `ASSET_TAKEN_KEY`，客户端需先设置同名环境变量再执行上述命令。
Windows 客户端可先用浏览器打开 `http://<server-ip>:35500/` 确认连通。

## 说明

本仓库直接存放编译好的二进制文件：
- `bin/windows/asset-collector.exe` - Windows 版本
- `bin/linux/asset-collector` - Linux 现代版（glibc ≥ 2.38，x86_64）
- `bin/linux/asset-collector-legacy` - Linux 兼容旧版（glibc 2.17 基线，CentOS 7，x86_64）
- `bin/linux-armv7/asset-collector` - Linux ARMv7 hard-float（glibc 2.17 基线，QNAP TS-X31XU 等 `armv7l`）
- `bin/freebsd/asset-collector` - FreeBSD 13.3 amd64 / TrueNAS CORE 13.3（ELF64 FreeBSD，仅依赖 base 库）

更新版本只需覆盖重新推送即可；Linux 四个版本（现代/legacy/ARMv7/ARM64）与 FreeBSD 产物及其 `.sha256` 必须一起发布（`scripts/publish_release.py` 自动处理）。
