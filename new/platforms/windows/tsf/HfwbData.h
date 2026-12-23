// 输入法用到的附加数据：
//   安装目录   tghz2013.txt、gbk.txt（字符集过滤）、haifengwubi.hfwa（联想词表）
//   用户目录   %APPDATA%\HaifengWubi\ 下的 custom_phrases.txt（自定义短语）、freq86.*、freq98.*（调频记录）
// 输入法 DLL 与设置程序共用。不依赖 TSF 头文件。

#pragma once

#include <windows.h>

#include <memory>
#include <string>
#include <unordered_map>
#include <vector>

namespace Hfwb
{
    // ---------------------------------------------------------------- 文件位置

    // DLL 在载入时调用一次，用来定位安装目录；设置程序不必调用（默认用 exe 所在目录）。
    void SetModule(HMODULE module);

    // 安装目录里的数据文件：先找本模块所在目录，再找上一级（x64、x86 两个子目录里的 DLL 共用上一级的数据）。
    BOOL FindInstallFile(_In_z_ LPCWSTR name, _Out_writes_(cch) WCHAR *path, DWORD cch);

    // 用户数据目录 %APPDATA%\HaifengWubi；createDir 为真时不存在就建。
    BOOL UserDataFile(_In_z_ LPCWSTR name, _Out_writes_(cch) WCHAR *path, DWORD cch, BOOL createDir);

    // ---------------------------------------------------------------- 字符集过滤

    // charset 取 HFWB_CHARSET_*。只检查汉字（中日韩统一表意文字及扩展区、兼容表意文字），其余字符放行。
    // 字集文件缺失时一律放行。
    BOOL CharsetAllows(DWORD charset, _In_reads_(len) const WCHAR *text, size_t len);

    // ---------------------------------------------------------------- 联想词表

    struct WordRef
    {
        const WCHAR *text;
        UINT32 length;
    };

    // 以 prefix 开头且比它长的词，按词频从高到低，至多 maxCount 个。只列档位不超过 maxLevel 的词
    // （1 小词库，2 中词库，3 大词库）。词串指向内存映射区，进程内一直有效。
    void LookupAssociations(_In_reads_(len) const WCHAR *prefix, size_t len, UINT maxCount, _Inout_ std::vector<WordRef> *out,
                            DWORD maxLevel = 2);

    // ---------------------------------------------------------------- 自定义短语

    struct PhraseSet
    {
        std::unordered_map<std::wstring, std::vector<std::wstring>> byCode;   // 编码（小写）→ 短语，按文件里的先后
    };

    // 当前的短语表。文件改动后自动重读（至多每两秒查一次）。返回的快照在持有期间不会变。
    std::shared_ptr<const PhraseSet> CustomPhrases();

    // 解析短语文件内容（已转成 UTF-16）：每行“编码 空白 短语”，# 开头为注释；\n、\t、\\ 转义。
    void ParseCustomPhrases(const std::wstring &text, _Out_ PhraseSet *out);

    BOOL CustomPhrasesPath(_Out_writes_(cch) WCHAR *path, DWORD cch);

    // 文件不存在时写入带说明的模板。
    BOOL EnsureCustomPhrasesFile();

    // ---------------------------------------------------------------- 调整词频

    // version 为 L"86" 或 L"98"。记录存在用户目录，多个进程同时使用时互相可见。
    UINT32 FrequencyCount(_In_z_ LPCWSTR version, const std::wstring &code, _In_reads_(len) const WCHAR *word, size_t len);
    void FrequencyRecord(_In_z_ LPCWSTR version, const std::wstring &code, _In_reads_(len) const WCHAR *word, size_t len);

    // 同码候选按上屏次数从多到少排，次数相同的保持原来的先后；返回排好以后的下标。
    // 只排传进来的候选：记录里有而码表里已经没有的词（换了新版、词库去掉的）用不上，也不会冒出来；记录原样留着。
    std::vector<size_t> FrequencyOrder(_In_z_ LPCWSTR version, const std::wstring &code, const std::vector<WordRef> &words);

    // 清除两版的调频记录。
    BOOL FrequencyReset();

    // ---------------------------------------------------------------- 打开设置、短语文件、主页

    BOOL LaunchSettings();          // 运行安装目录里的 hfwb-settings.exe
    BOOL OpenCustomPhrases();       // 用默认的文本编辑器（一般是记事本）打开短语文件，没有就先建
    BOOL OpenHomepage();

    // ---------------------------------------------------------------- 杂项

    std::wstring Utf8ToWide(const char *data, size_t len);
    std::string WideToUtf8(const WCHAR *data, size_t len);
}
