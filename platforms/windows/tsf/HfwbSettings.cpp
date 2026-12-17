// 海峰五笔的设置项，见 HfwbSettings.h。

#include "HfwbSettings.h"

#include <stddef.h>
#include <string.h>
#include <wchar.h>

const DWORD HfwbFontSizes[] = { 12, 13, 14, 15, 16, 18, 20, 22, 24, 28 };
const UINT HfwbFontSizeCount = ARRAYSIZE(HfwbFontSizes);

namespace
{
    struct Desc
    {
        LPCWSTR name;
        size_t offset;
        DWORD defaultValue;
        DWORD minValue;
        DWORD maxValue;
    };

#define HFWB_FIELD(f) offsetof(HfwbSettings, f)

    const Desc kDescs[] =
    {
        { HFWB_S_SCHEME,       HFWB_FIELD(scheme),               HFWB_SCHEME_86, 0, 1 },
        { HFWB_S_LEXICON,      HFWB_FIELD(lexicon),              HFWB_LEXICON_STANDARD, 0, 2 },
        { HFWB_S_VERTICAL,     HFWB_FIELD(vertical),             0,  0, 1 },
        { HFWB_S_FONTSIZE,     HFWB_FIELD(fontSize),             16, 12, 28 },
        { HFWB_S_PAGESIZE,     HFWB_FIELD(pageSize),             5,  HFWB_PAGESIZE_MIN, HFWB_PAGESIZE_MAX },
        { HFWB_S_THEME,        HFWB_FIELD(theme),                HFWB_THEME_SYSTEM, 0, 2 },
        { HFWB_S_SWITCHKEY,    HFWB_FIELD(switchKey),            HFWB_SWITCH_SHIFT, 0, 2 },
        { HFWB_S_SWITCHCOMMIT, HFWB_FIELD(switchCommitsCode),    1,  0, 1 },
        { HFWB_S_ENTERCLEARS,  HFWB_FIELD(enterClears),          0,  0, 1 },
        { HFWB_S_HALFPUNCT,    HFWB_FIELD(halfWidthPunctuation), 0,  0, 1 },
        { HFWB_S_SEMIQUOTE,    HFWB_FIELD(semicolonQuoteSelect), 0,  0, 1 },
        { HFWB_S_AUTOCOMMIT,   HFWB_FIELD(autoCommit),           1,  0, 1 },
        { HFWB_S_TOPCOMMIT,    HFWB_FIELD(topCommit),            1,  0, 1 },
        { HFWB_S_EMPTYCLEAR,   HFWB_FIELD(emptyAutoClear),       0,  0, 1 },
        { HFWB_S_EMPTYBEEP,    HFWB_FIELD(emptyBeep),            0,  0, 1 },
        { HFWB_S_CODEHINTS,    HFWB_FIELD(codeHints),            0,  0, 1 },
        { HFWB_S_WILDCARDZ,    HFWB_FIELD(wildcardZ),            1,  0, 1 },
        { HFWB_S_CHARSET,      HFWB_FIELD(charset),              HFWB_CHARSET_ALL, 0, 2 },
        { HFWB_S_ADJUSTFREQ,   HFWB_FIELD(adjustFrequency),      1,  0, 1 },   // 默认调频：常改选的候选往前排
        { HFWB_S_ASSOC,        HFWB_FIELD(associations),         0,  0, 1 },
        { HFWB_S_PHRASES,      HFWB_FIELD(customPhrases),        1,  0, 1 },
    };

#undef HFWB_FIELD

    DWORD *Field(HfwbSettings *p, const Desc &d)
    {
        return reinterpret_cast<DWORD *>(reinterpret_cast<BYTE *>(p) + d.offset);
    }

    const Desc *FindDesc(LPCWSTR name)
    {
        for (const Desc &d : kDescs)
        {
            if (_wcsicmp(d.name, name) == 0)
            {
                return &d;
            }
        }
        return nullptr;
    }

    BOOL IsAllowedFontSize(DWORD size)
    {
        for (UINT i = 0; i < HfwbFontSizeCount; i++)
        {
            if (HfwbFontSizes[i] == size)
            {
                return TRUE;
            }
        }
        return FALSE;
    }

    SRWLOCK g_lock = SRWLOCK_INIT;
    HfwbSettings g_cached;
    ULONGLONG g_loadedAt = 0;
    BOOL g_valid = FALSE;
}

void HfwbSettingsDefaults(_Out_ HfwbSettings *pSettings)
{
    ZeroMemory(pSettings, sizeof(*pSettings));
    for (const Desc &d : kDescs)
    {
        *Field(pSettings, d) = d.defaultValue;
    }
}

void HfwbSettingsLoad(_Out_ HfwbSettings *pSettings)
{
    HfwbSettingsDefaults(pSettings);
    HKEY key = nullptr;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, HFWB_REG_KEY, 0, KEY_READ, &key) != ERROR_SUCCESS)
    {
        return;
    }
    for (const Desc &d : kDescs)
    {
        DWORD value = 0;
        DWORD size = sizeof(value);
        DWORD type = 0;
        if (RegQueryValueExW(key, d.name, nullptr, &type, reinterpret_cast<BYTE *>(&value), &size) == ERROR_SUCCESS
            && type == REG_DWORD && value >= d.minValue && value <= d.maxValue)
        {
            if (d.offset == offsetof(HfwbSettings, fontSize) && !IsAllowedFontSize(value))
            {
                continue;
            }
            *Field(pSettings, d) = value;
        }
    }
    WCHAR font[LF_FACESIZE] = {};
    DWORD size = sizeof(font) - sizeof(WCHAR);
    DWORD type = 0;
    if (RegQueryValueExW(key, HFWB_S_FONTNAME, nullptr, &type, reinterpret_cast<BYTE *>(font), &size) == ERROR_SUCCESS
        && type == REG_SZ)
    {
        font[LF_FACESIZE - 1] = L'\0';
        wcsncpy_s(pSettings->fontName, font, _TRUNCATE);
    }
    RegCloseKey(key);
}

BOOL HfwbSettingsSetDWORD(_In_z_ LPCWSTR name, DWORD value)
{
    const Desc *d = FindDesc(name);
    if (!d || value < d->minValue || value > d->maxValue)
    {
        return FALSE;
    }
    if (d->offset == offsetof(HfwbSettings, fontSize) && !IsAllowedFontSize(value))
    {
        return FALSE;
    }
    HKEY key = nullptr;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, HFWB_REG_KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS)
    {
        return FALSE;
    }
    LSTATUS status = RegSetValueExW(key, name, 0, REG_DWORD, reinterpret_cast<const BYTE *>(&value), sizeof(value));
    RegCloseKey(key);
    HfwbSettingsInvalidate();
    return status == ERROR_SUCCESS;
}

BOOL HfwbSettingsSetString(_In_z_ LPCWSTR name, _In_z_ LPCWSTR value)
{
    size_t len = wcslen(value);
    if (len >= LF_FACESIZE)
    {
        return FALSE;
    }
    HKEY key = nullptr;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, HFWB_REG_KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &key, nullptr) != ERROR_SUCCESS)
    {
        return FALSE;
    }
    LSTATUS status = RegSetValueExW(key, name, 0, REG_SZ, reinterpret_cast<const BYTE *>(value),
                                    static_cast<DWORD>((len + 1) * sizeof(WCHAR)));
    RegCloseKey(key);
    HfwbSettingsInvalidate();
    return status == ERROR_SUCCESS;
}

void HfwbSettingsGet(_Out_ HfwbSettings *pSettings)
{
    ULONGLONG now = GetTickCount64();
    AcquireSRWLockShared(&g_lock);
    BOOL fresh = g_valid && now - g_loadedAt < 1000;
    if (fresh)
    {
        *pSettings = g_cached;
    }
    ReleaseSRWLockShared(&g_lock);
    if (fresh)
    {
        return;
    }

    HfwbSettings loaded;
    HfwbSettingsLoad(&loaded);
    AcquireSRWLockExclusive(&g_lock);
    g_cached = loaded;
    g_loadedAt = now;
    g_valid = TRUE;
    ReleaseSRWLockExclusive(&g_lock);
    *pSettings = loaded;
}

void HfwbSettingsInvalidate()
{
    AcquireSRWLockExclusive(&g_lock);
    g_valid = FALSE;
    ReleaseSRWLockExclusive(&g_lock);
}
