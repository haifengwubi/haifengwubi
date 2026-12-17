// THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF
// ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A
// PARTICULAR PURPOSE.
//
// Copyright (c) Microsoft Corporation. All rights reserved
//
// 海峰五笔：候选窗重写为系统输入法样式（横排为主，可竖排），排版绘制见 CandidateRenderer。
// 翻页按固定页长分页；没有候选时自动隐藏；位置跟随编码所在处，贴近屏幕边缘时改到上方。

#pragma once

#include "private.h"
#include "BaseWindow.h"
#include "CandidateRenderer.h"
#include "SampleIMEBaseStructure.h"

enum CANDWND_ACTION
{
    CAND_ITEM_SELECT
};

typedef HRESULT (*CANDWNDCALLBACK)(void *pv, enum CANDWND_ACTION action);

class CCandidateWindow : public CBaseWindow
{
public:
    CCandidateWindow(_In_ CANDWNDCALLBACK pfnCallback, _In_ void *pv, _In_ CCandidateRange *pIndexRange, _In_ BOOL isStoreAppMode);
    virtual ~CCandidateWindow();

    BOOL _Create(ATOM atom, _In_ UINT wndWidth, _In_opt_ HWND parentWndHandle);

    void _Move(int x, int y);
    void _Show(BOOL isShowWnd);
    virtual void _InvalidateRect();

    // 编码在屏幕上的位置（屏幕坐标），候选窗放在它下方。
    void _SetAnchorRect(_In_ const RECT *prcTextExtent);

    VOID _SetTextColor(_In_ COLORREF crColor, _In_ COLORREF crBkColor) { crColor; crBkColor; }
    VOID _SetFillColor(_In_ HBRUSH hBrush) { hBrush; }

    LRESULT CALLBACK _WindowProcCallback(_In_ HWND wndHandle, UINT uMsg, _In_ WPARAM wParam, _In_ LPARAM lParam);
    void _OnPaint(_In_ HDC dcHandle, _In_ PAINTSTRUCT *pps);
    void _OnLButtonDown(POINT pt);
    void _OnLButtonUp(POINT pt) { pt; }
    void _OnMouseMove(POINT pt);

    void _AddString(_Inout_ CCandidateListItem *pCandidateItem, _In_ BOOL isAddFindKeyCode);
    void _ClearList();
    UINT _GetCount()
    {
        return _candidateList.Count();
    }
    UINT _GetSelection()
    {
        return _currentSelection;
    }
    void _SetScrollInfo(_In_ int nMax, _In_ int nPage);

    DWORD _GetCandidateString(_In_ int iIndex, _Outptr_result_maybenull_z_ const WCHAR **ppwchCandidateString);
    DWORD _GetSelectedCandidateString(_Outptr_result_maybenull_ const WCHAR **ppwchCandidateString);
    // 逐码提示时高亮的候选还差的编码；不是提示项时返回 0。
    DWORD _GetSelectedCandidateHint(_Outptr_result_maybenull_ const WCHAR **ppwchHint);

    BOOL _MoveSelection(_In_ int offSet, _In_ BOOL isNotify);
    BOOL _SetSelection(_In_ int iPage, _In_ BOOL isNotify);
    void _SetSelection(_In_ int nIndex);
    BOOL _MovePage(_In_ int offSet, _In_ BOOL isNotify);
    BOOL _SetSelectionInPage(int nPos);

    HRESULT _GetPageIndex(UINT *pIndex, _In_ UINT uSize, _Inout_ UINT *puPageCnt);
    HRESULT _SetPageIndex(UINT *pIndex, _In_ UINT uPageCnt);
    HRESULT _GetCurrentPage(_Inout_ UINT *pCurrentPage);
    HRESULT _GetCurrentPage(_Inout_ int *pCurrentPage);

private:
    UINT _PageSize();
    void _RebuildPageIndex();
    UINT _PageStart(UINT page);
    void _BuildView(_Out_ CandidateView *pView);
    void _Relayout();
    void _PlaceWindow(UINT dpi);
    void _ApplyVisibility();
    void _FireMessageToLightDismiss(_In_ HWND wndHandle, _In_ WINDOWPOS *pWndPos);

private:
    UINT _currentSelection;
    CSampleImeArray<CCandidateListItem> _candidateList;
    CSampleImeArray<UINT> _PageIndex;

    CCandidateRange* _pIndexRange;
    CANDWNDCALLBACK _pfnCallback;
    void* _pObj;
    BOOL _isStoreAppMode;

    CCandidateRenderer _renderer;
    CandidateView _view;
    SIZE _size;
    RECT _anchor;
    BOOL _hasAnchor;
    BOOL _wantShow;
    BOOL _shown;
    BOOL _roundedByDwm;
    int _hover;
    BOOL _trackingMouse;
};
