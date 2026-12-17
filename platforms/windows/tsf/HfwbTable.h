// 海峰五笔码表：编译好的二进制文件，以只读内存映射打开，多个进程共用同一份物理内存。
//
// 文件格式（小端序），由 tools/hfwb.py 生成：
//   0   char[4]   "HFWB"
//   4   uint32    格式版本，= 1
//   8   uint32    编码个数 N
//   12  uint32    候选个数 M
//   16  uint32    字串区长度 L（UTF-16 码元数）
//   20  uint32[3] 保留，= 0
//   32  N 项 { char code[4]; uint32 first; uint32 count; }，按 code 的字节序升序，不足 4 位补 0
//       M+1 项 uint32：每个候选在字串区的起点；最后一项等于 L
//       L 个 uint16：字串区（UTF-16LE）
// 同一编码的候选按上屏顺序连续存放。

#pragma once

#include "Private.h"
#include "SampleIMEBaseStructure.h"

class CHfwbTable
{
public:
    CHfwbTable();
    ~CHfwbTable();

    BOOL Open(_In_z_ LPCWSTR pwszPath);
    void Close();
    BOOL IsOpen() const { return _pView != nullptr; }

    // 按码表顺序把编码 pwchCode（1–4 个字母，大小写不论）的候选追加到 pItemList。
    // 候选字串直接指向映射区，调用方用完即弃，不得在 Close() 之后使用。
    UINT Lookup(_In_reads_(cchCode) const WCHAR *pwchCode, DWORD_PTR cchCode, _Inout_ CSampleImeArray<CCandidateListItem> *pItemList) const;

private:
    struct CodeEntry
    {
        char code[4];
        UINT32 first;
        UINT32 count;
    };

    HANDLE _hFile;
    HANDLE _hMapping;
    const BYTE *_pView;
    const CodeEntry *_pCodes;
    const UINT32 *_pOffsets;
    const WCHAR *_pBlob;
    UINT32 _codeCount;
    UINT32 _wordCount;
    UINT32 _blobUnits;
};
