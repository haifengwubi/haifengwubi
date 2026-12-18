# 主码表

86、98 两版各分四档，共八个码表：

- `haifengwubi86-none.txt`、`haifengwubi98-none.txt`：无词库，只有单字（含容错码和符号）
- `haifengwubi86-small.txt`、`haifengwubi98-small.txt`：小词库
- `haifengwubi86-medium.txt`、`haifengwubi98-medium.txt`：中词库
- `haifengwubi86-large.txt`、`haifengwubi98-large.txt`：大词库

格式：UTF-8 纯文本，每行“编码<Tab>字词”。编码由 a 至 z 组成，最长 4 位。同一编码的所有候选必须排在一起，排列顺序就是上屏顺序。

不收与统一汉字重复的 CJK 兼容汉字（共 1,002 个，一经 Unicode 规范化就变成对应的统一汉字）；兼容汉字区里 U+FA0E 等 12 个本身就是统一汉字，照收。

四档依次完全包含：无词库 ⊂ 小词库 ⊂ 中词库 ⊂ 大词库。较小一档每个编码下的全部条目，都按原先后出现在较大一档里，多出来的全是词组；四档的单字完全相同。

`zhengma86.txt`、`zhengma98.txt` 是造词正码表，每行“字<Tab>正码”，用户自造词时按它取码。`extras/` 下是联想词表和字符集过滤用的字集，由 `tools/make_extras.py` 生成。

这些文件是唯一的数据源。修订码表只改这里，改完运行：

```sh
python3 tools/hfwb.py check
```

脚本会校验格式、重复条目、重复的兼容汉字、同码连续、两版字集一致和四档依次完全包含，再生成各平台码表并逐条还原比对。校验不通过的改动不能合并。
