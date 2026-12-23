// 海峰五笔码表的读取与查询，格式见 HfwbTable.h。

#include "Private.h"
#include "HfwbTable.h"
#include <string.h>

static_assert(sizeof(UINT32) == 4, "UINT32 must be 4 bytes");

CHfwbTable::CHfwbTable()
    : _hFile(INVALID_HANDLE_VALUE), _hMapping(nullptr), _pView(nullptr),
      _pCodes(nullptr), _pOffsets(nullptr), _pLevels(nullptr), _pBlob(nullptr),
      _codeCount(0), _wordCount(0), _blobUnits(0)
{
}

CHfwbTable::~CHfwbTable()
{
    Close();
}

void CHfwbTable::Close()
{
    if (_pView)
    {
        UnmapViewOfFile(_pView);
        _pView = nullptr;
    }
    if (_hMapping)
    {
        CloseHandle(_hMapping);
        _hMapping = nullptr;
    }
    if (_hFile != INVALID_HANDLE_VALUE)
    {
        CloseHandle(_hFile);
        _hFile = INVALID_HANDLE_VALUE;
    }
    _pCodes = nullptr;
    _pOffsets = nullptr;
    _pLevels = nullptr;
    _pBlob = nullptr;
    _codeCount = _wordCount = _blobUnits = 0;
}

BOOL CHfwbTable::Open(_In_z_ LPCWSTR pwszPath)
{
    Close();

    _hFile = CreateFileW(pwszPath, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (_hFile == INVALID_HANDLE_VALUE)
    {
        return FALSE;
    }

    LARGE_INTEGER size = {};
    if (!GetFileSizeEx(_hFile, &size) || size.QuadPart < 32)
    {
        Close();
        return FALSE;
    }

    _hMapping = CreateFileMappingW(_hFile, nullptr, PAGE_READONLY, 0, 0, nullptr);
    if (!_hMapping)
    {
        Close();
        return FALSE;
    }
    _pView = static_cast<const BYTE *>(MapViewOfFile(_hMapping, FILE_MAP_READ, 0, 0, 0));
    if (!_pView)
    {
        Close();
        return FALSE;
    }

    const UINT32 *header = reinterpret_cast<const UINT32 *>(_pView);
    if (memcmp(_pView, "HFWB", 4) != 0 || header[1] != 2)
    {
        Close();
        return FALSE;
    }
    _codeCount = header[2];
    _wordCount = header[3];
    _blobUnits = header[4];

    ULONGLONG codesOffset = 32;
    ULONGLONG offsetsOffset = codesOffset + 12ULL * _codeCount;
    ULONGLONG levelsOffset = offsetsOffset + 4ULL * (static_cast<ULONGLONG>(_wordCount) + 1);
    ULONGLONG blobOffset = levelsOffset + ((static_cast<ULONGLONG>(_wordCount) + 3) & ~3ULL);
    ULONGLONG needed = blobOffset + 2ULL * _blobUnits;
    if (needed > static_cast<ULONGLONG>(size.QuadPart))
    {
        Close();
        return FALSE;
    }

    _pCodes = reinterpret_cast<const CodeEntry *>(_pView + codesOffset);
    _pOffsets = reinterpret_cast<const UINT32 *>(_pView + offsetsOffset);
    _pLevels = _pView + levelsOffset;
    _pBlob = reinterpret_cast<const WCHAR *>(_pView + blobOffset);
    return TRUE;
}

UINT CHfwbTable::Lookup(_In_reads_(cchCode) const WCHAR *pwchCode, DWORD_PTR cchCode, DWORD maxLevel, _Inout_ CSampleImeArray<CCandidateListItem> *pItemList) const
{
    if (!_pView || !pwchCode || cchCode == 0 || cchCode > 4 || !pItemList)
    {
        return 0;
    }

    char key[4] = { 0, 0, 0, 0 };
    for (DWORD_PTR i = 0; i < cchCode; i++)
    {
        WCHAR wch = pwchCode[i];
        if (wch >= L'A' && wch <= L'Z')
        {
            wch = static_cast<WCHAR>(wch - L'A' + L'a');
        }
        if (wch < L'a' || wch > L'z')
        {
            return 0;
        }
        key[i] = static_cast<char>(wch);
    }

    // 二分查找编码
    UINT32 lo = 0;
    UINT32 hi = _codeCount;
    while (lo < hi)
    {
        UINT32 mid = lo + (hi - lo) / 2;
        if (memcmp(_pCodes[mid].code, key, 4) < 0)
        {
            lo = mid + 1;
        }
        else
        {
            hi = mid;
        }
    }
    if (lo >= _codeCount || memcmp(_pCodes[lo].code, key, 4) != 0)
    {
        return 0;
    }

    const CodeEntry &entry = _pCodes[lo];
    UINT added = 0;
    for (UINT32 i = entry.first; i < entry.first + entry.count && i < _wordCount; i++)
    {
        if (_pLevels[i] > maxLevel)
        {
            continue;
        }
        UINT32 start = _pOffsets[i];
        UINT32 end = _pOffsets[i + 1];
        if (end <= start || end > _blobUnits)
        {
            continue;
        }
        CCandidateListItem *pItem = pItemList->Append();
        if (!pItem)
        {
            break;
        }
        pItem->_ItemString.Set(_pBlob + start, end - start);
        pItem->_FindKeyCode.Set(nullptr, 0);
        added++;
    }
    return added;
}

UINT CHfwbTable::LookupWildcard(_In_reads_(cchPattern) const WCHAR *pwchPattern, DWORD_PTR cchPattern, WCHAR wildcard, DWORD maxLevel,
                                UINT maxCount, _Inout_ std::vector<WildcardHit> *pHits) const
{
    if (!_pView || !pwchPattern || cchPattern == 0 || cchPattern > 4 || !pHits || maxCount == 0)
    {
        return 0;
    }
    char pattern[4] = {};
    for (DWORD_PTR i = 0; i < cchPattern; i++)
    {
        WCHAR ch = pwchPattern[i];
        if (ch >= L'A' && ch <= L'Z')
        {
            ch = static_cast<WCHAR>(ch - L'A' + L'a');
        }
        if (ch < L'a' || ch > L'z')
        {
            return 0;
        }
        pattern[i] = static_cast<char>(ch);
    }
    char any = static_cast<char>(wildcard >= L'A' && wildcard <= L'Z' ? wildcard - L'A' + L'a' : wildcard);

    // 先找出所有相配的编码（码表按编码的字节序排好，即字母顺序）
    std::vector<UINT32> matches;
    for (UINT32 c = 0; c < _codeCount; c++)
    {
        const char *code = _pCodes[c].code;
        DWORD_PTR length = 0;
        while (length < 4 && code[length])
        {
            length++;
        }
        if (length != cchPattern)
        {
            continue;
        }
        bool ok = true;
        for (DWORD_PTR i = 0; i < length && ok; i++)
        {
            ok = pattern[i] == any || pattern[i] == code[i];
        }
        if (ok)
        {
            matches.push_back(c);
        }
    }

    // 再按名次取候选：第 0 名取遍各编码，再第 1 名……
    UINT added = 0;
    for (UINT32 rank = 0; added < maxCount; rank++)
    {
        bool any_left = false;
        for (UINT32 c : matches)
        {
            const CodeEntry &entry = _pCodes[c];
            if (rank >= entry.count)
            {
                continue;
            }
            any_left = true;
            UINT32 i = entry.first + rank;
            if (i >= _wordCount || _pLevels[i] > maxLevel)
            {
                continue;
            }
            UINT32 start = _pOffsets[i];
            UINT32 end = _pOffsets[i + 1];
            if (end <= start || end > _blobUnits)
            {
                continue;
            }
            WildcardHit hit;
            hit.text = _pBlob + start;
            hit.length = end - start;
            memcpy(hit.code, entry.code, 4);
            pHits->push_back(hit);
            if (++added >= maxCount)
            {
                break;
            }
        }
        if (!any_left)
        {
            break;
        }
    }
    return added;
}
