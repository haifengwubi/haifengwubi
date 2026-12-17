// THIS CODE AND INFORMATION IS PROVIDED "AS IS" WITHOUT WARRANTY OF
// ANY KIND, EITHER EXPRESSED OR IMPLIED, INCLUDING BUT NOT LIMITED TO
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND/OR FITNESS FOR A
// PARTICULAR PURPOSE.
//
// Copyright (c) Microsoft Corporation. All rights reserved
//
// 海峰五笔：候选窗，见 CandidateWindow.h。

#include "Private.h"
#include "Globals.h"
#include "BaseWindow.h"
#include "CandidateWindow.h"

#include <dwmapi.h>

namespace
{
    const DWORD kDwmCornerPreference = 33;   // DWMWA_WINDOW_CORNER_PREFERENCE（Windows 11）
    const DWORD kDwmBorderColor = 34;        // DWMWA_BORDER_COLOR（Windows 11）
    const int kDwmRound = 2;                 // DWMWCP_ROUND

    UINT WindowDpi(HWND hwnd)
    {
        typedef UINT (WINAPI *GetDpiForWindowFn)(HWND);
        static GetDpiForWindowFn getDpiForWindow = reinterpret_cast<GetDpiForWindowFn>(
            GetProcAddress(GetModuleHandleW(L"user32.dll"), "GetDpiForWindow"));
        if (getDpiForWindow && hwnd)
        {
            UINT dpi = getDpiForWindow(hwnd);
            if (dpi)
            {
                return dpi;
            }
        }
        HDC dc = GetDC(hwnd);
        UINT dpi = dc ? static_cast<UINT>(GetDeviceCaps(dc, LOGPIXELSY)) : 96;
        if (dc)
        {
            ReleaseDC(hwnd, dc);
        }
        return dpi ? dpi : 96;
    }
}

//+---------------------------------------------------------------------------
//
// ctor / dtor
//
//----------------------------------------------------------------------------

CCandidateWindow::CCandidateWindow(_In_ CANDWNDCALLBACK pfnCallback, _In_ void *pv, _In_ CCandidateRange *pIndexRange, _In_ BOOL isStoreAppMode)
{
    _currentSelection = 0;
    _pIndexRange = pIndexRange;
    _pfnCallback = pfnCallback;
    _pObj = pv;
    _isStoreAppMode = isStoreAppMode;
    _size.cx = _size.cy = 0;
    SetRectEmpty(&_anchor);
    _hasAnchor = FALSE;
    _wantShow = FALSE;
    _shown = FALSE;
    _roundedByDwm = FALSE;
    _hover = CANDIDATE_HIT_NONE;
    _trackingMouse = FALSE;
}

CCandidateWindow::~CCandidateWindow()
{
    _ClearList();
}

//+---------------------------------------------------------------------------
//
// _Create
//
//----------------------------------------------------------------------------

BOOL CCandidateWindow::_Create(ATOM atom, _In_ UINT wndWidth, _In_opt_ HWND parentWndHandle)
{
    wndWidth;
    _SetUIWnd(this);
    if (!CBaseWindow::_Create(atom, WS_EX_TOPMOST | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE, WS_POPUP,
                              NULL, 0, 0, parentWndHandle))
    {
        return FALSE;
    }
    // Windows 11：系统画圆角、细边框和阴影；Windows 10 不认这一项，改由自己画边框。
    int preference = kDwmRound;
    _roundedByDwm = SUCCEEDED(DwmSetWindowAttribute(_GetWnd(), kDwmCornerPreference, &preference, sizeof(preference)));
    return TRUE;
}

void CCandidateWindow::_Move(int x, int y)
{
    CBaseWindow::_Move(x, y);
}

void CCandidateWindow::_Show(BOOL isShowWnd)
{
    _wantShow = isShowWnd;
    _ApplyVisibility();
}

void CCandidateWindow::_SetAnchorRect(_In_ const RECT *prcTextExtent)
{
    if (!prcTextExtent)
    {
        return;
    }
    _anchor = *prcTextExtent;
    if (IsRectEmpty(&_anchor) && _anchor.left == 0 && _anchor.top == 0)
    {
        // 有的程序报不出编码的位置，退而用本线程的插入符位置
        GUITHREADINFO info = { sizeof(info) };
        if (GetGUIThreadInfo(GetCurrentThreadId(), &info) && info.hwndCaret)
        {
            POINT topLeft = { info.rcCaret.left, info.rcCaret.top };
            POINT bottomRight = { info.rcCaret.right, info.rcCaret.bottom };
            ClientToScreen(info.hwndCaret, &topLeft);
            ClientToScreen(info.hwndCaret, &bottomRight);
            SetRect(&_anchor, topLeft.x, topLeft.y, bottomRight.x, bottomRight.y);
        }
    }
    _hasAnchor = TRUE;
    _Relayout();
}

void CCandidateWindow::_InvalidateRect()
{
    _Relayout();
    CBaseWindow::_InvalidateRect();
}

//+---------------------------------------------------------------------------
//
// 排版与位置
//
//----------------------------------------------------------------------------

UINT CCandidateWindow::_PageSize()
{
    UINT size = _pIndexRange ? _pIndexRange->Count() : 0;
    return size ? size : 5;
}

void CCandidateWindow::_RebuildPageIndex()
{
    _PageIndex.Clear();
    UINT pageSize = _PageSize();
    UINT count = _candidateList.Count();
    UINT pages = count ? (count + pageSize - 1) / pageSize : 1;
    for (UINT i = 0; i < pages; i++)
    {
        UINT *p = _PageIndex.Append();
        if (p)
        {
            *p = i * pageSize;
        }
    }
}

UINT CCandidateWindow::_PageStart(UINT page)
{
    if (page < _PageIndex.Count())
    {
        return *_PageIndex.GetAt(page);
    }
    return page * _PageSize();
}

void CCandidateWindow::_BuildView(_Out_ CandidateView *pView)
{
    pView->items.clear();
    pView->selected = -1;
    pView->hasPrevious = FALSE;
    pView->hasNext = FALSE;
    UINT page = 0;
    if (FAILED(_GetCurrentPage(&page)))
    {
        return;
    }
    UINT start = _PageStart(page);
    UINT end = page + 1 < _PageIndex.Count() ? _PageStart(page + 1) : _candidateList.Count();
    UINT pageSize = _PageSize();
    if (end > start + pageSize)
    {
        end = start + pageSize;
    }
    for (UINT i = start; i < end && i < _candidateList.Count(); i++)
    {
        CCandidateListItem *pItem = _candidateList.GetAt(i);
        CandidateViewItem item = {};
        item.text = pItem->_ItemString.Get();
        item.textLength = static_cast<UINT32>(pItem->_ItemString.GetLength());
        item.hint = pItem->_FindKeyCode.Get();
        item.hintLength = static_cast<UINT32>(pItem->_FindKeyCode.GetLength());
        UINT label = (i - start) < static_cast<UINT>(_pIndexRange->Count()) ? *_pIndexRange->GetAt(static_cast<int>(i - start)) : (i - start + 1);
        StringCchPrintf(item.index, ARRAYSIZE(item.index), L"%u", label % 10);
        pView->items.push_back(item);
    }
    if (_currentSelection >= start && _currentSelection < end)
    {
        pView->selected = static_cast<int>(_currentSelection - start);
    }
    pView->hasPrevious = page > 0;
    pView->hasNext = page + 1 < _PageIndex.Count();
}

void CCandidateWindow::_Relayout()
{
    HWND hwnd = _GetWnd();
    if (!hwnd)
    {
        return;
    }
    HfwbSettings settings;
    HfwbSettingsGet(&settings);
    _BuildView(&_view);
    if (_view.items.empty())
    {
        _ApplyVisibility();
        return;
    }
    // 先按窗口当前所在显示器的 DPI 排一次；挪到编码处后若 DPI 变了（换了显示器），再排一次。
    for (int pass = 0; pass < 2; pass++)
    {
        UINT dpi = WindowDpi(hwnd);
        _renderer.Prepare(settings, dpi);
        _renderer.SetDrawBorder(!_roundedByDwm);
        _size = _renderer.Layout(_view);
        _PlaceWindow(dpi);
        if (WindowDpi(hwnd) == dpi)
        {
            break;
        }
    }
    if (_roundedByDwm)
    {
        COLORREF border = _renderer.BorderColor();
        DwmSetWindowAttribute(hwnd, kDwmBorderColor, &border, sizeof(border));
    }
    _hover = CANDIDATE_HIT_NONE;
    _ApplyVisibility();
}

void CCandidateWindow::_PlaceWindow(UINT dpi)
{
    HWND hwnd = _GetWnd();
    if (!hwnd || _size.cx <= 0 || _size.cy <= 0)
    {
        return;
    }
    int x = 0, y = 0;
    if (_hasAnchor)
    {
        int gap = MulDiv(2, dpi, 96);
        RECT work = {};
        MONITORINFO mi = { sizeof(mi) };
        if (GetMonitorInfo(MonitorFromRect(&_anchor, MONITOR_DEFAULTTONEAREST), &mi))
        {
            work = mi.rcWork;
        }
        else
        {
            SystemParametersInfo(SPI_GETWORKAREA, 0, &work, 0);
        }
        x = _anchor.left;
        y = _anchor.bottom + gap;
        if (y + _size.cy > work.bottom)
        {
            int above = _anchor.top - gap - _size.cy;
            y = above >= work.top ? above : max(static_cast<int>(work.top), static_cast<int>(work.bottom) - _size.cy);
        }
        if (x + _size.cx > work.right)
        {
            x = work.right - _size.cx;
        }
        if (x < work.left)
        {
            x = work.left;
        }
    }
    else
    {
        RECT rc;
        GetWindowRect(hwnd, &rc);
        x = rc.left;
        y = rc.top;
    }
    SetWindowPos(hwnd, HWND_TOPMOST, x, y, _size.cx, _size.cy, SWP_NOACTIVATE | SWP_NOOWNERZORDER);
}

void CCandidateWindow::_ApplyVisibility()
{
    HWND hwnd = _GetWnd();
    if (!hwnd)
    {
        return;
    }
    BOOL show = _wantShow && _hasAnchor && _candidateList.Count() > 0 && _size.cx > 0;
    if (show != _shown)
    {
        _shown = show;
        ShowWindow(hwnd, show ? SW_SHOWNA : SW_HIDE);
    }
}

//+---------------------------------------------------------------------------
//
// _WindowProcCallback
//
//----------------------------------------------------------------------------

LRESULT CALLBACK CCandidateWindow::_WindowProcCallback(_In_ HWND wndHandle, UINT uMsg, _In_ WPARAM wParam, _In_ LPARAM lParam)
{
    switch (uMsg)
    {
    case WM_CREATE:
        return 0;

    case WM_ERASEBKGND:
        return 1;   // 整个客户区由 _OnPaint 画，免得闪

    case WM_WINDOWPOSCHANGED:
        _FireMessageToLightDismiss(wndHandle, (WINDOWPOS*)lParam);
        break;

    case WM_PAINT:
        {
            PAINTSTRUCT ps;
            HDC dcHandle = BeginPaint(wndHandle, &ps);
            _OnPaint(dcHandle, &ps);
            EndPaint(wndHandle, &ps);
        }
        return 0;

    case WM_SETCURSOR:
        {
            POINT pt;
            GetCursorPos(&pt);
            ScreenToClient(wndHandle, &pt);
            int hit = _renderer.HitTest(pt);
            BOOL clickable = hit >= 0 || (hit == CANDIDATE_HIT_PREVIOUS && _view.hasPrevious) || (hit == CANDIDATE_HIT_NEXT && _view.hasNext);
            SetCursor(LoadCursor(NULL, clickable ? IDC_HAND : IDC_ARROW));
        }
        return 1;

    case WM_MOUSEMOVE:
        {
            POINT point;
            POINTSTOPOINT(point, MAKEPOINTS(lParam));
            _OnMouseMove(point);
        }
        return 0;

    case WM_MOUSELEAVE:
        _trackingMouse = FALSE;
        if (_hover != CANDIDATE_HIT_NONE)
        {
            _hover = CANDIDATE_HIT_NONE;
            InvalidateRect(wndHandle, NULL, FALSE);
        }
        return 0;

    case WM_LBUTTONDOWN:
        {
            POINT point;
            POINTSTOPOINT(point, MAKEPOINTS(lParam));
            _OnLButtonDown(point);
        }
        return 0;

    case WM_LBUTTONUP:
    case WM_MBUTTONDOWN:
    case WM_MBUTTONUP:
    case WM_RBUTTONDOWN:
    case WM_RBUTTONUP:
        return 0;

    case WM_MOUSEACTIVATE:
        return MA_NOACTIVATE;

    case WM_POINTERACTIVATE:
        return PA_NOACTIVATE;
    }

    return DefWindowProc(wndHandle, uMsg, wParam, lParam);
}

void CCandidateWindow::_OnPaint(_In_ HDC dcHandle, _In_ PAINTSTRUCT *pPaintStruct)
{
    pPaintStruct;
    RECT client = {};
    GetClientRect(_GetWnd(), &client);
    _renderer.Paint(dcHandle, client, _view, _hover);
}

void CCandidateWindow::_OnMouseMove(POINT pt)
{
    HWND hwnd = _GetWnd();
    if (!_trackingMouse)
    {
        TRACKMOUSEEVENT tme = { sizeof(tme), TME_LEAVE, hwnd, 0 };
        _trackingMouse = TrackMouseEvent(&tme);
    }
    int hit = _renderer.HitTest(pt);
    if (hit != _hover)
    {
        _hover = hit;
        InvalidateRect(hwnd, NULL, FALSE);
    }
}

void CCandidateWindow::_OnLButtonDown(POINT pt)
{
    int hit = _renderer.HitTest(pt);
    if (hit >= 0)
    {
        UINT page = 0;
        if (FAILED(_GetCurrentPage(&page)))
        {
            return;
        }
        UINT index = _PageStart(page) + static_cast<UINT>(hit);
        if (index < _candidateList.Count() && _pfnCallback)
        {
            _currentSelection = index;
            // 回调会上屏并可能销毁本窗口，之后不能再碰成员。
            _pfnCallback(_pObj, CAND_ITEM_SELECT);
        }
        return;
    }
    if ((hit == CANDIDATE_HIT_PREVIOUS && _view.hasPrevious) || (hit == CANDIDATE_HIT_NEXT && _view.hasNext))
    {
        if (_MovePage(hit == CANDIDATE_HIT_PREVIOUS ? -1 : 1, FALSE))
        {
            _InvalidateRect();
        }
    }
}

//+---------------------------------------------------------------------------
//
// 候选列表
//
//----------------------------------------------------------------------------

void CCandidateWindow::_AddString(_Inout_ CCandidateListItem *pCandidateItem, _In_ BOOL isAddFindKeyCode)
{
    DWORD_PTR dwItemString = pCandidateItem->_ItemString.GetLength();
    const WCHAR* pwchString = nullptr;
    if (dwItemString)
    {
        pwchString = new (std::nothrow) WCHAR[ dwItemString ];
        if (!pwchString)
        {
            return;
        }
        memcpy((void*)pwchString, pCandidateItem->_ItemString.Get(), dwItemString * sizeof(WCHAR));
    }

    DWORD_PTR itemWildcard = pCandidateItem->_FindKeyCode.GetLength();
    const WCHAR* pwchWildcard = nullptr;
    if (itemWildcard && isAddFindKeyCode)
    {
        pwchWildcard = new (std::nothrow) WCHAR[ itemWildcard ];
        if (!pwchWildcard)
        {
            if (pwchString)
            {
                delete [] pwchString;
            }
            return;
        }
        memcpy((void*)pwchWildcard, pCandidateItem->_FindKeyCode.Get(), itemWildcard * sizeof(WCHAR));
    }

    CCandidateListItem* pLI = _candidateList.Append();
    if (!pLI)
    {
        delete [] pwchString;
        delete [] pwchWildcard;
        return;
    }

    pLI->_ItemString.Set(pwchString, pwchString ? dwItemString : 0);
    pLI->_FindKeyCode.Set(pwchWildcard, pwchWildcard ? itemWildcard : 0);
    _RebuildPageIndex();
}

void CCandidateWindow::_ClearList()
{
    for (UINT index = 0; index < _candidateList.Count(); index++)
    {
        CCandidateListItem* pItemList = _candidateList.GetAt(index);
        delete [] pItemList->_ItemString.Get();
        delete [] pItemList->_FindKeyCode.Get();
    }
    _currentSelection = 0;
    _candidateList.Clear();
    _PageIndex.Clear();
    _view.items.clear();
    _hover = CANDIDATE_HIT_NONE;
}

void CCandidateWindow::_SetScrollInfo(_In_ int nMax, _In_ int nPage)
{
    nMax;
    nPage;
    _RebuildPageIndex();
}

DWORD CCandidateWindow::_GetCandidateString(_In_ int iIndex, _Outptr_result_maybenull_z_ const WCHAR **ppwchCandidateString)
{
    if (iIndex < 0 || static_cast<UINT>(iIndex) >= _candidateList.Count())
    {
        *ppwchCandidateString = nullptr;
        return 0;
    }
    CCandidateListItem* pItemList = _candidateList.GetAt(iIndex);
    *ppwchCandidateString = pItemList->_ItemString.Get();
    return (DWORD)pItemList->_ItemString.GetLength();
}

DWORD CCandidateWindow::_GetSelectedCandidateString(_Outptr_result_maybenull_ const WCHAR **ppwchCandidateString)
{
    if (_currentSelection >= _candidateList.Count())
    {
        *ppwchCandidateString = nullptr;
        return 0;
    }
    CCandidateListItem* pItemList = _candidateList.GetAt(_currentSelection);
    *ppwchCandidateString = pItemList->_ItemString.Get();
    return (DWORD)pItemList->_ItemString.GetLength();
}

DWORD CCandidateWindow::_GetSelectedCandidateHint(_Outptr_result_maybenull_ const WCHAR **ppwchHint)
{
    if (_currentSelection >= _candidateList.Count())
    {
        *ppwchHint = nullptr;
        return 0;
    }
    CCandidateListItem* pItemList = _candidateList.GetAt(_currentSelection);
    *ppwchHint = pItemList->_FindKeyCode.Get();
    return (DWORD)pItemList->_FindKeyCode.GetLength();
}

//+---------------------------------------------------------------------------
//
// 选择与翻页：固定页长，翻页后高亮本页第一个候选。
//
//----------------------------------------------------------------------------

BOOL CCandidateWindow::_SetSelectionInPage(int nPos)
{
    if (nPos < 0)
    {
        return FALSE;
    }
    UINT page = 0;
    if (FAILED(_GetCurrentPage(&page)))
    {
        return FALSE;
    }
    UINT index = _PageStart(page) + static_cast<UINT>(nPos);
    UINT end = page + 1 < _PageIndex.Count() ? _PageStart(page + 1) : _candidateList.Count();
    if (index >= end || index >= _candidateList.Count())
    {
        return FALSE;
    }
    _currentSelection = index;
    return TRUE;
}

BOOL CCandidateWindow::_MoveSelection(_In_ int offSet, _In_ BOOL isNotify)
{
    isNotify;
    LONGLONG target = static_cast<LONGLONG>(_currentSelection) + offSet;
    if (target < 0 || target >= static_cast<LONGLONG>(_candidateList.Count()))
    {
        return FALSE;
    }
    _currentSelection = static_cast<UINT>(target);
    return TRUE;
}

BOOL CCandidateWindow::_SetSelection(_In_ int selectedIndex, _In_ BOOL isNotify)
{
    isNotify;
    if (selectedIndex == -1)
    {
        selectedIndex = static_cast<int>(_candidateList.Count()) - 1;
    }
    if (selectedIndex < 0 || static_cast<UINT>(selectedIndex) >= _candidateList.Count())
    {
        return FALSE;
    }
    _currentSelection = static_cast<UINT>(selectedIndex);
    return TRUE;
}

void CCandidateWindow::_SetSelection(_In_ int nIndex)
{
    if (nIndex >= 0 && static_cast<UINT>(nIndex) < _candidateList.Count())
    {
        _currentSelection = static_cast<UINT>(nIndex);
    }
}

BOOL CCandidateWindow::_MovePage(_In_ int offSet, _In_ BOOL isNotify)
{
    isNotify;
    if (offSet == 0)
    {
        return TRUE;
    }
    int currentPage = 0;
    if (FAILED(_GetCurrentPage(&currentPage)))
    {
        return FALSE;
    }
    int newPage = currentPage + offSet;
    if (newPage < 0 || newPage >= static_cast<int>(_PageIndex.Count()))
    {
        return FALSE;
    }
    _currentSelection = _PageStart(static_cast<UINT>(newPage));
    return TRUE;
}

HRESULT CCandidateWindow::_GetPageIndex(UINT *pIndex, _In_ UINT uSize, _Inout_ UINT *puPageCnt)
{
    HRESULT hr = S_OK;
    if (uSize > _PageIndex.Count())
    {
        uSize = _PageIndex.Count();
    }
    else
    {
        hr = S_FALSE;
    }
    if (pIndex)
    {
        for (UINT i = 0; i < uSize; i++)
        {
            *pIndex = *_PageIndex.GetAt(i);
            pIndex++;
        }
    }
    *puPageCnt = _PageIndex.Count();
    return hr;
}

HRESULT CCandidateWindow::_SetPageIndex(UINT *pIndex, _In_ UINT uPageCnt)
{
    _PageIndex.Clear();
    for (UINT i = 0; i < uPageCnt; i++)
    {
        UINT *pLastNewPageIndex = _PageIndex.Append();
        if (pLastNewPageIndex != nullptr)
        {
            *pLastNewPageIndex = *pIndex;
            pIndex++;
        }
    }
    return S_OK;
}

HRESULT CCandidateWindow::_GetCurrentPage(_Inout_ UINT *pCurrentPage)
{
    if (pCurrentPage == nullptr)
    {
        return E_INVALIDARG;
    }
    *pCurrentPage = 0;
    if (_PageIndex.Count() == 0)
    {
        return E_UNEXPECTED;
    }
    UINT i = 1;
    for (; i < _PageIndex.Count(); i++)
    {
        if (*_PageIndex.GetAt(i) > _currentSelection)
        {
            break;
        }
    }
    *pCurrentPage = i - 1;
    return S_OK;
}

HRESULT CCandidateWindow::_GetCurrentPage(_Inout_ int *pCurrentPage)
{
    if (nullptr == pCurrentPage)
    {
        return E_FAIL;
    }
    *pCurrentPage = 0;
    UINT page = 0;
    HRESULT hr = _GetCurrentPage(&page);
    if (FAILED(hr))
    {
        return hr;
    }
    return UIntToInt(page, pCurrentPage);
}

//+---------------------------------------------------------------------------
//
// _FireMessageToLightDismiss：通知辅助技术候选窗的显示、隐藏和变化
//
//----------------------------------------------------------------------------

void CCandidateWindow::_FireMessageToLightDismiss(_In_ HWND wndHandle, _In_ WINDOWPOS *pWndPos)
{
    if (nullptr == pWndPos)
    {
        return;
    }
    BOOL isShowWnd = ((pWndPos->flags & SWP_SHOWWINDOW) != 0);
    BOOL isHide = ((pWndPos->flags & SWP_HIDEWINDOW) != 0);
    BOOL needResize = ((pWndPos->flags & SWP_NOSIZE) == 0);
    BOOL needMove = ((pWndPos->flags & SWP_NOMOVE) == 0);
    BOOL needRedraw = ((pWndPos->flags & SWP_NOREDRAW) == 0);

    if (isShowWnd)
    {
        NotifyWinEvent(EVENT_OBJECT_IME_SHOW, wndHandle, OBJID_CLIENT, CHILDID_SELF);
    }
    else if (isHide)
    {
        NotifyWinEvent(EVENT_OBJECT_IME_HIDE, wndHandle, OBJID_CLIENT, CHILDID_SELF);
    }
    else if (needResize || needMove || needRedraw)
    {
        if (IsWindowVisible(wndHandle))
        {
            NotifyWinEvent(EVENT_OBJECT_IME_CHANGE, wndHandle, OBJID_CLIENT, CHILDID_SELF);
        }
    }
}
