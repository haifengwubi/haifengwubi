// 海峰五笔：记着上一个打出去的字符是不是数字——数字后的句号、逗号、冒号保持英文。
//
// 一个键按下，系统先来问输入法收不收（OnTestKeyDown），说收才正式交来（OnKeyDown）；说不收，这个键就归程序，不再交来。
// 数字键平时是不收的，所以问的时候就要记，只在交来的时候记是记不到的。
// 也有程序连问几声，或者说了不收照样交来：同一次按键不管来几回只算一次，每一回看到的都是按键以前的情形。

#pragma once

class CDigitMemory
{
public:
    // 键按下，问的（isAsking）和交来的都要调用，在判断收不收以前
    void KeyDown(WPARAM vk, LPARAM lParam, BOOL isAsking)
    {
        BOOL isSamePress = _isOpen && vk == _vk && (!isAsking || lParam == _lParam);
        if (!isSamePress)
        {
            _before = _after;
        }
        _vk = vk;
        _lParam = lParam;
        _isOpen = isAsking;     // 正式交来，这次按键就完了
    }

    // 键放开，这次按键就完了
    void KeyUp(WPARAM vk)
    {
        if (vk == _vk)
        {
            _isOpen = FALSE;
        }
    }

    // 判断完收不收，记下这个键打出去的是不是数字（Shift 这类键不打出字，不要调用）
    void Typed(BOOL isDigit)
    {
        _after = isDigit;
    }

    // 这个键以前打出去的是不是数字
    BOOL AfterDigit() const
    {
        return _before;
    }

private:
    BOOL _before = FALSE;
    BOOL _after = FALSE;
    BOOL _isOpen = FALSE;       // 问过了，还没有交来，也没有放开
    WPARAM _vk = 0;
    LPARAM _lParam = 0;
};
