// THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF
// ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A
// PARTICULAR PURPOSE.
//
// Copyright (c) Microsoft Corporation. All rights reserved

#include "Private.h"
#include "resource.h"
#include "BaseWindow.h"
#include "define.h"
#include "SampleIMEBaseStructure.h"

namespace Global {
HINSTANCE dllInstanceHandle;

LONG dllRefCount = -1;

CRITICAL_SECTION CS;
HFONT defaultlFontHandle;				// Global font object we use everywhere

//---------------------------------------------------------------------
// SampleIME CLSID
//---------------------------------------------------------------------
// {D2291A80-84D8-4641-9AB2-BDD1472C846B}
extern const CLSID SampleIMECLSID = { 0x88a93c8c, 0x0960, 0x48a2, { 0xa4, 0xff, 0x02, 0x5e, 0xd0, 0x77, 0x58, 0xb0 } };  // {88A93C8C-0960-48A2-A4FF-025ED07758B0}

//---------------------------------------------------------------------
// Profile GUID
//---------------------------------------------------------------------
// {83955C0E-2C09-47a5-BCF3-F2B98E11EE8B}
extern const GUID SampleIMEGuidProfile = { 0xe7dc6532, 0x96bd, 0x46b8, { 0xa0, 0xa0, 0x56, 0xa2, 0x8f, 0x16, 0xff, 0x39 } };  // {E7DC6532-96BD-46B8-A0A0-56A28F16FF39}

// 海峰五笔98 的键盘配置
// 早期测试版单独的“海峰五笔98”键盘配置，现已与 86 合并；只在注册、安装时用来注销旧配置
extern const GUID SampleIMEGuidProfile98 = { 0x4dcca463, 0x21ae, 0x4caf, { 0x92, 0x5a, 0x31, 0x80, 0x31, 0x40, 0xcd, 0x24 } };  // {4DCCA463-21AE-4CAF-925A-31803140CD24}

//---------------------------------------------------------------------
// PreserveKey GUID
//---------------------------------------------------------------------
// {4B62B54B-F828-43B5-9095-A96DF9CBDF38}
extern const GUID SampleIMEGuidImeModePreserveKey = { 0xe758e685, 0xa3f5, 0x4cd3, { 0x88, 0x22, 0xbc, 0x6d, 0xfc, 0x13, 0x73, 0xa7 } };  // {E758E685-A3F5-4CD3-8822-BC6DFC1373A7}

// 海峰五笔：单按 Ctrl 切换中英文
extern const GUID SampleIMEGuidImeModeCtrlPreserveKey = { 0xe473651f, 0x55d7, 0x4b0f, { 0xac, 0xdc, 0x2b, 0x3d, 0x4f, 0x03, 0x82, 0x7a } };  // {E473651F-55D7-4B0F-ACDC-2B3D4F03827A}

// {5A08D6C4-4563-4E46-8DDB-65E75C4E73A3}
extern const GUID SampleIMEGuidDoubleSingleBytePreserveKey = { 0x623a660e, 0x6649, 0x4df0, { 0xb2, 0x57, 0x66, 0xf9, 0x53, 0x37, 0xa5, 0xc2 } };  // {623A660E-6649-4DF0-B257-66F95337A5C2}

// {175F062E-B961-4AED-A3DF-59F78A02862D}
extern const GUID SampleIMEGuidPunctuationPreserveKey = { 0xdec1407a, 0xb155, 0x4e9d, { 0xa9, 0x70, 0xa8, 0xa3, 0xab, 0xa2, 0x41, 0x55 } };  // {DEC1407A-B155-4E9D-A970-A8A3ABA24155}

//---------------------------------------------------------------------
// Compartments
//---------------------------------------------------------------------
// {101011C5-CF72-4F0C-A515-153019593F10}
extern const GUID SampleIMEGuidCompartmentDoubleSingleByte = { 0x31a7f63a, 0x8587, 0x48ac, { 0xa0, 0xeb, 0xcd, 0x05, 0xca, 0x34, 0xb5, 0x32 } };  // {31A7F63A-8587-48AC-A0EB-CD05CA34B532}

// {DD321BCC-A7F8-4561-9B61-9B3508C9BA97}
extern const GUID SampleIMEGuidCompartmentPunctuation = { 0x952880d9, 0xfacb, 0x4eca, { 0xae, 0x60, 0x46, 0x78, 0x21, 0xdb, 0x72, 0x81 } };  // {952880D9-FACB-4ECA-AE60-467821DB7281}


//---------------------------------------------------------------------
// LanguageBars
//---------------------------------------------------------------------

// {89BE500C-9462-4070-9DB0-B467BB051327}
extern const GUID SampleIMEGuidLangBarIMEMode = { 0x4a64ef93, 0x245f, 0x4ff4, { 0xa7, 0x66, 0xf4, 0xc2, 0x2d, 0xa3, 0x0b, 0x17 } };  // {4A64EF93-245F-4FF4-A766-F4C22DA30B17}

// {6A11D9DE-46DB-455B-A257-2EB615746BF4}
extern const GUID SampleIMEGuidLangBarDoubleSingleByte = { 0xab9c1c01, 0x430b, 0x4d91, { 0x86, 0x4d, 0xca, 0x57, 0xa9, 0x48, 0x91, 0xd1 } };  // {AB9C1C01-430B-4D91-864D-CA57A94891D1}

// {F29C731A-A51E-49FB-8A3C-EE51752912E2}
extern const GUID SampleIMEGuidLangBarPunctuation = { 0x0c9f9ea0, 0x9aa3, 0x4bc7, { 0x8c, 0x86, 0x15, 0x25, 0x5d, 0x37, 0x49, 0xb0 } };  // {0C9F9EA0-9AA3-4BC7-8C86-15255D3749B0}

// {4C802E2C-8140-4436-A5E5-F7C544EBC9CD}
extern const GUID SampleIMEGuidDisplayAttributeInput = { 0x59b52e95, 0x91d5, 0x47fe, { 0xa5, 0x67, 0x9c, 0x47, 0xea, 0x4c, 0x13, 0xed } };  // {59B52E95-91D5-47FE-A567-9C47EA4C13ED}

// {9A1CC683-F2A7-4701-9C6E-2DA69A5CD474}
extern const GUID SampleIMEGuidDisplayAttributeConverted = { 0x7f4ba50f, 0x5b1e, 0x4d31, { 0xb5, 0x6d, 0x66, 0x9c, 0x9d, 0x64, 0x9f, 0x64 } };  // {7F4BA50F-5B1E-4D31-B56D-669C9D649F64}


//---------------------------------------------------------------------
// UI element
//---------------------------------------------------------------------

// {84B0749F-8DE7-4732-907A-3BCB150A01A8}
extern const GUID SampleIMEGuidCandUIElement = { 0x7e482647, 0x9437, 0x4d93, { 0xb7, 0x08, 0xcc, 0x05, 0xce, 0x70, 0x02, 0x6d } };  // {7E482647-9437-4D93-B708-CC05CE70026D}

//---------------------------------------------------------------------
// Unicode byte order mark
//---------------------------------------------------------------------
extern const WCHAR UnicodeByteOrderMark = 0xFEFF;

//---------------------------------------------------------------------
// dictionary table delimiter
//---------------------------------------------------------------------
extern const WCHAR KeywordDelimiter = L'=';
extern const WCHAR StringDelimiter  = L'\"';

//---------------------------------------------------------------------
// defined item in setting file table [PreservedKey] section
//---------------------------------------------------------------------
extern const WCHAR ImeModeDescription[] = L"中英文切换（Shift）";
extern const int ImeModeOnIcoIndex = IME_MODE_ON_ICON_INDEX;
extern const int ImeModeOffIcoIndex = IME_MODE_OFF_ICON_INDEX;

extern const WCHAR DoubleSingleByteDescription[] = L"全角/半角（Shift+空格）";
extern const int DoubleSingleByteOnIcoIndex = IME_DOUBLE_ON_INDEX;
extern const int DoubleSingleByteOffIcoIndex = IME_DOUBLE_OFF_INDEX;

extern const WCHAR PunctuationDescription[] = L"中英文标点（Ctrl+.）";
extern const int PunctuationOnIcoIndex = IME_PUNCTUATION_ON_INDEX;
extern const int PunctuationOffIcoIndex = IME_PUNCTUATION_OFF_INDEX;

//---------------------------------------------------------------------
// defined item in setting file table [LanguageBar] section
//---------------------------------------------------------------------
extern const WCHAR LangbarImeModeDescription[] = L"输入模式";
extern const WCHAR LangbarDoubleSingleByteDescription[] = L"全半角";
extern const WCHAR LangbarPunctuationDescription[] = L"标点";

//---------------------------------------------------------------------
// windows class / titile / atom
//---------------------------------------------------------------------
extern const WCHAR CandidateClassName[] = L"HaifengWubi.CandidateWindow";
ATOM AtomCandidateWindow;

BOOL RegisterWindowClass()
{
    // 海峰五笔：候选窗带系统阴影（CS_DROPSHADOW），背景全部自己画。
    // DLL 卸载后系统不会注销它注册的窗口类，同一进程再次载入时先注销旧的再注册。
    if (CBaseWindow::_InitWindowClass(CandidateClassName, &AtomCandidateWindow, CS_DROPSHADOW))
    {
        return TRUE;
    }
    if (GetLastError() == ERROR_CLASS_ALREADY_EXISTS)
    {
        UnregisterClass(CandidateClassName, dllInstanceHandle);
        return CBaseWindow::_InitWindowClass(CandidateClassName, &AtomCandidateWindow, CS_DROPSHADOW);
    }
    return FALSE;
}

void UnregisterWindowClass()
{
    if (AtomCandidateWindow)
    {
        UnregisterClass(CandidateClassName, dllInstanceHandle);
        AtomCandidateWindow = 0;
    }
}

//---------------------------------------------------------------------
// defined full width characters for Double/Single byte conversion
//---------------------------------------------------------------------
extern const WCHAR FullWidthCharTable[] = {
    //         !       "       #       $       %       &       '       (    )       *       +       ,       -       .       /
    0x3000, 0xFF01, 0xFF02, 0xFF03, 0xFF04, 0xFF05, 0xFF06, 0xFF07, 0xFF08, 0xFF09, 0xFF0A, 0xFF0B, 0xFF0C, 0xFF0D, 0xFF0E, 0xFF0F,
    // 0       1       2       3       4       5       6       7       8       9       :       ;       <       =       >       ?
    0xFF10, 0xFF11, 0xFF12, 0xFF13, 0xFF14, 0xFF15, 0xFF16, 0xFF17, 0xFF18, 0xFF19, 0xFF1A, 0xFF1B, 0xFF1C, 0xFF1D, 0xFF1E, 0xFF1F,
    // @       A       B       C       D       E       F       G       H       I       J       K       L       M       N       0
    0xFF20, 0xFF21, 0xFF22, 0xFF23, 0xFF24, 0xFF25, 0xFF26, 0xFF27, 0xFF28, 0xFF29, 0xFF2A, 0xFF2B, 0xFF2C, 0xFF2D, 0xFF2E, 0xFF2F,
    // P       Q       R       S       T       U       V       W       X       Y       Z       [       \       ]       ^       _
    0xFF30, 0xFF31, 0xFF32, 0xFF33, 0xFF34, 0xFF35, 0xFF36, 0xFF37, 0xFF38, 0xFF39, 0xFF3A, 0xFF3B, 0xFF3C, 0xFF3D, 0xFF3E, 0xFF3F,
    // '       a       b       c       d       e       f       g       h       i       j       k       l       m       n       o       
    0xFF40, 0xFF41, 0xFF42, 0xFF43, 0xFF44, 0xFF45, 0xFF46, 0xFF47, 0xFF48, 0xFF49, 0xFF4A, 0xFF4B, 0xFF4C, 0xFF4D, 0xFF4E, 0xFF4F,
    // p       q       r       s       t       u       v       w       x       y       z       {       |       }       ~
    0xFF50, 0xFF51, 0xFF52, 0xFF53, 0xFF54, 0xFF55, 0xFF56, 0xFF57, 0xFF58, 0xFF59, 0xFF5A, 0xFF5B, 0xFF5C, 0xFF5D, 0xFF5E
};

//---------------------------------------------------------------------
// defined punctuation characters
//---------------------------------------------------------------------
// 海峰五笔：中文标点。“^”“_”在上屏时各输出两个（……、——）。
extern const struct _PUNCTUATION PunctuationTable[18] = {
    {L'!',  0xFF01},    // ！
    {L'$',  0xFFE5},    // ￥
    {L'(',  0xFF08},    // （
    {L')',  0xFF09},    // ）
    {L',',  0xFF0C},    // ，
    {L'.',  0x3002},    // 。
    {L':',  0xFF1A},    // ：
    {L';',  0xFF1B},    // ；
    {L'?',  0xFF1F},    // ？
    {L'[',  0x3010},    // 【
    {L'\\', 0x3001},    // 、
    {L']',  0x3011},    // 】
    {L'^',  0x2026},    // ……
    {L'_',  0x2014},    // ——
    {L'`',  0x00B7},    // ·
    {L'{',  0x300C},    // 「
    {L'}',  0x300D},    // 」
    {L'~',  0xFF5E}     // ～
};

//+---------------------------------------------------------------------------
//
// CheckModifiers
//
//----------------------------------------------------------------------------

#define TF_MOD_ALLALT     (TF_MOD_RALT | TF_MOD_LALT | TF_MOD_ALT)
#define TF_MOD_ALLCONTROL (TF_MOD_RCONTROL | TF_MOD_LCONTROL | TF_MOD_CONTROL)
#define TF_MOD_ALLSHIFT   (TF_MOD_RSHIFT | TF_MOD_LSHIFT | TF_MOD_SHIFT)
#define TF_MOD_RLALT      (TF_MOD_RALT | TF_MOD_LALT)
#define TF_MOD_RLCONTROL  (TF_MOD_RCONTROL | TF_MOD_LCONTROL)
#define TF_MOD_RLSHIFT    (TF_MOD_RSHIFT | TF_MOD_LSHIFT)

#define CheckMod(m0, m1, mod)        \
    if (m1 & TF_MOD_ ## mod ##)      \
{ \
    if (!(m0 & TF_MOD_ ## mod ##)) \
{      \
    return FALSE;   \
}      \
} \
    else       \
{ \
    if ((m1 ^ m0) & TF_MOD_RL ## mod ##)    \
{      \
    return FALSE;   \
}      \
} \



BOOL CheckModifiers(UINT modCurrent, UINT mod)
{
    mod &= ~TF_MOD_ON_KEYUP;

    if (mod & TF_MOD_IGNORE_ALL_MODIFIER)
    {
        return TRUE;
    }

    if (modCurrent == mod)
    {
        return TRUE;
    }

    if (modCurrent && !mod)
    {
        return FALSE;
    }

    CheckMod(modCurrent, mod, ALT);
    CheckMod(modCurrent, mod, SHIFT);
    CheckMod(modCurrent, mod, CONTROL);

    return TRUE;
}

//+---------------------------------------------------------------------------
//
// UpdateModifiers
//
//    wParam - virtual-key code
//    lParam - [0-15]  Repeat count
//  [16-23] Scan code
//  [24]    Extended key
//  [25-28] Reserved
//  [29]    Context code
//  [30]    Previous key state
//  [31]    Transition state
//----------------------------------------------------------------------------

USHORT ModifiersValue = 0;
BOOL   IsShiftKeyDownOnly = FALSE;
BOOL   IsControlKeyDownOnly = FALSE;
BOOL   IsAltKeyDownOnly = FALSE;

BOOL UpdateModifiers(WPARAM wParam, LPARAM lParam)
{
    // high-order bit : key down
    // low-order bit  : toggled
    SHORT sksMenu = GetKeyState(VK_MENU);
    SHORT sksCtrl = GetKeyState(VK_CONTROL);
    SHORT sksShft = GetKeyState(VK_SHIFT);

    switch (wParam & 0xff)
    {
    case VK_MENU:
        // is VK_MENU down?
        if (sksMenu & 0x8000)
        {
            // is extended key?
            if (lParam & 0x01000000)
            {
                ModifiersValue |= (TF_MOD_RALT | TF_MOD_ALT);
            }
            else
            {
                ModifiersValue |= (TF_MOD_LALT | TF_MOD_ALT);
            }

            // is previous key state up?
            if (!(lParam & 0x40000000))
            {
                // is VK_CONTROL and VK_SHIFT up?
                if (!(sksCtrl & 0x8000) && !(sksShft & 0x8000))
                {
                    IsAltKeyDownOnly = TRUE;
                }
                else
                {
                    IsShiftKeyDownOnly = FALSE;
                    IsControlKeyDownOnly = FALSE;
                    IsAltKeyDownOnly = FALSE;
                }
            }
        }
        break;

    case VK_CONTROL:
        // is VK_CONTROL down?
        if (sksCtrl & 0x8000)    
        {
            // is extended key?
            if (lParam & 0x01000000)
            {
                ModifiersValue |= (TF_MOD_RCONTROL | TF_MOD_CONTROL);
            }
            else
            {
                ModifiersValue |= (TF_MOD_LCONTROL | TF_MOD_CONTROL);
            }

            // is previous key state up?
            if (!(lParam & 0x40000000))
            {
                // is VK_SHIFT and VK_MENU up?
                if (!(sksShft & 0x8000) && !(sksMenu & 0x8000))
                {
                    IsControlKeyDownOnly = TRUE;
                }
                else
                {
                    IsShiftKeyDownOnly = FALSE;
                    IsControlKeyDownOnly = FALSE;
                    IsAltKeyDownOnly = FALSE;
                }
            }
        }
        break;

    case VK_SHIFT:
        // is VK_SHIFT down?
        if (sksShft & 0x8000)    
        {
            // is scan code 0x36(right shift)?
            if (((lParam >> 16) & 0x00ff) == 0x36)
            {
                ModifiersValue |= (TF_MOD_RSHIFT | TF_MOD_SHIFT);
            }
            else
            {
                ModifiersValue |= (TF_MOD_LSHIFT | TF_MOD_SHIFT);
            }

            // is previous key state up?
            if (!(lParam & 0x40000000))
            {
                // is VK_MENU and VK_CONTROL up?
                if (!(sksMenu & 0x8000) && !(sksCtrl & 0x8000))
                {
                    IsShiftKeyDownOnly = TRUE;
                }
                else
                {
                    IsShiftKeyDownOnly = FALSE;
                    IsControlKeyDownOnly = FALSE;
                    IsAltKeyDownOnly = FALSE;
                }
            }
        }
        break;

    default:
        IsShiftKeyDownOnly = FALSE;
        IsControlKeyDownOnly = FALSE;
        IsAltKeyDownOnly = FALSE;
        break;
    }

    if (!(sksMenu & 0x8000))
    {
        ModifiersValue &= ~TF_MOD_ALLALT;
    }
    if (!(sksCtrl & 0x8000))
    {
        ModifiersValue &= ~TF_MOD_ALLCONTROL;
    }
    if (!(sksShft & 0x8000))
    {
        ModifiersValue &= ~TF_MOD_ALLSHIFT;
    }

    return TRUE;
}

//---------------------------------------------------------------------
// override CompareElements
//---------------------------------------------------------------------
BOOL CompareElements(LCID locale, const CStringRange* pElement1, const CStringRange* pElement2)
{
    return (CStringRange::Compare(locale, (CStringRange*)pElement1, (CStringRange*)pElement2) == CSTR_EQUAL) ? TRUE : FALSE;
}
}