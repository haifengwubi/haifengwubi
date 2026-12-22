# 来源与许可说明

海峰五笔的码表和程序以 BSD 三条款许可发布，见 LICENSE。仓库里用到的别人的代码和数据，各依原来的许可。

## 程序代码

Windows 版输入法（`platforms/windows/tsf/`）的底子是微软官方示例库 Windows-classic-samples 里的 SampleIME，以 MIT 许可发布（Copyright (c) Microsoft Corporation）。许可文件放在 `platforms/windows/tsf/LICENSE-SampleIME.txt`，安装程序也一并装上。

Windows 安装程序的中文界面文字 `platforms/windows/ChineseSimplified.isl` 取自 GitHub 上的 kira-96/Inno-Setup-Chinese-Simplified-Translation，以 MIT 许可发布（Copyright (c) 2019 - 2020 kirakira）。许可文件放在 `platforms/windows/LICENSE-ChineseSimplified.txt`，安装程序也一并装上。

## 数据

编词库用到的语料、词典和名单，各自的出处、许可和用处，见 SOURCES.md。这些资料的文件都没有收进仓库，码表里只有词和它的五笔编码。

字集文件 `tables/extras/tghz2013.txt`（《通用规范汉字表》8,105 字）由 Unihan 数据库（Unicode 18.0）的 kTGHZ2013 字段生成。Unihan 数据库以 Unicode License V3（SPDX 标识 Unicode-3.0）发布，许可声明如下：

```
UNICODE LICENSE V3

COPYRIGHT AND PERMISSION NOTICE

Copyright © 1991-2026 Unicode, Inc.

NOTICE TO USER: Carefully read the following legal agreement. BY
DOWNLOADING, INSTALLING, COPYING OR OTHERWISE USING DATA FILES, AND/OR
SOFTWARE, YOU UNEQUIVOCALLY ACCEPT, AND AGREE TO BE BOUND BY, ALL OF THE
TERMS AND CONDITIONS OF THIS AGREEMENT. IF YOU DO NOT AGREE, DO NOT
DOWNLOAD, INSTALL, COPY, DISTRIBUTE OR USE THE DATA FILES OR SOFTWARE.

Permission is hereby granted, free of charge, to any person obtaining a
copy of data files and any associated documentation (the "Data Files") or
software and any associated documentation (the "Software") to deal in the
Data Files or Software without restriction, including without limitation
the rights to use, copy, modify, merge, publish, distribute, and/or sell
copies of the Data Files or Software, and to permit persons to whom the
Data Files or Software are furnished to do so, provided that either (a)
this copyright and permission notice appear with all copies of the Data
Files or Software, or (b) this copyright and permission notice appear in
associated Documentation.

THE DATA FILES AND SOFTWARE ARE PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF
MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT OF
THIRD PARTY RIGHTS.

IN NO EVENT SHALL THE COPYRIGHT HOLDER OR HOLDERS INCLUDED IN THIS NOTICE
BE LIABLE FOR ANY CLAIM, OR ANY SPECIAL INDIRECT OR CONSEQUENTIAL DAMAGES,
OR ANY DAMAGES WHATSOEVER RESULTING FROM LOSS OF USE, DATA OR PROFITS,
WHETHER IN AN ACTION OF CONTRACT, NEGLIGENCE OR OTHER TORTIOUS ACTION,
ARISING OUT OF OR IN CONNECTION WITH THE USE OR PERFORMANCE OF THE DATA
FILES OR SOFTWARE.

Except as contained in this notice, the name of a copyright holder shall
not be used in advertising or otherwise to promote the sale, use or other
dealings in these Data Files or Software without prior written
authorization of the copyright holder.
```
