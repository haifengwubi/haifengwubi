// 海峰五笔：右键单击任务栏上的“中/英”图标弹出的菜单。

#pragma once

#include "Private.h"

// pt 为屏幕坐标。在当前线程里同步弹出菜单并执行所选的命令。
void HfwbShowLanguageBarMenu(_In_ ITfThreadMgr *pThreadMgr, TfClientId tfClientId, POINT pt);
