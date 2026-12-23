// THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF
// ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A
// PARTICULAR PURPOSE.
//
// Copyright (c) Microsoft Corporation. All rights reserved

#include "Private.h"
#include "HfwbSettings.h"
#include "Globals.h"
#include "EditSession.h"
#include "SampleIME.h"
#include "CandidateListUIPresenter.h"
#include "CompositionProcessorEngine.h"
#include "Compartment.h"

//////////////////////////////////////////////////////////////////////
//
// CSampleIME class
//
//////////////////////////////////////////////////////////////////////

//+---------------------------------------------------------------------------
//
// _IsRangeCovered
//
// Returns TRUE if pRangeTest is entirely contained within pRangeCover.
//
//----------------------------------------------------------------------------

BOOL CSampleIME::_IsRangeCovered(TfEditCookie ec, _In_ ITfRange *pRangeTest, _In_ ITfRange *pRangeCover)
{
    LONG lResult = 0;;

    if (FAILED(pRangeCover->CompareStart(ec, pRangeTest, TF_ANCHOR_START, &lResult)) 
        || (lResult > 0))
    {
        return FALSE;
    }

    if (FAILED(pRangeCover->CompareEnd(ec, pRangeTest, TF_ANCHOR_END, &lResult)) 
        || (lResult < 0))
    {
        return FALSE;
    }

    return TRUE;
}

//+---------------------------------------------------------------------------
//
// _DeleteCandidateList
//
//----------------------------------------------------------------------------

VOID CSampleIME::_DeleteCandidateList(BOOL isForce, _In_opt_ ITfContext *pContext)
{
    isForce;pContext;

    CCompositionProcessorEngine* pCompositionProcessorEngine = nullptr;
    pCompositionProcessorEngine = _pCompositionProcessorEngine;
    pCompositionProcessorEngine->PurgeVirtualKey();

    if (_pCandidateListUIPresenter)
    {
        _pCandidateListUIPresenter->_EndCandidateList();

        _candidateMode = CANDIDATE_NONE;
        _isCandidateWithWildcard = FALSE;
    }
}

//+---------------------------------------------------------------------------
//
// _HandleComplete
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleComplete(TfEditCookie ec, _In_ ITfContext *pContext)
{
    _DeleteCandidateList(FALSE, pContext);

    // just terminate the composition
    _TerminateComposition(ec, pContext);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCancel
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCancel(TfEditCookie ec, _In_ ITfContext *pContext)
{
    _RemoveDummyCompositionForComposing(ec, _pComposition);

    _DeleteCandidateList(FALSE, pContext);

    _TerminateComposition(ec, pContext);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionInput
//
// If the keystroke happens within a composition, eat the key and return S_OK.
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionInput(TfEditCookie ec, _In_ ITfContext *pContext, WCHAR wch)
{
    ITfRange* pRangeComposition = nullptr;
    TF_SELECTION tfSelection;
    ULONG fetched = 0;
    BOOL isCovered = TRUE;

    CCompositionProcessorEngine* pCompositionProcessorEngine = nullptr;
    pCompositionProcessorEngine = _pCompositionProcessorEngine;

    HfwbSettings settings;
    HfwbSettingsGet(&settings);

    // 海峰五笔：开始新的编码前核对设置里选的是 86 还是 98，码表不对就换。
    if (!_IsComposing())
    {
        _AddTextProcessorEngine(Global::SampleIMEGuidProfile);
        pCompositionProcessorEngine = _pCompositionProcessorEngine;
    }

    // 海峰五笔：已打满四码时，第五码先把首选顶上屏（空码则清除），再开始新的编码；
    // 设置里关掉“第五码顶字”时，四码之后的字母不收。
    if (_IsComposing() && _candidateMode == CANDIDATE_INCREMENTAL && pCompositionProcessorEngine->GetVirtualKeyLength() >= 4 && !settings.topCommit)
    {
        return S_OK;
    }
    if (_IsComposing() && pCompositionProcessorEngine->GetVirtualKeyLength() >= 4)
    {
        const WCHAR *pwchSelected = nullptr;
        DWORD_PTR selectedLen = 0;
        if (_pCandidateListUIPresenter && _candidateMode == CANDIDATE_INCREMENTAL)
        {
            selectedLen = _pCandidateListUIPresenter->_GetSelectedCandidateString(&pwchSelected);
        }
        if (selectedLen)
        {
            _HandleCandidateFinalize(ec, pContext);
        }
        else
        {
            _HandleCancel(ec, pContext);
        }
    }

    if ((_pCandidateListUIPresenter != nullptr) && (_candidateMode != CANDIDATE_INCREMENTAL))
    {
        if (_candidateMode == CANDIDATE_WITH_NEXT_COMPOSITION && _IsComposing())
        {
            _HandleComplete(ec, pContext);   // 海峰五笔：列着联想词语时打字，刚选的字词照原样上屏
        }
        else
        {
            _HandleCompositionFinalize(ec, pContext, FALSE);
        }
    }

    // 海峰五笔：每页候选个数改了，开始新编码时换选重键范围
    if (!_IsComposing())
    {
        pCompositionProcessorEngine->RefreshCandidateListRange();
    }

    // Start the new (std::nothrow) compositon if there is no composition.
    if (!_IsComposing())
    {
        _StartComposition(pContext);
    }

    // first, test where a keystroke would go in the document if we did an insert
    if (pContext->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &tfSelection, &fetched) != S_OK || fetched != 1)
    {
        return S_FALSE;
    }

    // is the insertion point covered by a composition?
    if (SUCCEEDED(_pComposition->GetRange(&pRangeComposition)))
    {
        isCovered = _IsRangeCovered(ec, tfSelection.range, pRangeComposition);

        pRangeComposition->Release();

        if (!isCovered)
        {
            goto Exit;
        }
    }

    // Add virtual key to composition processor engine
    pCompositionProcessorEngine->AddVirtualKey(wch);

    _HandleCompositionInputWorker(pCompositionProcessorEngine, ec, pContext);

    if (pCompositionProcessorEngine->GetVirtualKeyLength() == 4)
    {
        if (_incrementalCandidateCount == 0)
        {
            // 海峰五笔：四码空码，按设置提示音、自动清除
            if (settings.emptyBeep)
            {
                MessageBeep(MB_OK);
            }
            if (settings.emptyAutoClear)
            {
                _HandleCancel(ec, pContext);
            }
        }
        else if (_incrementalCandidateCount == 1 && _pCandidateListUIPresenter && settings.autoCommit &&
                 !pCompositionProcessorEngine->IsWildcardQuery())
        {
            // 海峰五笔：四码唯一，自动上屏（打开联想词语时接着列出联想）；Z 键万能查询时不自动上屏，留着看编码
            _HandleCandidateWorker(ec, pContext);
        }
    }

Exit:
    tfSelection.range->Release();
    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionInputWorker
//
// If the keystroke happens within a composition, eat the key and return S_OK.
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionInputWorker(_In_ CCompositionProcessorEngine *pCompositionProcessorEngine, TfEditCookie ec, _In_ ITfContext *pContext)
{
    HRESULT hr = S_OK;
    CSampleImeArray<CStringRange> readingStrings;
    BOOL isWildcardIncluded = TRUE;

    //
    // Get reading string from composition processor engine
    //
    pCompositionProcessorEngine->GetReadingStrings(&readingStrings, &isWildcardIncluded);

    for (UINT index = 0; index < readingStrings.Count(); index++)
    {
        hr = _AddComposingAndChar(ec, pContext, readingStrings.GetAt(index));
        if (FAILED(hr))
        {
            return hr;
        }
    }

    // 海峰五笔：英文串不列候选，原来列着的收起来
    if (pCompositionProcessorEngine->IsTypingEnglish())
    {
        _incrementalCandidateCount = 0;
        if (_pCandidateListUIPresenter)
        {
            _pCandidateListUIPresenter->_EndCandidateList();
        }
        _candidateMode = CANDIDATE_NONE;
        _isCandidateWithWildcard = FALSE;
        return hr;
    }

    //
    // Get candidate string from composition processor engine
    //
    CSampleImeArray<CCandidateListItem> candidateList;

    pCompositionProcessorEngine->GetCandidateList(&candidateList, TRUE, FALSE);
    _incrementalCandidateCount = candidateList.Count();

    if ((candidateList.Count()))
    {
        hr = _CreateAndStartCandidate(pCompositionProcessorEngine, ec, pContext);
        if (SUCCEEDED(hr))
        {
            _pCandidateListUIPresenter->_ClearList();
            _pCandidateListUIPresenter->_SetText(&candidateList, TRUE);
        }
    }
    else if (_pCandidateListUIPresenter && _candidateMode == CANDIDATE_INCREMENTAL)
    {
        _pCandidateListUIPresenter->_ClearList();
    }
    else if (readingStrings.Count())
    {
        // 海峰五笔：候选窗还没有出来或者已经收起的，也开一个空的（空的不显示），往后的按键才照打编码的办法处理
        hr = _CreateAndStartCandidate(pCompositionProcessorEngine, ec, pContext);
        if (SUCCEEDED(hr))
        {
            _pCandidateListUIPresenter->_ClearList();
        }
    }
    return hr;
}
//+---------------------------------------------------------------------------
//
// _CreateAndStartCandidate
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_CreateAndStartCandidate(_In_ CCompositionProcessorEngine *pCompositionProcessorEngine, TfEditCookie ec, _In_ ITfContext *pContext)
{
    HRESULT hr = S_OK;

    if (((_candidateMode == CANDIDATE_PHRASE) && (_pCandidateListUIPresenter))
        || ((_candidateMode == CANDIDATE_NONE) && (_pCandidateListUIPresenter)))
    {
        // Recreate candidate list
        _pCandidateListUIPresenter->_EndCandidateList();
        delete _pCandidateListUIPresenter;
        _pCandidateListUIPresenter = nullptr;

        _candidateMode = CANDIDATE_NONE;
        _isCandidateWithWildcard = FALSE;
    }

    if (_pCandidateListUIPresenter == nullptr)
    {
        _pCandidateListUIPresenter = new (std::nothrow) CCandidateListUIPresenter(this, Global::AtomCandidateWindow,
            CATEGORY_CANDIDATE,
            pCompositionProcessorEngine->GetCandidateListIndexRange(),
            FALSE);
        if (!_pCandidateListUIPresenter)
        {
            return E_OUTOFMEMORY;
        }

        _candidateMode = CANDIDATE_INCREMENTAL;
        _isCandidateWithWildcard = FALSE;

        // we don't cache the document manager object. So get it from pContext.
        ITfDocumentMgr* pDocumentMgr = nullptr;
        if (SUCCEEDED(pContext->GetDocumentMgr(&pDocumentMgr)))
        {
            // get the composition range.
            ITfRange* pRange = nullptr;
            if (SUCCEEDED(_pComposition->GetRange(&pRange)))
            {
                hr = _pCandidateListUIPresenter->_StartCandidateList(_tfClientId, pDocumentMgr, pContext, ec, pRange, pCompositionProcessorEngine->GetCandidateWindowWidth());
                pRange->Release();
            }
            pDocumentMgr->Release();
        }
    }

    return hr;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionFinalize
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionFinalize(TfEditCookie ec, _In_ ITfContext *pContext, BOOL isCandidateList)
{
    HRESULT hr = S_OK;

    if (isCandidateList && _pCandidateListUIPresenter)
    {
        // Finalize selected candidate string from CCandidateListUIPresenter
        DWORD_PTR candidateLen = 0;
        const WCHAR *pCandidateString = nullptr;

        candidateLen = _pCandidateListUIPresenter->_GetSelectedCandidateString(&pCandidateString);

        CStringRange candidateString;
        candidateString.Set(pCandidateString, candidateLen);

        if (candidateLen)
        {
            // Finalize character
            hr = _AddCharAndFinalize(ec, pContext, &candidateString);
            if (FAILED(hr))
            {
                return hr;
            }
        }
    }
    else
    {
        // Finalize current text store strings
        if (_IsComposing())
        {
            ULONG fetched = 0;
            TF_SELECTION tfSelection;

            if (FAILED(pContext->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &tfSelection, &fetched)) || fetched != 1)
            {
                return S_FALSE;
            }

            ITfRange* pRangeComposition = nullptr;
            if (SUCCEEDED(_pComposition->GetRange(&pRangeComposition)))
            {
                if (_IsRangeCovered(ec, tfSelection.range, pRangeComposition))
                {
                    _EndComposition(pContext);
                }

                pRangeComposition->Release();
            }

            tfSelection.range->Release();
        }
    }

    _HandleCancel(ec, pContext);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionConvert
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionConvert(TfEditCookie ec, _In_ ITfContext *pContext, BOOL isWildcardSearch)
{
    // 海峰五笔：空格直接上屏首选；没有候选（空码）就清除编码。
    CSampleImeArray<CCandidateListItem> candidateList;
    _pCompositionProcessorEngine->GetCandidateList(&candidateList, FALSE, isWildcardSearch);

    if (candidateList.Count() == 0)
    {
        return _HandleCancel(ec, pContext);
    }

    CStringRange candidateString;
    candidateString.Set(candidateList.GetAt(0)->_ItemString);
    HRESULT hr = _AddComposingAndChar(ec, pContext, &candidateString);
    _HandleComplete(ec, pContext);
    return hr;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionBackspace
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionBackspace(TfEditCookie ec, _In_ ITfContext *pContext)
{
    ITfRange* pRangeComposition = nullptr;
    TF_SELECTION tfSelection;
    ULONG fetched = 0;
    BOOL isCovered = TRUE;

    // Start the new (std::nothrow) compositon if there is no composition.
    if (!_IsComposing())
    {
        return S_OK;
    }

    // first, test where a keystroke would go in the document if we did an insert
    if (FAILED(pContext->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &tfSelection, &fetched)) || fetched != 1)
    {
        return S_FALSE;
    }

    // is the insertion point covered by a composition?
    if (SUCCEEDED(_pComposition->GetRange(&pRangeComposition)))
    {
        isCovered = _IsRangeCovered(ec, tfSelection.range, pRangeComposition);

        pRangeComposition->Release();

        if (!isCovered)
        {
            goto Exit;
        }
    }

    //
    // Add virtual key to composition processor engine
    //
    CCompositionProcessorEngine* pCompositionProcessorEngine = nullptr;
    pCompositionProcessorEngine = _pCompositionProcessorEngine;

    DWORD_PTR vKeyLen = pCompositionProcessorEngine->GetVirtualKeyLength();

    if (vKeyLen)
    {
        pCompositionProcessorEngine->RemoveVirtualKey(vKeyLen - 1);

        if (pCompositionProcessorEngine->GetVirtualKeyLength())
        {
            _HandleCompositionInputWorker(pCompositionProcessorEngine, ec, pContext);
        }
        else
        {
            _HandleCancel(ec, pContext);
        }
    }

Exit:
    tfSelection.range->Release();
    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionArrowKey
//
// Update the selection within a composition.
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionArrowKey(TfEditCookie ec, _In_ ITfContext *pContext, KEYSTROKE_FUNCTION keyFunction)
{
    ITfRange* pRangeComposition = nullptr;
    TF_SELECTION tfSelection;
    ULONG fetched = 0;

    // get the selection
    if (FAILED(pContext->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &tfSelection, &fetched))
        || fetched != 1)
    {
        // no selection, eat the keystroke
        return S_OK;
    }

    // get the composition range
    if (FAILED(_pComposition->GetRange(&pRangeComposition)))
    {
        goto Exit;
    }

    // For incremental candidate list
    if (_pCandidateListUIPresenter)
    {
        _pCandidateListUIPresenter->AdviseUIChangedByArrowKey(keyFunction);
    }

    pContext->SetSelection(ec, 1, &tfSelection);

    pRangeComposition->Release();

Exit:
    tfSelection.range->Release();
    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionPunctuation
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionPunctuation(TfEditCookie ec, _In_ ITfContext *pContext, WCHAR wch, BOOL isKeptAscii)
{
    // 海峰五笔：正在打编码时，先上屏首选（空码则清除编码），结束输入状态，再出标点；按字母另有办法，见下。
    // isKeptAscii 为真时不换成中文标点，原样出这个字符（全角状态下出全角的）。
    // 正在打英文串，或者列着联想词语，都照原样上屏。
    if (_IsComposing() && (_candidateMode == CANDIDATE_WITH_NEXT_COMPOSITION || _pCompositionProcessorEngine->IsTypingEnglish()))
    {
        _HandleComplete(ec, pContext);
    }
    else if (_IsComposing())
    {
        const WCHAR *pwchSelected = nullptr;
        DWORD_PTR selectedLen = 0;
        if (_pCandidateListUIPresenter && _candidateMode != CANDIDATE_NONE)
        {
            selectedLen = _pCandidateListUIPresenter->_GetSelectedCandidateString(&pwchSelected);
        }

        // 按的是英文字母（大写锁定时打的；按着 Shift 打的，见 _HandleEnglishInput）：打满四码、有候选的，
        // 同第五码顶字一样，先上屏首选，如“维生素C”；不满四码或者没有候选的，编码字母原样上屏，与它连成一串，如 mRNA。
        BOOL isLetter = isKeptAscii && ((wch >= L'A' && wch <= L'Z') || (wch >= L'a' && wch <= L'z'));
        HfwbSettings settings;
        HfwbSettingsGet(&settings);
        if (isLetter && !(selectedLen && settings.topCommit && _pCompositionProcessorEngine->GetVirtualKeyLength() >= 4))
        {
            _HandleComplete(ec, pContext);
        }
        else if (selectedLen)
        {
            _HandleCandidateFinalize(ec, pContext);
        }
        else
        {
            _HandleCancel(ec, pContext);
        }
    }

    WCHAR punctuation[2] = { wch, L'\0' };
    if (!isKeptAscii)
    {
        punctuation[0] = _pCompositionProcessorEngine->GetPunctuation(wch);
    }
    else
    {
        BOOL isDoubleSingleByte = FALSE;
        CCompartment CompartmentDoubleSingleByte(_pThreadMgr, _tfClientId, Global::SampleIMEGuidCompartmentDoubleSingleByte);
        CompartmentDoubleSingleByte._GetCompartmentBOOL(isDoubleSingleByte);
        if (isDoubleSingleByte && _pCompositionProcessorEngine->IsDoubleSingleByte(wch))
        {
            punctuation[0] = Global::FullWidthCharTable[wch - 0x20];
        }
    }

    // 省略号、破折号各上屏两个（……、——）。
    DWORD_PTR punctuationLen = 1;
    if (punctuation[0] == 0x2026 || punctuation[0] == 0x2014)
    {
        punctuation[1] = punctuation[0];
        punctuationLen = 2;
    }

    CStringRange punctuationString;
    punctuationString.Set(punctuation, punctuationLen);

    HRESULT hr = _AddCharAndFinalize(ec, pContext, &punctuationString);
    if (FAILED(hr))
    {
        return hr;
    }

    _HandleCancel(ec, pContext);
    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _HandleEnglishInput
//
// 海峰五笔：英文串。按着 Shift 打一个大写字母，就转成英文接着打：大小写、长短不限，如 iPhone、Python，不列候选。
// 空格、回车把整串原样上屏，数字、标点、符号先把整串上屏再照常出，见 _IsKeyEaten。
// 正打着编码的，不满四码或者没有候选，编码字母并进这一串；打满四码、有候选的，同第五码顶字一样，先上屏首选，
// 字母另起一串，如“维生素C”。
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleEnglishInput(TfEditCookie ec, _In_ ITfContext *pContext, WCHAR wch)
{
    if (_IsComposing() && _candidateMode == CANDIDATE_WITH_NEXT_COMPOSITION)
    {
        _HandleComplete(ec, pContext);      // 列着联想词语，刚选的字词照原样上屏
    }
    else if (_IsComposing() && _pCandidateListUIPresenter && _candidateMode == CANDIDATE_INCREMENTAL
             && _pCompositionProcessorEngine->GetVirtualKeyLength() >= 4)
    {
        HfwbSettings settings;
        HfwbSettingsGet(&settings);
        const WCHAR *pwchSelected = nullptr;
        if (settings.topCommit && _pCandidateListUIPresenter->_GetSelectedCandidateString(&pwchSelected))
        {
            _HandleCandidateFinalize(ec, pContext);
        }
    }

    if (!_IsComposing())
    {
        _DeleteCandidateList(FALSE, pContext);
        _StartComposition(pContext);
        if (!_IsComposing())
        {
            return S_FALSE;
        }
    }

    // 插入点已经不在这一串里的，不接
    TF_SELECTION tfSelection;
    ULONG fetched = 0;
    if (pContext->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &tfSelection, &fetched) != S_OK || fetched != 1)
    {
        return S_FALSE;
    }
    BOOL isCovered = TRUE;
    ITfRange *pRangeComposition = nullptr;
    if (SUCCEEDED(_pComposition->GetRange(&pRangeComposition)))
    {
        isCovered = _IsRangeCovered(ec, tfSelection.range, pRangeComposition);
        pRangeComposition->Release();
    }
    tfSelection.range->Release();
    if (!isCovered)
    {
        return S_OK;
    }

    _pCompositionProcessorEngine->AddVirtualKey(wch);
    _pCompositionProcessorEngine->SetTypingEnglish();
    return _HandleCompositionInputWorker(_pCompositionProcessorEngine, ec, pContext);
}

//+---------------------------------------------------------------------------
//
// _HandleCompositionDoubleSingleByte
//
//----------------------------------------------------------------------------

HRESULT CSampleIME::_HandleCompositionDoubleSingleByte(TfEditCookie ec, _In_ ITfContext *pContext, WCHAR wch)
{
    HRESULT hr = S_OK;

    WCHAR fullWidth = Global::FullWidthCharTable[wch - 0x20];

    CStringRange fullWidthString;
    fullWidthString.Set(&fullWidth, 1);

    // Finalize character
    hr = _AddCharAndFinalize(ec, pContext, &fullWidthString);
    if (FAILED(hr))
    {
        return hr;
    }

    _HandleCancel(ec, pContext);

    return S_OK;
}

//+---------------------------------------------------------------------------
//
// _InvokeKeyHandler
//
// This text service is interested in handling keystrokes to demonstrate the
// use the compositions. Some apps will cancel compositions if they receive
// keystrokes while a compositions is ongoing.
//
// param
//    [in] uCode - virtual key code of WM_KEYDOWN wParam
//    [in] dwFlags - WM_KEYDOWN lParam
//    [in] dwKeyFunction - Function regarding virtual key
//----------------------------------------------------------------------------

HRESULT CSampleIME::_InvokeKeyHandler(_In_ ITfContext *pContext, UINT code, WCHAR wch, DWORD flags, _KEYSTROKE_STATE keyState)
{
    flags;

    CKeyHandlerEditSession* pEditSession = nullptr;
    HRESULT hr = E_FAIL;

    // we'll insert a char ourselves in place of this keystroke
    pEditSession = new (std::nothrow) CKeyHandlerEditSession(this, pContext, code, wch, keyState);
    if (pEditSession == nullptr)
    {
        goto Exit;
    }

    //
    // Call CKeyHandlerEditSession::DoEditSession().
    //
    // Do not specify TF_ES_SYNC so edit session is not invoked on WinWord
    //
    hr = pContext->RequestEditSession(_tfClientId, pEditSession, TF_ES_ASYNCDONTCARE | TF_ES_READWRITE, &hr);

    pEditSession->Release();

Exit:
    return hr;
}
