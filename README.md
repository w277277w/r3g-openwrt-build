# 小米路由器 R3G（Mi Router 3G）OpenWrt 23.05.4 复刻编译

这个仓库用于从公开源码重新编译恩山论坛帖子
[《[2025.02.26] R3G OpenWrt 23.05.4稳定版 USB网络共享 MosDNS等 轻量自用包》](https://www.right.com.cn/forum/thread-8345258-1-1.html)
所发布的固件。

固件本体不是闭源魔改，而是 **OpenWrt 23.05.4 官方源码 + 若干公开第三方软件源 + 一份编译配置**。
仓库里的配置和软件包清单，是从原固件 `squashfs-rootfs0.bin` 中提取的
`/usr/lib/opkg/status`（405 个已安装包）反推出来的。

## 与原固件的对应关系

| 项目 | 原固件 | 本仓库 |
| --- | --- | --- |
| 基础系统 | OpenWrt 23.05.4 `r24012-d8dd03c46f`，ramips/mt7621 | 相同（tag `v23.05.4`，版本号被该 tag 硬编码） |
| 官方 feed | 23.05.4 发布版固定 commit | 相同（见 `feeds.conf`） |
| 第三方源 | small-package 等 | `kenzok8/small-package` @ `e16b0b8`（2025-02-25，版本号完全对应；该 commit 已被 force-push 孤立，用 codeload tarball 固定） |
| TurboACC | luci-app-turboacc 1.3 + kmod-nft-fullcone + 修补的 firewall4/nftables/libnftnl | 同版本，固定到 `chenmozhijin/turboacc` 2024-07 快照（见 `scripts/prepare-turboacc.sh`） |
| default-settings / ipv6helper / ddns-scripts_aliyun | 已安装 | 从 coolsnowwolf/lede 移植并内置到 `packages/` |
| Go 工具链 | 未知（需 >= 1.23 才能编 xray 25.2.21） | `vendor/golang`（openwrt-24.10 的 Go 1.23.12） |
| 管理地址 | 192.168.5.1，root / password | 相同（由 `default-settings` 的首次启动脚本设置） |

### 已知差异（不影响功能）

- 个别包的版本号字符串会有差别：原固件的 `luci-app-socat`、`luci-i18n-socat`、
  `luci-i18n-turboacc` 来自一个已删除的第三方源，重建时使用 small-package /
  turboacc 中的等价包，功能一致但 `git-xxxx` 版本串不同。
- `xray-core`、`adguardhome` 刻意使用 small-package 的较新版本（25.2.21 /
  0.107.57），与原固件一致；其余重名包（ddns-scripts、sing-box、microsocks 等）
  沿用 23.05.4 官方源，也与原固件一致。
- 官方 23.05 源的 Go 是 1.21，无法编译 xray 25.x，所以 workflow 会用
  `vendor/golang`（Go 1.23.12）替换 `feeds/packages/lang/golang`。
- `kenzok8/small-package` 在 2025 年之后被 force-push 改写过历史，目标 commit
  `e16b0b8` 已经无法 clone（`unable to read tree`），但 GitHub 仍能按 commit
  下载 tarball。workflow 因此下载快照到 `openwrt/small-src`，并在
  `feeds.conf` 中用 `src-link` 把它当作本地 feed。
- 因为启用了 fullcone 内核补丁，`kernel` 的 vermagic 哈希可能与官方 23.05.4
  不同；固件内所有 kmod 都是同一次编译出来的，能正常工作，但**不要**再从官方
  源安装内核模块（会提示版本不匹配）。
- 未包含原固件中那条实际已失效的 `openwrt_smpackage` opkg 源。

## 如何编译

1. 把本目录推送到你自己的 GitHub 仓库（public / private 均可）。
2. 仓库的 **Actions → Build Xiaomi R3G firmware → Run workflow**。
3. 大约 1.5~3 小时后，在该次运行的 **Artifacts** 里下载
   `r3g-openwrt-23.05.4-build.zip`。
4. 编译完成后，workflow 会打印软件包比对结果：与原固件相比缺少/多出哪些包。
   如需继续调整，修改 `configs/r3g.seed` 后重新运行。

本地也可以编译（需要 Linux / WSL2 / Docker）：

```bash
git clone --depth 1 --branch v23.05.4 https://github.com/openwrt/openwrt.git openwrt
cp feeds.conf openwrt/feeds.conf

# 固定版 small-package 快照（该 commit 已被 force-push 孤立，只能走 tarball）
curl -L -o small.tar.gz \
  "https://codeload.github.com/kenzok8/small-package/tar.gz/e16b0b8770391728dfbac270b473313b91664328"
mkdir -p openwrt/small-src
tar -xzf small.tar.gz -C openwrt/small-src --strip-components=1
rm small.tar.gz
( cd openwrt/small-src && git init -q && git add -A && \
  GIT_AUTHOR_NAME=snapshot GIT_AUTHOR_EMAIL=s@localhost \
  GIT_COMMITTER_NAME=snapshot GIT_COMMITTER_EMAIL=s@localhost \
  GIT_AUTHOR_DATE=2025-02-25T16:26:24Z GIT_COMMITTER_DATE=2025-02-25T16:26:24Z \
  git commit -q -m "small-package snapshot at e16b0b8" )

bash scripts/prepare-turboacc.sh openwrt
cp -r packages/* openwrt/package/
cd openwrt
./scripts/feeds update -a
rm -rf feeds/packages/lang/golang && cp -r ../vendor/golang feeds/packages/lang/golang
./scripts/feeds install -a
for pkg in xray-core adguardhome; do
  rm -rf "package/feeds/packages/$pkg" "package/feeds/small/$pkg"
  cp -r "feeds/small/$pkg" "package/$pkg"
done
cp ../configs/r3g.seed .config && make defconfig
make download -j8 && make -j$(nproc)
```

## 产物

`bin/targets/ramips/mt7621/` 下会生成：

- `openwrt-ramips-mt7621-xiaomi_mi-router-3g-initramfs-kernel.bin`（底包，过渡用）
- `openwrt-ramips-mt7621-xiaomi_mi-router-3g-squashfs-sysupgrade.bin`（升级包）
- `openwrt-ramips-mt7621-xiaomi_mi-router-3g-squashfs-kernel1.bin`
- `openwrt-ramips-mt7621-xiaomi_mi-router-3g-squashfs-rootfs0.bin`
- `*.manifest`（镜像内软件包清单，可用于对比）

## 刷机提示（务必先看）

- **先备份**：进 breed 备份 full flash / EEPROM，并确认能进 breed 恢复。
- breed 1.1 流程：添加环境变量 `xiaomi.r3g.bootfw=2`；固件布局选
  “小米路由器3G固件2”；先刷 `initramfs-kernel.bin`，进 192.168.5.1 后台，
  再刷 `squashfs-sysupgrade.bin`。
- breed 1.2 流程：直接刷 `squashfs-kernel1.bin` 和 `squashfs-rootfs0.bin`。
- **R3G v2（无 USB 口）不能用这个固件**，会变砖。刷前确认机身/后台型号。
- 刷机过程不要断电，刷完首次启动可能要 2~5 分钟。
- 原固件的首次启动脚本会把 root 密码设为 `password`、LAN 地址改为
  192.168.5.1、开启 Wi-Fi 并把 opkg 源换成清华镜像。进入系统后请**立刻修改
  root 密码**，并按需调整 Wi-Fi 和防火墙。

## 目录结构

```
.github/workflows/build.yml   GitHub Actions 编译流程
configs/r3g.seed              编译配置（目标机型 + 405 个软件包）
expected-packages.txt         原固件包清单（用于比对）
feeds.conf                    固定到具体 commit 的软件源
packages/                     从 lede 移植的 3 个包
vendor/golang                 Go 1.23.12 工具链（openwrt-24.10 分支）
scripts/prepare-turboacc.sh   固定版本的 TurboACC/fullcone 补丁脚本
scripts/verify-manifest.sh    编译产物包清单比对
```

## 来源与许可

- OpenWrt 及官方 feed：GPL-2.0
- kenzok8/small-package、chenmozhijin/turboacc、coolsnowwolf/lede 中的包：
  遵循各自仓库的许可证（以 GPL 为主），本仓库仅固定版本并引用。
- 固件包清单提取自用户提供的原固件，仅用于确定软件包集合。
