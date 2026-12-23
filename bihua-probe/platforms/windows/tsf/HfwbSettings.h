// 海峰五笔的设置项。存放在 HKCU\Software\HaifengWubi，输入法和设置程序共用这一份代码。
// 只写入用户改动过的项；没改过的项不落盘，以后调整默认值时自然生效。各项含义与 macOS 版相同。

#pragma once

#include <windows.h>

#define HFWB_REG_KEY L"Software\\HaifengWubi"

// 中英切换键
enum : DWORD { HFWB_SWITCH_SHIFT = 0, HFWB_SWITCH_CONTROL = 1, HFWB_SWITCH_NONE = 2 };
// 候选窗深浅色
enum : DWORD { HFWB_THEME_SYSTEM = 0, HFWB_THEME_LIGHT = 1, HFWB_THEME_DARK = 2 };
// 字符集
enum : DWORD { HFWB_CHARSET_ALL = 0, HFWB_CHARSET_GBK = 1, HFWB_CHARSET_TGHZ = 2 };

// 五笔方案
enum : DWORD { HFWB_SCHEME_86 = 0, HFWB_SCHEME_98 = 1 };
// 词库档位：无词库（只出单字）、小词库、中词库、大词库。存进设置的数沿用旧版（0 无词库、1 中词库即原标准词库、
// 2 大词库），小词库是新加的 3；与码表里每条的档位（0 单字，1 小词库，2 中词库，3 大词库）比较时用 HfwbLexiconLevel 换算。
enum : DWORD { HFWB_LEXICON_NONE = 0, HFWB_LEXICON_MEDIUM = 1, HFWB_LEXICON_LARGE = 2, HFWB_LEXICON_SMALL = 3 };
inline DWORD HfwbLexiconLevel(DWORD lexicon)
{
    switch (lexicon)
    {
    case HFWB_LEXICON_NONE:  return 0;
    case HFWB_LEXICON_SMALL: return 1;
    case HFWB_LEXICON_LARGE: return 3;
    default:                 return 2;
    }
}
// 联想词语列到哪一档：无词库按中词库列（与旧版相同）
inline DWORD HfwbAssocLevel(DWORD lexicon) { return lexicon == HFWB_LEXICON_NONE ? 2 : HfwbLexiconLevel(lexicon); }

struct HfwbSettings
{
    // 方案与词库
    DWORD scheme;                // 五笔方案（默认 86）
    DWORD lexicon;               // 词库档位（默认中词库）
    // 外观
    DWORD vertical;              // 候选窗垂直排列（默认水平）
    DWORD fontSize;              // 候选字号（与设备无关的像素）
    DWORD pageSize;              // 每页候选个数
    DWORD theme;                 // 深浅色
    WCHAR fontName[LF_FACESIZE]; // 候选字体，空串表示默认（微软雅黑）
    // 输入
    DWORD switchKey;             // 中英切换键
    DWORD switchCommitsCode;     // 切换时已打的编码作为字母上屏（否则清除）
    DWORD enterClears;           // 回车清除编码（否则上屏编码字母）
    DWORD halfWidthPunctuation;  // 半角标点
    DWORD semicolonQuoteSelect;  // 分号、引号选第二、三个候选
    // 五笔
    DWORD autoCommit;            // 四码唯一时自动上屏
    DWORD topCommit;             // 打第五码时把首选顶上屏
    DWORD emptyAutoClear;        // 四码空码时自动清除
    DWORD emptyBeep;             // 四码空码时提示音
    DWORD codeHints;             // 逐码提示
    DWORD wildcardZ;             // Z 键万能查询（默认开）
    DWORD charset;               // 字符集
    // 词库
    DWORD adjustFrequency;       // 调整词频
    DWORD associations;          // 联想词语
    DWORD customPhrases;         // 自定义短语
};

// 注册表值名
#define HFWB_S_SCHEME          L"Scheme"
#define HFWB_S_LEXICON         L"Lexicon"
#define HFWB_S_VERTICAL        L"CandidateVertical"
#define HFWB_S_FONTSIZE        L"CandidateFontSize"
#define HFWB_S_PAGESIZE        L"CandidatePageSize"
#define HFWB_S_THEME           L"Theme"
#define HFWB_S_FONTNAME        L"CandidateFont"
#define HFWB_S_SWITCHKEY       L"SwitchKey"
#define HFWB_S_SWITCHCOMMIT    L"SwitchCommitsCode"
#define HFWB_S_ENTERCLEARS     L"EnterClears"
#define HFWB_S_HALFPUNCT       L"HalfWidthPunctuation"
#define HFWB_S_SEMIQUOTE       L"SemicolonQuoteSelect"
#define HFWB_S_AUTOCOMMIT      L"AutoCommit"
#define HFWB_S_TOPCOMMIT       L"TopCommit"
#define HFWB_S_EMPTYCLEAR      L"EmptyAutoClear"
#define HFWB_S_EMPTYBEEP       L"EmptyBeep"
#define HFWB_S_CODEHINTS       L"CodeHints"
#define HFWB_S_WILDCARDZ       L"WildcardZ"
#define HFWB_S_CHARSET         L"Charset"
#define HFWB_S_ADJUSTFREQ      L"AdjustFrequency"
#define HFWB_S_ASSOC           L"Associations"
#define HFWB_S_PHRASES         L"CustomPhrases"

// 可选的字号与每页个数，与 macOS 版一致
extern const DWORD HfwbFontSizes[];
extern const UINT HfwbFontSizeCount;
#define HFWB_PAGESIZE_MIN 3
#define HFWB_PAGESIZE_MAX 9

void HfwbSettingsDefaults(_Out_ HfwbSettings *pSettings);

// 从注册表读取；缺少或越界的项取默认值。
void HfwbSettingsLoad(_Out_ HfwbSettings *pSettings);

// 写入单项。value 越界时返回 FALSE，不写。
BOOL HfwbSettingsSetDWORD(_In_z_ LPCWSTR name, DWORD value);
BOOL HfwbSettingsSetString(_In_z_ LPCWSTR name, _In_z_ LPCWSTR value);

// 输入法用：进程内缓存，至多每秒重读一次注册表，设置程序改动后很快生效。
void HfwbSettingsGet(_Out_ HfwbSettings *pSettings);

// 下次 HfwbSettingsGet 时立即重读。
void HfwbSettingsInvalidate();
