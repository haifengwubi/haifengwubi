# Linux

Linux 版直接用系统自带的码表引擎：IBus 的 ibus-table 和 Fcitx5 的码表引擎。

## 本项目的安装包

| 包名 | 依赖 | 装入的文件 |
|---|---|---|
| `haifengwubi-ibus` | ibus-table | `/usr/share/ibus-table/tables/haifengwubi86.db`、`haifengwubi98.db` 及图标 |
| `haifengwubi-fcitx5` | deb 为 fcitx5-table，rpm 为 fcitx5-chinese-addons | `/usr/share/fcitx5/table/haifengwubi86.main.dict` 等码表、`inputmethod/*.conf`、图标 |

码表文件名用 `haifengwubi86`、`haifengwubi98`。各发行版的 ibus-table-chinese 里已经有旧版海峰五笔，文件名是 `wubi-haifeng86`。两边名字不同，才不会互相覆盖文件、把系统包管理弄乱。IBus 里本项目的输入法显示为“海峰五笔86 v10”“海峰五笔98 v10”，好与旧版区分。

打包脚本是 `tools/package_linux.sh`，需要 ibus-table、libime-bin、dpkg-deb 和 rpm。

## 提交给上游 ibus-table-chinese

`python3 tools/hfwb.py build` 会在 `dist/upstream/ibus-table-chinese/` 下生成上游格式的 `wubi-haifeng86.head/.UTF-8/.tail` 和新增的 `wubi-haifeng98`。86 沿用上游现有的表名和 UUID，发行版用户升级后会直接换成 v10。

## 默认设置

- 默认按使用频度调整词序（IBus 的 DYNAMIC_ADJUST、Fcitx5 的 OrderPolicy=Freq）：常用的候选往前排，从不改选的词序不受影响；Fcitx5 的一码、二码不调序。用户可以在输入法设置里关掉。
- IBus 的语言过滤设为显示全部字符、不按简繁重排，这样才能保住码表设定的上屏顺序。
- 自造词按 `tables/zhengma86.txt`、`tables/zhengma98.txt` 里的造词正码取码。
