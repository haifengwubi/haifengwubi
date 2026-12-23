# 发布当天的次序

以 10.0.1 为例。每一步做完、核过，再做下一步。

1. **作者说“发”。** 前提是作者看过中词库的首选对照表，并在 Windows、macOS 上试过测试包，或者说了不试。

2. **改日期，并进 main。** `bihua/` 里的两张表要与海峰笔画最新一版的同名文件相同，`bihua/README.md` 和 README 里写的版本号也跟着它，10.0.1 带的是 1.1。在 release-10.0.1 上把日期改成发布当天，共两处：VERSION 第二行，CHANGELOG 的“## 10.0.1（年-月-日）”。VERSION 的日期也是 Linux 码表的序列号和 macOS 程序的构建号。ibus-table 靠序列号判断用户的缓存过没过期，所以每一版的日期都要与上一版不同，否则升级以后仍出旧的次序。推上去，“校验”“macOS”“Windows”三个流程都会跑；等三个都通过，再把 release-10.0.1 快进并入 main。GitHub 的 macOS 机器紧张时，任务排队 15 分钟左右没有机器接就会被取消，页面上写着 “not acquired by Runner”。这不是程序的错，过一阵在那次运行的页面点 Re-run jobs → Re-run failed jobs；第 3 步的发布流程碰上了也一样。

3. **运行发布流程。** 与海峰笔画一起发的时候，先等海峰笔画的发布流程跑完，再核一次 `bihua/` 里的两张表与它新标签上的同名文件逐字节相同。然后在 GitHub 的 Actions 页面选“发布”，点 Run workflow，分支选 main。版本号取自 VERSION，三个平台全部构建、测试通过以后，流程才打标签 v10.0.1、建发布页，发布说明取自 CHANGELOG 的这一节。跑完，Release v10.0.1 上应有 13 个文件：
   - `HaifengWubi-Setup.exe`，`HaifengWubi-macOS.zip`；
   - `haifengwubi86.inputplugin`、`haifengwubi98.inputplugin`、`haifengwubi86.cin`、`haifengwubi98.cin`；
   - `ibus-table-wubi-haifeng` 和 `fcitx5-table-wubi-haifeng` 的 deb、rpm，共四个；
   - `haifengwubi-tables.zip`，`quanhanzi-bihua.zip`；
   - `SHA256SUMS.txt`。

4. **下载点。** okuc.net 每 10 分钟查一次 GitHub 上的最新正式版，逐个核对大小和 SHA-256，无误才上线，服务器上不用另外操作。核对 <https://okuc.net/haifengwubi/download/latest.json> 的版本已是 10.0.1，<https://okuc.net/haifengwubi/download/v10.0.1/> 里 13 个文件齐全。半小时还没有，作者登录服务器，照抄运行：

   ```sh
   sudo systemctl start okuc-dl-sync.service
   sudo journalctl -u okuc-dl-sync.service -n 50 --no-pager
   ```

   第二条打出的最后几行写着这一次同步到了哪一版，或者错在哪里。

5. **主页。** 两个主页都在 haifengwubi.github.io 仓库，由 `pages/` 里的一份模板、两份内容生成。10.0.1 与海峰笔画 1.1 一起发，两个主页也一次更新：等两个程序的下载点都到了新版，在 bihua-home 分支上核对 `pages/haifengwubi.txt` 的 `@@ version` 是 10.0.1、`@@ date` 是发布当天，海峰笔画的 `pages/haifengbihua.txt` 同样核对，然后运行：

   ```sh
   python3 tools/build_pages.py
   python3 tools/build_pages.py --check
   ```

   第一条生成两个主页，第二条核对，不报错就提交，并进 main。等 10 分钟，让服务器同步过来。以后只发海峰五笔的时候，从 main 另开分支，只改 `pages/haifengwubi.txt`。

6. **核对。**
   - <https://okuc.net/haifengwubi/>：写着 10.0.1、发布日期和新的词数；
   - Windows、macOS、Linux 各个下载都取得到，校验值与 SHA256SUMS.txt 相符；
   - macOS 的终端命令 `curl -fsSL https://okuc.net/haifengwubi/mac.sh | bash`：在一台 Mac 上运行，装上的是 10.0.1；
   - 从 10.0.0 升级，设置、自定义短语和调频记录都在。

7. **旧版的安装包。** 留在旧的发布页上，还是撤下，由作者定；标签和历史不动。撤下以前，先看别处有没有写死旧版的下载地址。

8. **上游 ibus-table-chinese。** 每发一版，都备好给 <https://github.com/mike-fabian/ibus-table-chinese> 的合并请求；送不送、什么时候送，由作者定。上游 1.8.16 里是 10.0.0。在作者的复刻 haifengwubi/ibus-table-chinese 上，从上游最新的 main 另开分支，换这几样：
   - `tables/wubi-haifeng/` 下的六个文件（86、98 两版各有 .head、.UTF-8、.tail），取自 `python3 tools/hfwb.py build` 生成的 `dist/upstream/ibus-table-chinese/tables/wubi-haifeng/`；
   - `metainfo/` 下的两个 appdata.xml，取自 `platforms/linux/metainfo/`；
   - `tables/wubi-haifeng/README` 里写的条数，变了就改。

# 版本不变，只换 Fcitx5、Windows 或 macOS 安装包

只是一个平台的安装包有错、码表和别的文件都没有动的时候，不必出新版：

1. 把打包号加 1，写成“版本:打包号”，从 2 起，版本一换自动作废：Fcitx5 的是 `tools/package_linux.sh` 里的 FCITX_RESPIN，Windows 的是 `platforms/windows/RESPIN`，macOS 的是 `platforms/macos/RESPIN`。CHANGELOG 这一版里写明换了什么，连同新的打包号，如 10.0.1-2。
2. 推上分支，等“校验”“Windows”或“macOS”通过。作者说“发”以后，并进 main。
3. 在 Actions 页面选“换 Fcitx5 安装包”“换 Windows 安装包”或“换 macOS 安装包”，点 Run workflow，分支选 main。它重编、重测，通过了才换掉发布页上的安装包和 SHA256SUMS.txt，并更新说明；标签和别的文件不动。不要运行“发布”流程：它会换掉全部文件，并把标签移走。
4. 下载点每一版只同步一次，换过文件要作者在服务器上运行：

   ```sh
   sudo bash /srv/okuc-site/current/tools/okuc-dl-refresh.sh
   ```
