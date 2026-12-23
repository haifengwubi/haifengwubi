// THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF
// ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A
// PARTICULAR PURPOSE.
//
// Copyright (c) Microsoft Corporation. All rights reserved

#include "Private.h"
#include "HfwbSettings.h"
#include "Globals.h"
#include "SampleIME.h"
#include "CandidateListUIPresenter.h"
#include "CompositionProcessorEngine.h"
#include "KeyHandlerEditSession.h"
#include "Compartment.h"

// 0xF003, 0xF004 are the keys that the touch keyboard sends for next/previous
#define THIRDPARTY_NEXTPAGE  static_cast<WORD>(0xF003)
#define THIRDPARTY_PREVPAGE  static_cast<WORD>(0xF004)

// Because the code mostly works with VKeys, here map a WCHAR back to a VKKey for certain
// vkeys that the IME handles specially
__inline UINT VKeyFromVKPacketAndWchar(UINT vk, WCHAR wch)
{
    UINT vkRet = vk;
    if (LOWORD(vk) == VK_PACKET)
    {
        if (wch == L' ')
        {
            vkRet = VK_SPACE;
        }
        else if ((wch >= L'0') && (wch <= L'9'))
        {
            vkRet = static_cast<UINT>(wch);
        }
        else if ((wch >= L'a') && (wch <= L'z'))
        {
            vkRet = (UINT)(L'A') + ((UINT)(L'z') - static_cast<UINT>(wch));
        }
        else if ((wch >= L'A') && (wch <= L'Z'))
        {
            vkRet = static_cast<UINT>(wch);
        }
        else if (wch == THIRDPARTY_NEXTPAGE)
        {
            vkRet = VK_NEXT;
        }
        else if (wch == THIRDPARTY_PREVPAGE)
        {
            vkRet = VK_PRIOR;
        }
    }
    return vkRet;
}

static BOOL IsKeyDown(int vk)
{
    return (GetKeyState(vk) & 0x8000) ? TRUE : FALSE;
}

// 海峰五笔：这个键打的是不是写在数字键、减号、等号上面的符号（！＠＃￥％——＋ 等，要按着 Shift）
static BOOL IsUpperSymbol(UINT code, WCHAR wch)
{
    if (code >= L'0' && code <= L'9')
    {
        return wch > L' ' && wch < 0x7F && !(wch >= L'0' && wch <= L'9');
    }
    return (code == VK_OEM_MINUS && wch != L'-') || (code == VK_OEM_PLUS && wch != L'=');
}

//+---------------------------------------------------------------------------
//
// _IsKeyEaten
//
//----------------------------------------------------------------------------

BOOL CSampleIME::_IsKeyEaten(_In_ ITfContext *pContext, UINT codeIn, _Out_ UINT *pCodeOut, _Out_writes_(1) WCHAR *pwch, _Out_opt_ _KEYSTROKE_STATE *pKeyState)
{
    pContext;

    *pCodeOut = codeIn;

    BOOL isOpen = FALSE;
    CCompartment CompartmentKeyboardOpen(_pThreadMgr, _tfClientId, GUID_COMPARTMENT_KEYBOARD_OPENCLOSE);
    CompartmentKeyboardOpen._GetCompartmentBOOL(isOpen);

    BOOL isDoubleSingleByte = FALSE;
    CCompartment CompartmentDoubleSingleByte(_pThreadMgr, _tfClientId, Global::SampleIMEGuidCompartmentDoubleSingleByte);
    CompartmentDoubleSingleByte._GetCompartmentBOOL(isDoubleSingleByte);

    // 海峰五笔：中文标点与否取自设置（Ctrl+. 和语言栏菜单改的也是这一项），所有程序一致
    HfwbSettings settings;
    HfwbSettingsGet(&settings);
    BOOL isPunctuation = settings.halfWidthPunctuation ? FALSE : TRUE;

    if (pKeyState)
    {
        pKeyState->Category = CATEGORY_NONE;
        pKeyState->Function = FUNCTION_NONE;
    }
    if (pwch)
    {
        *pwch = L'\0';
    }

    // if the keyboard is disabled, we don't eat keys.
    if (_IsKeyboardDisabled())
    {
        return FALSE;
    }

    //
    // Map virtual key to character code
    //
    BOOL isTouchKeyboardSpecialKeys = FALSE;
    WCHAR wch = ConvertVKey(codeIn);
    *pCodeOut = VKeyFromVKPacketAndWchar(codeIn, wch);
    if ((wch == THIRDPARTY_NEXTPAGE) || (wch == THIRDPARTY_PREVPAGE))
    {
        // We always eat the above softkeyboard special keys
        isTouchKeyboardSpecialKeys = TRUE;
        if (pwch)
        {
            *pwch = wch;
        }
    }

    // if the keyboard is closed, we don't eat keys, with the exception of the touch keyboard specials keys
    // 海峰五笔：英文状态下所有键原样交给程序。
    if (!isOpen)
    {
        return isTouchKeyboardSpecialKeys;
    }

    if (pwch)
    {
        *pwch = wch;
    }

    //
    // Get composition engine
    //
    CCompositionProcessorEngine *pCompositionProcessorEngine;
    pCompositionProcessorEngine = _pCompositionProcessorEngine;

    // 海峰五笔：正在打编码（不算列着联想词语的时候），或者正在打英文串
    BOOL isTypingCode = _IsComposing() && (_candidateMode == CANDIDATE_NONE || _candidateMode == CANDIDATE_INCREMENTAL);
    BOOL isTypingEnglish = isTypingCode && pCompositionProcessorEngine->IsTypingEnglish();
    BOOL isPlainKey = !IsKeyDown(VK_CONTROL) && !IsKeyDown(VK_MENU);
    BOOL isCapsLock = (GetKeyState(VK_CAPITAL) & 1) ? TRUE : FALSE;

    //
    // 海峰五笔：英文串，见 _HandleEnglishInput。按着 Shift 打一个大写字母就转成英文，全角状态下和大写锁定时不转；
    // 转了以后，字母接着往下打，空格、回车整串原样上屏，方向键和翻页键不理会，别的键照常往下判断
    //
    BOOL isCapital = (wch >= L'A' && wch <= L'Z');
    if (isPlainKey && (isTypingEnglish ? (isCapital || (wch >= L'a' && wch <= L'z'))
                                       : (isCapital && !isDoubleSingleByte && !isCapsLock)))
    {
        if (pKeyState)
        {
            pKeyState->Category = CATEGORY_COMPOSING;
            pKeyState->Function = FUNCTION_ENGLISH;
        }
        return TRUE;
    }
    if (isTypingEnglish)
    {
        KEYSTROKE_FUNCTION function = FUNCTION_NONE;
        switch (codeIn)
        {
        case VK_SPACE:
        case VK_RETURN: function = FUNCTION_FINALIZE_TEXTSTORE; break;
        case VK_ESCAPE: function = FUNCTION_CANCEL; break;
        case VK_BACK:   function = FUNCTION_BACKSPACE; break;
        }
        BOOL isMoving = codeIn >= VK_PRIOR && codeIn <= VK_DOWN;    // PageUp、PageDown、End、Home 和四个方向键
        if (function != FUNCTION_NONE || isMoving)
        {
            if (pKeyState)
            {
                pKeyState->Category = isMoving ? CATEGORY_NONE : CATEGORY_COMPOSING;
                pKeyState->Function = function;
            }
            return TRUE;
        }
    }

    if (isOpen)
    {
        //
        // The candidate or phrase list handles the keys through ITfKeyEventSink.
        //
        // eat only keys that CKeyHandlerEditSession can handles.
        //
        // 海峰五笔：打编码时，数字键、减号、等号上面的符号是标点，不选候选、不翻页；打英文串时，这些键上的都不是。
        if (!(isTypingCode && IsUpperSymbol(codeIn, wch)) && !(isTypingEnglish && wch > L' ' && wch < 0x7F)
            && pCompositionProcessorEngine->IsVirtualKeyNeed(*pCodeOut, pwch, _IsComposing(), _candidateMode, _isCandidateWithWildcard, pKeyState))
        {
            return TRUE;
        }
    }

    //
    // 海峰五笔：分号、引号选第二、三个候选（设置里打开时；本页候选不够时由处理函数照常出标点）；大写锁定时仍是标点
    //
    if (settings.semicolonQuoteSelect && !isCapsLock && (wch == L';' || wch == L'\'') && _IsComposing()
        && _candidateMode == CANDIDATE_INCREMENTAL && Global::ModifiersValue == 0)
    {
        if (pKeyState)
        {
            pKeyState->Category = CATEGORY_CANDIDATE;
            pKeyState->Function = FUNCTION_SELECT_BY_NUMBER;
        }
        return TRUE;
    }

    //
    // Punctuation
    //
    if (pCompositionProcessorEngine->IsPunctuation(wch))
    {
        // 海峰五笔：打编码时按标点，先上屏首选再出标点；数字后的句号、逗号、冒号保持英文；
        // 小键盘的小数点，不管前面是什么都保持英文；大写锁定时是在打英文，标点都保持英文。
        BOOL isAfterDigit = !_IsComposing() && _digitMemory.AfterDigit() && (wch == L'.' || wch == L',' || wch == L':');
        BOOL isKeptAscii = isAfterDigit || codeIn == VK_DECIMAL || isCapsLock;
        if ((_candidateMode == CANDIDATE_NONE || _candidateMode == CANDIDATE_INCREMENTAL || _candidateMode == CANDIDATE_WITH_NEXT_COMPOSITION)
            && isPunctuation && !isKeptAscii)
        {
            if (pKeyState)
            {
                pKeyState->Category = CATEGORY_COMPOSING;
                pKeyState->Function = FUNCTION_PUNCTUATION;
            }
            return TRUE;
        }
    }

    //
    // 海峰五笔：打编码时按了别的字符——没有中文形式的符号、大写锁定时的字母和标点，或者标点设成了半角：了结打着的编码，
    // 再原样出这个字符。打编码时数字键走到这里，是本页没有那么多候选，不理会；打英文串时照样出。
    //
    if (isTypingCode && wch > L' ' && wch < 0x7F && isPlainKey)
    {
        BOOL isIgnored = (wch >= L'0' && wch <= L'9') && !isTypingEnglish;
        if (pKeyState)
        {
            pKeyState->Category = isIgnored ? CATEGORY_NONE : CATEGORY_COMPOSING;
            pKeyState->Function = isIgnored ? FUNCTION_NONE : FUNCTION_ASCII;
        }
        return TRUE;
    }

    //
    // Double/Single byte
    //
    if (isDoubleSingleByte && pCompositionProcessorEngine->IsDoubleSingleByte(wch))
    {
        if (_candidateMode == CANDIDATE_NONE)
        {
            if (pKeyState)
            {
                pKeyState->Category = CATEGORY_COMPOSING;
                pKeyState->Function = FUNCTION_DOUBLE_SINGLE_BYTE;
            }
            return TRUE;
        }
    }

    return isTouchKeyboardSpecialKeys;
}

//+---------------------------------------------------------------------------
//
// _NoteTypedKey
//
// 海峰五笔：判断完一个按下的键收不收以后，记下它打出去的是不是数字。收了、又原样出这个字符的，也算。
//----------------------------------------------------------------------------

void CSampleIME::_NoteTypedKey(UINT code, WCHAR wch, BOOL isEaten)
{
    switch (code)
    {
    case VK_SHIFT: case VK_LSHIFT: case VK_RSHIFT:
    case VK_CONTROL: case VK_LCONTROL: case VK_RCONTROL:
    case VK_MENU: case VK_LMENU: case VK_RMENU:
    case VK_LWIN: case VK_RWIN:
    case VK_CAPITAL: case VK_NUMLOCK: case VK_SCROLL:
        return;     // 不打出字
    }

    BOOL isDigit = FALSE;
    if (wch != L'\0')
    {
        isDigit = (wch >= L'0' && wch <= L'9');
    }
    else if (!IsKeyDown(VK_CONTROL) && !IsKeyDown(VK_MENU))
    {
        // 英文状态下没有取字符，按键位认
        isDigit = (code >= VK_NUMPAD0 && code <= VK_NUMPAD9) || (code >= L'0' && code <= L'9' && !IsKeyDown(VK_SHIFT));
    }
    _digitMemory.Typed(isDigit && !isEaten);
}

//+---------------------------------------------------------------------------
//
// ConvertVKey
//
//----------------------------------------------------------------------------

WCHAR CSampleIME::ConvertVKey(UINT code)
{
    //
    // Map virtual key to scan code
    //
    UINT scanCode = 0;
    scanCode = MapVirtualKey(code, 0);

    //
    // Keyboard state
    //
    BYTE abKbdState[256] = {'\0'};
    if (!GetKeyboardState(abKbdState))
    {
        return 0;
    }

    //
    // Map virtual key to character code
    //
    WCHAR wch = '\0';
    if (ToUnicode(code, scanCode, abKbdState, &wch, 1, 0) == 1)
    {
        return wch;
    }

    return 0;
}

//+---------------------------------------------------------------------------
//
// _IsKeyboardDisabled
//
//----------------------------------------------------------------------------

BOOL CSampleIME::_IsKeyboardDisabled()
{
    ITfDocumentMgr* pDocMgrFocus = nullptr;
    ITfContext* pContext = nullptr;
    BOOL isDisabled = FALSE;

    if ((_pThreadMgr->GetFocus(&pDocMgrFocus) != S_OK) ||
        (pDocMgrFocus == nullptr))
    {
        // if there is no focus document manager object, the keyboard 
        // is disabled.
        isDisabled = TRUE;
    }
    else if ((pDocMgrFocus->GetTop(&pContext) != S_OK) ||
        (pContext == nullptr))
    {
        // if there is no context object, the keyboard is disabled.
        isDisabled = TRUE;
    }
    else
    {
        CCompartment CompartmentKeyboardDisabled(_pThreadMgr, _tfClientId, GUID_COMPARTMENT_KEYBOARD_DISABLED);
        CompartmentKeyboardDisabled._GetCompartmentBOOL(isDisabled);

        CCompartment CompartmentEmptyContext(_pThreadMgr, _tfClientId, GUID_COMPARTMENT_EMPTYCONTEXT);
        CompartmentEmptyContext._GetCompartmentBOOL(isDisabled);
    }

    if (pContext)
    {
        pContext->Release();
    }

    if (pDocMgrFocus)
    {
        pDocMgrFocus->Release();
    }

    return isDisabled;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnSetFocus
//
// Called by the system whenever this service gets the keystroke device focus.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnSetFocus(BOOL fForeground)
{
	fForeground;

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnTestKeyDown
//
// Called by the system to query this service wants a potential keystroke.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnTestKeyDown(ITfContext *pContext, WPARAM wParam, LPARAM lParam, BOOL *pIsEaten)
{
    Global::UpdateModifiers(wParam, lParam);
    _digitMemory.KeyDown(wParam, lParam, TRUE);

    _KEYSTROKE_STATE KeystrokeState;
    WCHAR wch = '\0';
    UINT code = 0;
    *pIsEaten = _IsKeyEaten(pContext, (UINT)wParam, &code, &wch, &KeystrokeState);
    // 说了不收，就不会再到 OnKeyDown，所以在这里也要记
    _NoteTypedKey((UINT)wParam, wch, *pIsEaten && KeystrokeState.Function != FUNCTION_ASCII);

    if (KeystrokeState.Category == CATEGORY_INVOKE_COMPOSITION_EDIT_SESSION)
    {
        //
        // Invoke key handler edit session
        //
        KeystrokeState.Category = CATEGORY_COMPOSING;

        _InvokeKeyHandler(pContext, code, wch, (DWORD)lParam, KeystrokeState);
    }

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnKeyDown
//
// Called by the system to offer this service a keystroke.  If *pIsEaten == TRUE
// on exit, the application will not handle the keystroke.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnKeyDown(ITfContext *pContext, WPARAM wParam, LPARAM lParam, BOOL *pIsEaten)
{
    Global::UpdateModifiers(wParam, lParam);
    _digitMemory.KeyDown(wParam, lParam, FALSE);

    _KEYSTROKE_STATE KeystrokeState;
    WCHAR wch = '\0';
    UINT code = 0;

    *pIsEaten = _IsKeyEaten(pContext, (UINT)wParam, &code, &wch, &KeystrokeState);
    _NoteTypedKey((UINT)wParam, wch, *pIsEaten && KeystrokeState.Function != FUNCTION_ASCII);

    if (*pIsEaten)
    {
        bool needInvokeKeyHandler = true;
        //
        // Invoke key handler edit session
        //
        if (code == VK_ESCAPE)
        {
            KeystrokeState.Category = CATEGORY_COMPOSING;
        }

        // Always eat THIRDPARTY_NEXTPAGE and THIRDPARTY_PREVPAGE keys, but don't always process them.
        if ((wch == THIRDPARTY_NEXTPAGE) || (wch == THIRDPARTY_PREVPAGE))
        {
            needInvokeKeyHandler = !((KeystrokeState.Category == CATEGORY_NONE) && (KeystrokeState.Function == FUNCTION_NONE));
        }

        if (needInvokeKeyHandler)
        {
            _InvokeKeyHandler(pContext, code, wch, (DWORD)lParam, KeystrokeState);
        }
    }
    else if (KeystrokeState.Category == CATEGORY_INVOKE_COMPOSITION_EDIT_SESSION)
    {
        // Invoke key handler edit session
        KeystrokeState.Category = CATEGORY_COMPOSING;
        _InvokeKeyHandler(pContext, code, wch, (DWORD)lParam, KeystrokeState);
    }

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnTestKeyUp
//
// Called by the system to query this service wants a potential keystroke.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnTestKeyUp(ITfContext *pContext, WPARAM wParam, LPARAM lParam, BOOL *pIsEaten)
{
    if (pIsEaten == nullptr)
    {
        return E_INVALIDARG;
    }

    Global::UpdateModifiers(wParam, lParam);

    WCHAR wch = '\0';
    UINT code = 0;

    *pIsEaten = _IsKeyEaten(pContext, (UINT)wParam, &code, &wch, NULL);
    _digitMemory.KeyUp(wParam);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnKeyUp
//
// Called by the system to offer this service a keystroke.  If *pIsEaten == TRUE
// on exit, the application will not handle the keystroke.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnKeyUp(ITfContext *pContext, WPARAM wParam, LPARAM lParam, BOOL *pIsEaten)
{
    Global::UpdateModifiers(wParam, lParam);

    WCHAR wch = '\0';
    UINT code = 0;

    *pIsEaten = _IsKeyEaten(pContext, (UINT)wParam, &code, &wch, NULL);
    _digitMemory.KeyUp(wParam);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// ITfKeyEventSink::OnPreservedKey
//
// Called when a hotkey (registered by us, or by the system) is typed.
//----------------------------------------------------------------------------

STDAPI CSampleIME::OnPreservedKey(ITfContext *pContext, REFGUID rguid, BOOL *pIsEaten)
{
    CCompositionProcessorEngine *pCompositionProcessorEngine;
    pCompositionProcessorEngine = _pCompositionProcessorEngine;

    // 海峰五笔：切换中英文时，已打的编码按设置作为字母上屏或清除；英文串，列着联想词语时刚选的字词，都照原样上屏
    if (pContext && _IsComposing() && pCompositionProcessorEngine->IsImeModeToggleKey(rguid))
    {
        HfwbSettings settings;
        HfwbSettingsGet(&settings);
        _KEYSTROKE_STATE keyState;
        keyState.Category = CATEGORY_COMPOSING;
        keyState.Function = (settings.switchCommitsCode || pCompositionProcessorEngine->IsTypingEnglish()
                             || _candidateMode == CANDIDATE_WITH_NEXT_COMPOSITION) ? FUNCTION_FINALIZE_TEXTSTORE : FUNCTION_CANCEL;
        _InvokeKeyHandler(pContext, 0, 0, 0, keyState);
    }

    pCompositionProcessorEngine->OnPreservedKey(rguid, pIsEaten, _GetThreadMgr(), _GetClientId());

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _InitKeyEventSink
//
// Advise a keystroke sink.
//----------------------------------------------------------------------------

BOOL CSampleIME::_InitKeyEventSink()
{
    ITfKeystrokeMgr* pKeystrokeMgr = nullptr;
    HRESULT hr = S_OK;

    if (FAILED(_pThreadMgr->QueryInterface(IID_ITfKeystrokeMgr, (void **)&pKeystrokeMgr)))
    {
        return FALSE;
    }

    hr = pKeystrokeMgr->AdviseKeyEventSink(_tfClientId, (ITfKeyEventSink *)this, TRUE);

    pKeystrokeMgr->Release();

    return (hr == S_OK);
}

//+---------------------------------------------------------------------------
//
// _UninitKeyEventSink
//
// Unadvise a keystroke sink.  Assumes we have advised one already.
//----------------------------------------------------------------------------

void CSampleIME::_UninitKeyEventSink()
{
    ITfKeystrokeMgr* pKeystrokeMgr = nullptr;

    if (FAILED(_pThreadMgr->QueryInterface(IID_ITfKeystrokeMgr, (void **)&pKeystrokeMgr)))
    {
        return;
    }

    pKeystrokeMgr->UnadviseKeyEventSink(_tfClientId);

    pKeystrokeMgr->Release();
}
