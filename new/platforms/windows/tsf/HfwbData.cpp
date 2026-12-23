// 输入法附加数据，见 HfwbData.h。

#include "HfwbData.h"
#include "HfwbSettings.h"

#include <shellapi.h>
#include <shlobj.h>

#include <algorithm>
#include <string.h>
#include <wchar.h>

namespace Hfwb
{
    namespace
    {
        HMODULE g_module = nullptr;

        BOOL FileExists(LPCWSTR path)
        {
            DWORD attr = GetFileAttributesW(path);
            return attr != INVALID_FILE_ATTRIBUTES && !(attr & FILE_ATTRIBUTE_DIRECTORY);
        }

        // 去掉路径最后一段（含分隔符）。没有分隔符时返回 FALSE。
        BOOL StripLastComponent(WCHAR *path)
        {
            WCHAR *slash = wcsrchr(path, L'\\');
            if (!slash)
            {
                return FALSE;
            }
            *slash = L'\0';
            return TRUE;
        }

        BOOL JoinPath(WCHAR *out, DWORD cch, LPCWSTR dir, LPCWSTR name)
        {
            return _snwprintf_s(out, cch, _TRUNCATE, L"%s\\%s", dir, name) > 0;
        }

        BOOL ReadWholeFile(LPCWSTR path, std::string *out)
        {
            HANDLE file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                                      nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
            if (file == INVALID_HANDLE_VALUE)
            {
                return FALSE;
            }
            LARGE_INTEGER size = {};
            BOOL ok = GetFileSizeEx(file, &size) && size.QuadPart < 64LL * 1024 * 1024;
            if (ok)
            {
                out->resize(static_cast<size_t>(size.QuadPart));
                DWORD read = 0;
                ok = size.QuadPart == 0 || (ReadFile(file, &(*out)[0], static_cast<DWORD>(size.QuadPart), &read, nullptr)
                                            && read == static_cast<DWORD>(size.QuadPart));
            }
            CloseHandle(file);
            return ok;
        }

        // 文本文件内容转成 UTF-16：认 UTF-8（可带 BOM）和带 BOM 的 UTF-16LE。
        std::wstring DecodeText(const std::string &bytes)
        {
            if (bytes.size() >= 2 && static_cast<BYTE>(bytes[0]) == 0xFF && static_cast<BYTE>(bytes[1]) == 0xFE)
            {
                return std::wstring(reinterpret_cast<const WCHAR *>(bytes.data() + 2), (bytes.size() - 2) / sizeof(WCHAR));
            }
            size_t skip = (bytes.size() >= 3 && static_cast<BYTE>(bytes[0]) == 0xEF && static_cast<BYTE>(bytes[1]) == 0xBB
                           && static_cast<BYTE>(bytes[2]) == 0xBF) ? 3 : 0;
            return Utf8ToWide(bytes.data() + skip, bytes.size() - skip);
        }

        BOOL IsHan(UINT32 cp)
        {
            return (cp >= 0x3400 && cp <= 0x4DBF) || (cp >= 0x4E00 && cp <= 0x9FFF) || (cp >= 0xF900 && cp <= 0xFAFF)
                || (cp >= 0x20000 && cp <= 0x3FFFF);
        }

        // 取 UTF-16 串在 i 处的码位，并把 i 移到下一个字符。
        UINT32 NextCodePoint(const WCHAR *text, size_t len, size_t *i)
        {
            UINT32 c = text[*i];
            (*i)++;
            if (c >= 0xD800 && c <= 0xDBFF && *i < len && text[*i] >= 0xDC00 && text[*i] <= 0xDFFF)
            {
                c = 0x10000 + ((c - 0xD800) << 10) + (text[*i] - 0xDC00);
                (*i)++;
            }
            return c;
        }
    }

    std::wstring Utf8ToWide(const char *data, size_t len)
    {
        if (len == 0)
        {
            return std::wstring();
        }
        int n = MultiByteToWideChar(CP_UTF8, 0, data, static_cast<int>(len), nullptr, 0);
        std::wstring out(n > 0 ? n : 0, L'\0');
        if (n > 0)
        {
            MultiByteToWideChar(CP_UTF8, 0, data, static_cast<int>(len), &out[0], n);
        }
        return out;
    }

    std::string WideToUtf8(const WCHAR *data, size_t len)
    {
        if (len == 0)
        {
            return std::string();
        }
        int n = WideCharToMultiByte(CP_UTF8, 0, data, static_cast<int>(len), nullptr, 0, nullptr, nullptr);
        std::string out(n > 0 ? n : 0, '\0');
        if (n > 0)
        {
            WideCharToMultiByte(CP_UTF8, 0, data, static_cast<int>(len), &out[0], n, nullptr, nullptr);
        }
        return out;
    }

    // ---------------------------------------------------------------- 文件位置

    void SetModule(HMODULE module)
    {
        g_module = module;
    }

    BOOL FindInstallFile(_In_z_ LPCWSTR name, _Out_writes_(cch) WCHAR *path, DWORD cch)
    {
        WCHAR dir[MAX_PATH] = {};
        DWORD n = GetModuleFileNameW(g_module, dir, ARRAYSIZE(dir));
        if (n == 0 || n >= ARRAYSIZE(dir) || !StripLastComponent(dir))
        {
            return FALSE;
        }
        for (int level = 0; level < 2; level++)
        {
            if (JoinPath(path, cch, dir, name) && FileExists(path))
            {
                return TRUE;
            }
            if (!StripLastComponent(dir))
            {
                break;
            }
        }
        return FALSE;
    }

    BOOL UserDataFile(_In_z_ LPCWSTR name, _Out_writes_(cch) WCHAR *path, DWORD cch, BOOL createDir)
    {
        PWSTR appData = nullptr;
        if (FAILED(SHGetKnownFolderPath(FOLDERID_RoamingAppData, KF_FLAG_DEFAULT, nullptr, &appData)))
        {
            return FALSE;
        }
        WCHAR dir[MAX_PATH] = {};
        BOOL ok = _snwprintf_s(dir, ARRAYSIZE(dir), _TRUNCATE, L"%s\\HaifengWubi", appData) > 0;
        CoTaskMemFree(appData);
        if (!ok)
        {
            return FALSE;
        }
        if (createDir)
        {
            CreateDirectoryW(dir, nullptr);
        }
        return JoinPath(path, cch, dir, name);
    }

    // ---------------------------------------------------------------- 字符集过滤

    namespace
    {
        void LoadCharsetFile(LPCWSTR name, std::vector<UINT32> *out)
        {
            WCHAR path[MAX_PATH];
            std::string bytes;
            if (!FindInstallFile(name, path, ARRAYSIZE(path)) || !ReadWholeFile(path, &bytes))
            {
                return;
            }
            std::wstring text = DecodeText(bytes);
            size_t pos = 0;
            while (pos < text.size())
            {
                size_t end = text.find(L'\n', pos);
                if (end == std::wstring::npos)
                {
                    end = text.size();
                }
                if (end > pos && text[pos] != L'#')
                {
                    size_t i = pos;
                    UINT32 cp = NextCodePoint(text.data(), end, &i);
                    if (IsHan(cp))
                    {
                        out->push_back(cp);
                    }
                }
                pos = end + 1;
            }
            std::sort(out->begin(), out->end());
        }

        struct Charsets
        {
            std::vector<UINT32> gbk;
            std::vector<UINT32> tghz;
            Charsets()
            {
                LoadCharsetFile(L"gbk.txt", &gbk);
                LoadCharsetFile(L"tghz2013.txt", &tghz);
            }
        };

        const Charsets &GetCharsets()
        {
            static const Charsets charsets;
            return charsets;
        }
    }

    BOOL CharsetAllows(DWORD charset, _In_reads_(len) const WCHAR *text, size_t len)
    {
        if (charset == HFWB_CHARSET_ALL || !text)
        {
            return TRUE;
        }
        const std::vector<UINT32> &set = charset == HFWB_CHARSET_GBK ? GetCharsets().gbk : GetCharsets().tghz;
        if (set.empty())
        {
            return TRUE;
        }
        size_t i = 0;
        while (i < len)
        {
            UINT32 cp = NextCodePoint(text, len, &i);
            if (IsHan(cp) && !std::binary_search(set.begin(), set.end(), cp))
            {
                return FALSE;
            }
        }
        return TRUE;
    }

    // ---------------------------------------------------------------- 联想词表
    //
    // haifengwubi.hfwa（小端序，由 tools/hfwb.py 生成）：
    //   0   char[4]   "HFWA"
    //   4   uint32    格式版本，= 1
    //   8   uint32    词数 N
    //   12  uint32    字串区长度 L（UTF-16 码元数）
    //   16  uint32[4] 保留
    //   32  N+1 项 uint32：每个词在字串区的起点，最后一项等于 L
    //       N 项 uint32：词频名次（低 30 位），越小越常用；最高位为 1 表示大词库才有，次高位为 1 表示中词库才有，都为 0 是小词库里的词
    //       L 个 uint16：字串区
    // 词按 UTF-16 码元逐个比较升序排列，供二分查找前缀。

    namespace
    {
        class AssocTable
        {
        public:
            AssocTable()
            {
                WCHAR path[MAX_PATH];
                if (FindInstallFile(L"haifengwubi.hfwa", path, ARRAYSIZE(path)))
                {
                    Open(path);
                }
            }

            ~AssocTable()
            {
                if (_view) UnmapViewOfFile(_view);
                if (_mapping) CloseHandle(_mapping);
                if (_file != INVALID_HANDLE_VALUE) CloseHandle(_file);
            }

            static DWORD LevelOf(UINT32 rank) { return (rank & 0x80000000u) ? 3 : (rank & 0x40000000u) ? 2 : 1; }

            void Lookup(const WCHAR *prefix, size_t len, UINT maxCount, std::vector<WordRef> *out, DWORD maxLevel) const
            {
                if (!_view || len == 0 || maxCount == 0)
                {
                    return;
                }
                // 第一个不小于 prefix 的词
                UINT32 lo = 0, hi = _count;
                while (lo < hi)
                {
                    UINT32 mid = lo + (hi - lo) / 2;
                    if (Compare(mid, prefix, len) < 0)
                    {
                        lo = mid + 1;
                    }
                    else
                    {
                        hi = mid;
                    }
                }
                std::vector<std::pair<UINT32, UINT32>> found;   // (名次, 序号)
                for (UINT32 i = lo; i < _count && found.size() < 20000; i++)
                {
                    UINT32 wordLen = _offsets[i + 1] - _offsets[i];
                    if (wordLen < len || wmemcmp(_blob + _offsets[i], prefix, len) != 0)
                    {
                        break;
                    }
                    if (wordLen > len && LevelOf(_ranks[i]) <= maxLevel)
                    {
                        found.emplace_back(_ranks[i] & 0x3FFFFFFFu, i);
                    }
                }
                size_t take = std::min<size_t>(maxCount, found.size());
                std::partial_sort(found.begin(), found.begin() + take, found.end());
                for (size_t k = 0; k < take; k++)
                {
                    UINT32 i = found[k].second;
                    out->push_back({ _blob + _offsets[i], _offsets[i + 1] - _offsets[i] });
                }
            }

        private:
            void Open(LPCWSTR path)
            {
                _file = CreateFileW(path, GENERIC_READ, FILE_SHARE_READ, nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
                if (_file == INVALID_HANDLE_VALUE)
                {
                    return;
                }
                LARGE_INTEGER size = {};
                if (!GetFileSizeEx(_file, &size) || size.QuadPart < 32)
                {
                    return;
                }
                _mapping = CreateFileMappingW(_file, nullptr, PAGE_READONLY, 0, 0, nullptr);
                if (!_mapping)
                {
                    return;
                }
                const BYTE *view = static_cast<const BYTE *>(MapViewOfFile(_mapping, FILE_MAP_READ, 0, 0, 0));
                if (!view)
                {
                    return;
                }
                const UINT32 *header = reinterpret_cast<const UINT32 *>(view);
                ULONGLONG count = header[2], units = header[3];
                ULONGLONG needed = 32 + 4 * (count + 1) + 4 * count + 2 * units;
                if (memcmp(view, "HFWA", 4) != 0 || header[1] != 1 || needed > static_cast<ULONGLONG>(size.QuadPart))
                {
                    UnmapViewOfFile(view);
                    return;
                }
                _offsets = reinterpret_cast<const UINT32 *>(view + 32);
                _ranks = _offsets + count + 1;
                _blob = reinterpret_cast<const WCHAR *>(_ranks + count);
                if (_offsets[count] != units)
                {
                    UnmapViewOfFile(view);
                    return;
                }
                _count = static_cast<UINT32>(count);
                _view = view;
            }

            // 词 i 与 prefix 逐码元比较；prefix 是词的前缀时视为“词不小于 prefix”。
            int Compare(UINT32 i, const WCHAR *prefix, size_t len) const
            {
                const WCHAR *w = _blob + _offsets[i];
                size_t wlen = _offsets[i + 1] - _offsets[i];
                size_t n = wlen < len ? wlen : len;
                for (size_t k = 0; k < n; k++)
                {
                    if (w[k] != prefix[k])
                    {
                        return w[k] < prefix[k] ? -1 : 1;
                    }
                }
                return wlen < len ? -1 : 0;
            }

            HANDLE _file = INVALID_HANDLE_VALUE;
            HANDLE _mapping = nullptr;
            const BYTE *_view = nullptr;
            const UINT32 *_offsets = nullptr;
            const UINT32 *_ranks = nullptr;
            const WCHAR *_blob = nullptr;
            UINT32 _count = 0;
        };

        const AssocTable &GetAssocTable()
        {
            static const AssocTable table;
            return table;
        }
    }

    void LookupAssociations(_In_reads_(len) const WCHAR *prefix, size_t len, UINT maxCount, _Inout_ std::vector<WordRef> *out,
                            DWORD maxLevel)
    {
        GetAssocTable().Lookup(prefix, len, maxCount, out, maxLevel);
    }

    // ---------------------------------------------------------------- 自定义短语

    namespace
    {
        const char kPhraseTemplate[] =
            "# 海峰五笔自定义短语\r\n"
            "#\r\n"
            "# 每行一条：编码、空格（或 Tab）、短语。编码是 1 到 4 个英文字母。\r\n"
            "# 同一编码可以写好几条，按先后排在候选的最前面。以 # 开头的行是说明，不起作用。\r\n"
            "# 短语里写 \\n 表示换行，\\t 表示 Tab，\\\\ 表示反斜杠。\r\n"
            "# 保存后马上生效，不用重新启动。\r\n"
            "#\r\n"
            "# 例（去掉行首的 # 就能用）：\r\n"
            "# hfwb 海峰五笔\r\n"
            "# dz 广东省深圳市南山区\r\n"
            "# qm 孙海峰\\n深圳大学传播学院\r\n";

        struct PhraseCache
        {
            SRWLOCK lock = SRWLOCK_INIT;
            std::shared_ptr<const PhraseSet> set = std::make_shared<PhraseSet>();
            FILETIME stamp = {};
            ULONGLONG size = 0;
            ULONGLONG checkedAt = 0;
            BOOL checked = FALSE;
        };

        PhraseCache &GetPhraseCache()
        {
            static PhraseCache cache;
            return cache;
        }
    }

    BOOL CustomPhrasesPath(_Out_writes_(cch) WCHAR *path, DWORD cch)
    {
        return UserDataFile(L"custom_phrases.txt", path, cch, FALSE);
    }

    BOOL EnsureCustomPhrasesFile()
    {
        WCHAR path[MAX_PATH];
        if (!UserDataFile(L"custom_phrases.txt", path, ARRAYSIZE(path), TRUE))
        {
            return FALSE;
        }
        if (FileExists(path))
        {
            return TRUE;
        }
        HANDLE file = CreateFileW(path, GENERIC_WRITE, 0, nullptr, CREATE_NEW, FILE_ATTRIBUTE_NORMAL, nullptr);
        if (file == INVALID_HANDLE_VALUE)
        {
            return GetLastError() == ERROR_FILE_EXISTS;
        }
        static const BYTE bom[] = { 0xEF, 0xBB, 0xBF };   // 带 BOM，老版记事本也能认出 UTF-8
        DWORD written = 0;
        BOOL ok = WriteFile(file, bom, sizeof(bom), &written, nullptr)
               && WriteFile(file, kPhraseTemplate, sizeof(kPhraseTemplate) - 1, &written, nullptr);
        CloseHandle(file);
        return ok;
    }

    void ParseCustomPhrases(const std::wstring &text, _Out_ PhraseSet *out)
    {
        out->byCode.clear();
        size_t pos = 0;
        while (pos < text.size())
        {
            size_t end = text.find(L'\n', pos);
            if (end == std::wstring::npos)
            {
                end = text.size();
            }
            size_t i = pos;
            size_t lineEnd = end;
            while (lineEnd > i && (text[lineEnd - 1] == L'\r' || text[lineEnd - 1] == L' ' || text[lineEnd - 1] == L'\t'))
            {
                lineEnd--;
            }
            while (i < lineEnd && (text[i] == L' ' || text[i] == L'\t' || text[i] == 0xFEFF))
            {
                i++;
            }
            pos = end + 1;
            if (i >= lineEnd || text[i] == L'#')
            {
                continue;
            }
            std::wstring code;
            while (i < lineEnd && ((text[i] >= L'a' && text[i] <= L'z') || (text[i] >= L'A' && text[i] <= L'Z')))
            {
                code.push_back(static_cast<WCHAR>(text[i] | 0x20));
                i++;
            }
            if (code.empty() || code.size() > 4 || i >= lineEnd || (text[i] != L' ' && text[i] != L'\t'))
            {
                continue;
            }
            while (i < lineEnd && (text[i] == L' ' || text[i] == L'\t'))
            {
                i++;
            }
            std::wstring phrase;
            for (; i < lineEnd; i++)
            {
                if (text[i] == L'\\' && i + 1 < lineEnd)
                {
                    WCHAR next = text[i + 1];
                    if (next == L'n' || next == L't' || next == L'\\')
                    {
                        phrase.push_back(next == L'n' ? L'\n' : next == L't' ? L'\t' : L'\\');
                        i++;
                        continue;
                    }
                }
                phrase.push_back(text[i]);
            }
            if (!phrase.empty())
            {
                out->byCode[code].push_back(phrase);
            }
        }
    }

    std::shared_ptr<const PhraseSet> CustomPhrases()
    {
        PhraseCache &cache = GetPhraseCache();
        ULONGLONG now = GetTickCount64();
        AcquireSRWLockShared(&cache.lock);
        std::shared_ptr<const PhraseSet> current = cache.set;
        BOOL fresh = cache.checked && now - cache.checkedAt < 2000;
        ReleaseSRWLockShared(&cache.lock);
        if (fresh)
        {
            return current;
        }

        AcquireSRWLockExclusive(&cache.lock);
        if (!(cache.checked && now - cache.checkedAt < 2000))
        {
            WCHAR path[MAX_PATH];
            WIN32_FILE_ATTRIBUTE_DATA info = {};
            if (!CustomPhrasesPath(path, ARRAYSIZE(path)) || !GetFileAttributesExW(path, GetFileExInfoStandard, &info))
            {
                if (cache.size != 0 || cache.stamp.dwLowDateTime || cache.stamp.dwHighDateTime || !cache.checked)
                {
                    cache.set = std::make_shared<PhraseSet>();
                }
                cache.stamp = {};
                cache.size = 0;
            }
            else
            {
                ULONGLONG size = (static_cast<ULONGLONG>(info.nFileSizeHigh) << 32) | info.nFileSizeLow;
                if (!cache.checked || CompareFileTime(&info.ftLastWriteTime, &cache.stamp) != 0 || size != cache.size)
                {
                    std::string bytes;
                    auto set = std::make_shared<PhraseSet>();
                    if (ReadWholeFile(path, &bytes))
                    {
                        ParseCustomPhrases(DecodeText(bytes), set.get());
                    }
                    cache.set = set;
                    cache.stamp = info.ftLastWriteTime;
                    cache.size = size;
                }
            }
            cache.checked = TRUE;
            cache.checkedAt = now;
        }
        current = cache.set;
        ReleaseSRWLockExclusive(&cache.lock);
        return current;
    }

    // ---------------------------------------------------------------- 调整词频
    //
    // 每版两个文件：freqNN.txt 是汇总（每行“编码<Tab>字词<Tab>次数”），freqNN.log 是流水（每行“编码<Tab>字词”，
    // 每上屏一次追加一行）。各进程读汇总再读流水得到当前次数，之后只读流水新增的部分；流水满 256 KB 时并入汇总。
    // 读写文件都在一个具名互斥量里进行，多个程序同时打字也不会互相覆盖。

    namespace
    {
        const ULONGLONG kCompactThreshold = 256 * 1024;

        struct FileStamp
        {
            FILETIME time = {};
            ULONGLONG size = 0;
            BOOL exists = FALSE;
            bool operator==(const FileStamp &o) const
            {
                return exists == o.exists && size == o.size && CompareFileTime(&time, &o.time) == 0;
            }
        };

        FileStamp Stat(LPCWSTR path)
        {
            FileStamp s;
            WIN32_FILE_ATTRIBUTE_DATA info = {};
            if (GetFileAttributesExW(path, GetFileExInfoStandard, &info))
            {
                s.exists = TRUE;
                s.time = info.ftLastWriteTime;
                s.size = (static_cast<ULONGLONG>(info.nFileSizeHigh) << 32) | info.nFileSizeLow;
            }
            return s;
        }

        class CrossProcessLock
        {
        public:
            CrossProcessLock()
            {
                _mutex = CreateMutexW(nullptr, FALSE, L"Local\\HaifengWubi.UserFrequency");
                if (_mutex)
                {
                    DWORD r = WaitForSingleObject(_mutex, 3000);
                    _held = (r == WAIT_OBJECT_0 || r == WAIT_ABANDONED);
                }
            }
            ~CrossProcessLock()
            {
                if (_mutex)
                {
                    if (_held) ReleaseMutex(_mutex);
                    CloseHandle(_mutex);
                }
            }
            BOOL Held() const { return _held; }
        private:
            HANDLE _mutex = nullptr;
            BOOL _held = FALSE;
        };

        class FrequencyStore
        {
        public:
            explicit FrequencyStore(LPCWSTR version)
            {
                WCHAR name[32];
                _snwprintf_s(name, ARRAYSIZE(name), _TRUNCATE, L"freq%s.txt", version);
                UserDataFile(name, _snapshotPath, ARRAYSIZE(_snapshotPath), FALSE);
                _snwprintf_s(name, ARRAYSIZE(name), _TRUNCATE, L"freq%s.log", version);
                UserDataFile(name, _logPath, ARRAYSIZE(_logPath), FALSE);
            }

            UINT32 Count(const std::wstring &key)
            {
                AcquireSRWLockExclusive(&_lock);
                ULONGLONG now = GetTickCount64();
                if (!_loaded || now - _checkedAt >= 2000)
                {
                    CrossProcessLock guard;
                    if (guard.Held())
                    {
                        Sync();
                    }
                    _checkedAt = now;
                }
                auto it = _counts.find(key);
                UINT32 n = it == _counts.end() ? 0 : it->second;
                ReleaseSRWLockExclusive(&_lock);
                return n;
            }

            void Record(const std::wstring &key)
            {
                if (!_logPath[0])
                {
                    return;
                }
                AcquireSRWLockExclusive(&_lock);
                {
                    CrossProcessLock guard;
                    if (guard.Held())
                    {
                        Sync();
                        WCHAR dir[MAX_PATH];
                        UserDataFile(L"", dir, ARRAYSIZE(dir), TRUE);   // 确保目录存在
                        std::string line = WideToUtf8(key.data(), key.size());
                        line.push_back('\n');
                        HANDLE file = CreateFileW(_logPath, FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                                                  nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
                        if (file != INVALID_HANDLE_VALUE)
                        {
                            DWORD written = 0;
                            WriteFile(file, line.data(), static_cast<DWORD>(line.size()), &written, nullptr);
                            CloseHandle(file);
                        }
                        Sync();
                        if (_logOffset >= kCompactThreshold)
                        {
                            Compact();
                        }
                    }
                    else
                    {
                        _counts[key]++;   // 拿不到锁时只记在本进程里
                    }
                }
                _checkedAt = GetTickCount64();
                ReleaseSRWLockExclusive(&_lock);
            }

        private:
            // 调用方持有 _lock 和跨进程锁。
            void Sync()
            {
                FileStamp snap = Stat(_snapshotPath);
                FileStamp log = Stat(_logPath);
                ULONGLONG logSize = log.exists ? log.size : 0;
                if (!_loaded || !(snap == _snapshotStamp) || logSize < _logOffset)
                {
                    _counts.clear();
                    LoadSnapshot();
                    _snapshotStamp = snap;
                    _logOffset = 0;
                    _loaded = TRUE;
                }
                if (logSize > _logOffset)
                {
                    ReadLog();
                }
            }

            void LoadSnapshot()
            {
                std::string bytes;
                if (!ReadWholeFile(_snapshotPath, &bytes))
                {
                    return;
                }
                std::wstring text = Utf8ToWide(bytes.data(), bytes.size());
                size_t pos = 0;
                while (pos < text.size())
                {
                    size_t end = text.find(L'\n', pos);
                    if (end == std::wstring::npos)
                    {
                        end = text.size();
                    }
                    size_t tab2 = text.rfind(L'\t', end);
                    if (tab2 != std::wstring::npos && tab2 > pos)
                    {
                        UINT32 n = static_cast<UINT32>(wcstoul(text.c_str() + tab2 + 1, nullptr, 10));
                        if (n)
                        {
                            _counts[text.substr(pos, tab2 - pos)] = n;
                        }
                    }
                    pos = end + 1;
                }
            }

            void ReadLog()
            {
                HANDLE file = CreateFileW(_logPath, GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                                          nullptr, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
                if (file == INVALID_HANDLE_VALUE)
                {
                    return;
                }
                LARGE_INTEGER offset;
                offset.QuadPart = static_cast<LONGLONG>(_logOffset);
                std::string bytes;
                if (SetFilePointerEx(file, offset, nullptr, FILE_BEGIN))
                {
                    char buffer[16384];
                    DWORD read = 0;
                    while (ReadFile(file, buffer, sizeof(buffer), &read, nullptr) && read > 0)
                    {
                        bytes.append(buffer, read);
                    }
                }
                CloseHandle(file);
                size_t complete = bytes.rfind('\n');
                if (complete == std::string::npos)
                {
                    return;
                }
                std::wstring text = Utf8ToWide(bytes.data(), complete + 1);
                size_t pos = 0;
                while (pos < text.size())
                {
                    size_t end = text.find(L'\n', pos);
                    if (end == std::wstring::npos)
                    {
                        end = text.size();
                    }
                    if (end > pos)
                    {
                        _counts[text.substr(pos, end - pos)]++;
                    }
                    pos = end + 1;
                }
                _logOffset += complete + 1;
            }

            void Compact()
            {
                std::string out;
                out.reserve(_counts.size() * 16);
                for (const auto &kv : _counts)
                {
                    out += WideToUtf8(kv.first.data(), kv.first.size());
                    char number[16];
                    _snprintf_s(number, sizeof(number), _TRUNCATE, "\t%u\n", kv.second);
                    out += number;
                }
                WCHAR temp[MAX_PATH];
                _snwprintf_s(temp, ARRAYSIZE(temp), _TRUNCATE, L"%s.tmp", _snapshotPath);
                HANDLE file = CreateFileW(temp, GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
                if (file == INVALID_HANDLE_VALUE)
                {
                    return;
                }
                DWORD written = 0;
                BOOL ok = WriteFile(file, out.data(), static_cast<DWORD>(out.size()), &written, nullptr) && written == out.size();
                CloseHandle(file);
                if (!ok || !MoveFileExW(temp, _snapshotPath, MOVEFILE_REPLACE_EXISTING))
                {
                    DeleteFileW(temp);
                    return;
                }
                HANDLE log = CreateFileW(_logPath, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE,
                                         nullptr, TRUNCATE_EXISTING, FILE_ATTRIBUTE_NORMAL, nullptr);
                if (log != INVALID_HANDLE_VALUE)
                {
                    CloseHandle(log);
                }
                _snapshotStamp = Stat(_snapshotPath);
                _logOffset = 0;
            }

            SRWLOCK _lock = SRWLOCK_INIT;
            WCHAR _snapshotPath[MAX_PATH] = {};
            WCHAR _logPath[MAX_PATH] = {};
            std::unordered_map<std::wstring, UINT32> _counts;
            FileStamp _snapshotStamp;
            ULONGLONG _logOffset = 0;
            ULONGLONG _checkedAt = 0;
            BOOL _loaded = FALSE;
        };

        FrequencyStore &Store(LPCWSTR version)
        {
            static FrequencyStore store86(L"86");
            static FrequencyStore store98(L"98");
            return wcscmp(version, L"98") == 0 ? store98 : store86;
        }

        std::wstring FrequencyKey(const std::wstring &code, const WCHAR *word, size_t len)
        {
            std::wstring key = code;
            key.push_back(L'\t');
            for (size_t i = 0; i < len; i++)
            {
                // 键里不能有换行和 Tab（自定义短语可能带），换成空格不影响比较
                key.push_back(word[i] == L'\n' || word[i] == L'\r' || word[i] == L'\t' ? L' ' : word[i]);
            }
            return key;
        }
    }

    UINT32 FrequencyCount(_In_z_ LPCWSTR version, const std::wstring &code, _In_reads_(len) const WCHAR *word, size_t len)
    {
        return Store(version).Count(FrequencyKey(code, word, len));
    }

    void FrequencyRecord(_In_z_ LPCWSTR version, const std::wstring &code, _In_reads_(len) const WCHAR *word, size_t len)
    {
        Store(version).Record(FrequencyKey(code, word, len));
    }

    std::vector<size_t> FrequencyOrder(_In_z_ LPCWSTR version, const std::wstring &code, const std::vector<WordRef> &words)
    {
        std::vector<UINT32> counts;
        std::vector<size_t> order;
        for (size_t i = 0; i < words.size(); i++)
        {
            counts.push_back(FrequencyCount(version, code, words[i].text, words[i].length));
            order.push_back(i);
        }
        std::stable_sort(order.begin(), order.end(), [&counts](size_t a, size_t b) { return counts[a] > counts[b]; });
        return order;
    }

    BOOL LaunchSettings()
    {
        WCHAR path[MAX_PATH];
        if (!FindInstallFile(L"hfwb-settings.exe", path, ARRAYSIZE(path)))
        {
            return FALSE;
        }
        return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", path, nullptr, nullptr, SW_SHOWNORMAL)) > 32;
    }

    BOOL OpenCustomPhrases()
    {
        WCHAR path[MAX_PATH];
        if (!EnsureCustomPhrasesFile() || !CustomPhrasesPath(path, ARRAYSIZE(path)))
        {
            return FALSE;
        }
        if (reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", path, nullptr, nullptr, SW_SHOWNORMAL)) > 32)
        {
            return TRUE;
        }
        // .txt 没有关联程序时用记事本
        return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", L"notepad.exe", path, nullptr, SW_SHOWNORMAL)) > 32;
    }

    BOOL OpenHomepage()
    {
        return reinterpret_cast<INT_PTR>(ShellExecuteW(nullptr, L"open", L"https://okuc.net/haifengwubi/", nullptr, nullptr, SW_SHOWNORMAL)) > 32;
    }

    BOOL FrequencyReset()
    {
        CrossProcessLock guard;
        BOOL ok = TRUE;
        for (LPCWSTR name : { L"freq86.txt", L"freq86.log", L"freq98.txt", L"freq98.log" })
        {
            WCHAR path[MAX_PATH];
            if (UserDataFile(name, path, ARRAYSIZE(path), FALSE) && FileExists(path) && !DeleteFileW(path))
            {
                ok = FALSE;
            }
        }
        return ok;
    }
}
