// 海峰五笔 Windows 自检（构建时在 GitHub Actions 里运行，不随安装包发布）：
//   附加数据（字集、联想词表）、自定义短语解析、调频记录、设置读写，
//   以及候选窗的排版与绘制——把几种样式画成 BMP 图片，供核对外观。
// 用法：hfwb-selftest.exe 图片输出目录
//       hfwb-selftest.exe --upgraded   从旧版升级以后，核对设置、自定义短语、调频记录都还读得出（用户数据由 windows.yml 事先放好）
// 运行前要把 haifengwubi.hfwa、tghz2013.txt、gbk.txt、haifengwubi86.hfwb、haifengwubi98.hfwb 放在本程序所在目录或上一级目录。

#include <windows.h>
#include <stdio.h>

#include <string>
#include <vector>

#include "../CandidateRenderer.h"
#include "../HfwbTable.h"
#include "../HfwbData.h"
#include "../HfwbSettings.h"
#include "../HfwbDigitMemory.h"

static int g_failures = 0;

static void Check(bool ok, const char *what)
{
    printf("%s %s\n", ok ? "[通过]" : "[失败]", what);
    if (!ok)
    {
        g_failures++;
    }
}

static bool SaveBitmap(const std::wstring &path, HBITMAP bitmap, int width, int height, const void *bits)
{
    BITMAPFILEHEADER file = {};
    BITMAPINFOHEADER info = {};
    info.biSize = sizeof(info);
    info.biWidth = width;
    info.biHeight = -height;   // 自上而下
    info.biPlanes = 1;
    info.biBitCount = 32;
    info.biCompression = BI_RGB;
    DWORD imageSize = static_cast<DWORD>(width) * height * 4;
    file.bfType = 0x4D42;
    file.bfOffBits = sizeof(file) + sizeof(info);
    file.bfSize = file.bfOffBits + imageSize;
    HANDLE h = CreateFileW(path.c_str(), GENERIC_WRITE, 0, nullptr, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE)
    {
        return false;
    }
    DWORD written = 0;
    bool ok = WriteFile(h, &file, sizeof(file), &written, nullptr) && WriteFile(h, &info, sizeof(info), &written, nullptr)
           && WriteFile(h, bits, imageSize, &written, nullptr);
    CloseHandle(h);
    bitmap;
    return ok;
}

// 调频记录里有大词库已经去掉的词（agrr 薄型气缸，10.0.0 里有）时，平安跳过，别的词照样按次数排。
// 要先记好：薄型气缸 9 次，菌斑控制 3 次。
static void CheckRemovedWord()
{
    WCHAR path[MAX_PATH];
    CHfwbTable table;
    if (!Hfwb::FindInstallFile(L"haifengwubi86.hfwb", path, MAX_PATH) || !table.Open(path))
    {
        Check(false, "打开 86 码表（调频记录）");
        return;
    }
    CSampleImeArray<CCandidateListItem> found;
    table.Lookup(L"agrr", 4, HfwbLexiconLevel(HFWB_LEXICON_LARGE), &found);
    std::vector<Hfwb::WordRef> words;
    std::vector<std::wstring> before, after;
    for (UINT i = 0; i < found.Count(); i++)
    {
        const CStringRange &r = found.GetAt(i)->_ItemString;
        words.push_back({ r.Get(), static_cast<UINT32>(r.GetLength()) });
        before.push_back(std::wstring(r.Get(), r.GetLength()));
    }
    for (size_t i : Hfwb::FrequencyOrder(L"86", L"agrr", words))
    {
        after.push_back(std::wstring(words[i].text, words[i].length));
    }
    std::vector<std::wstring> expect = { L"菌斑控制", L"七折", L"牙列缺损" };
    std::string shown;
    for (const std::wstring &w : after)
    {
        shown += Hfwb::WideToUtf8(w.c_str(), w.size()) + " ";
    }
    printf("agrr → %s\n", shown.c_str());
    Check(before.size() >= 3 && before[0] == L"七折" && before[1] == L"牙列缺损" && before[2] == L"菌斑控制", "大词库 agrr 的候选（薄型气缸已去掉）");
    bool gone = true;
    for (const std::wstring &w : after)
    {
        gone = gone && w != L"薄型气缸";
    }
    Check(gone && after.size() == before.size() && after.size() >= 3 && std::vector<std::wstring>(after.begin(), after.begin() + 3) == expect,
          "调频记录里有已去掉的词：平安跳过，别的词照样按次数排");
    Check(Hfwb::FrequencyCount(L"86", L"agrr", L"薄型气缸", 4) == 9, "已去掉的词的调频记录原样留着");
}

// 从旧版升级以后，用户的东西都还读得出
static int CheckUpgraded()
{
    HfwbSettings s;
    HfwbSettingsLoad(&s);
    Check(s.scheme == HFWB_SCHEME_98 && s.lexicon == HFWB_LEXICON_LARGE && s.pageSize == 7 && s.associations == 1, "升级后设置照旧");
    std::shared_ptr<const Hfwb::PhraseSet> phrases = Hfwb::CustomPhrases();
    bool phrasesOK = false;
    if (phrases)
    {
        auto it = phrases->byCode.find(L"hfwb");
        phrasesOK = it != phrases->byCode.end() && it->second.size() == 1 && it->second[0] == L"海峰五笔";
    }
    Check(phrasesOK, "升级后自定义短语照旧");
    CheckRemovedWord();
    printf("%s：%d 项失败\n", g_failures ? "升级核对未通过" : "升级核对通过", g_failures);
    return g_failures ? 1 : 0;
}

struct Sample
{
    const WCHAR *text;
    const WCHAR *hint;
};

static void RenderShot(const std::wstring &dir, const WCHAR *name, HfwbSettings settings, UINT dpi,
                       const std::vector<Sample> &samples, int selected, BOOL prev, BOOL next, int hover)
{
    CCandidateRenderer renderer;
    renderer.Prepare(settings, dpi);
    renderer.SetDrawBorder(TRUE);
    CandidateView view;
    for (size_t i = 0; i < samples.size(); i++)
    {
        CandidateViewItem item = {};
        item.text = samples[i].text;
        item.textLength = static_cast<UINT32>(wcslen(samples[i].text));
        item.hint = samples[i].hint;
        item.hintLength = samples[i].hint ? static_cast<UINT32>(wcslen(samples[i].hint)) : 0;
        swprintf_s(item.index, L"%u", static_cast<unsigned>((i + 1) % 10));
        view.items.push_back(item);
    }
    view.selected = selected;
    view.hasPrevious = prev;
    view.hasNext = next;
    SIZE size = renderer.Layout(view);
    char what[160];
    sprintf_s(what, "候选窗排版 %ls：%ld×%ld", name, size.cx, size.cy);
    Check(size.cx > 20 && size.cy > 10, what);

    // 点每个候选的中心，应命中该候选
    bool hitOK = true;
    // 先在白底上画，再逐格探测命中
    BITMAPINFO bmi = {};
    bmi.bmiHeader.biSize = sizeof(BITMAPINFOHEADER);
    bmi.bmiHeader.biWidth = size.cx;
    bmi.bmiHeader.biHeight = -size.cy;
    bmi.bmiHeader.biPlanes = 1;
    bmi.bmiHeader.biBitCount = 32;
    bmi.bmiHeader.biCompression = BI_RGB;
    void *bits = nullptr;
    HDC screen = GetDC(nullptr);
    HDC dc = CreateCompatibleDC(screen);
    HBITMAP bitmap = CreateDIBSection(screen, &bmi, DIB_RGB_COLORS, &bits, nullptr, 0);
    ReleaseDC(nullptr, screen);
    HGDIOBJ old = SelectObject(dc, bitmap);
    RECT client = { 0, 0, size.cx, size.cy };
    renderer.Paint(dc, client, view, hover);
    GdiFlush();
    for (int x = 0; x < size.cx && !samples.empty(); x += 2)
    {
        POINT pt = { x, size.cy / 2 };
        int hit = renderer.HitTest(pt);
        if (hit >= static_cast<int>(samples.size()))
        {
            hitOK = false;
        }
    }
    sprintf_s(what, "候选窗点选 %ls", name);
    Check(hitOK, what);
    std::wstring path = dir + L"\\" + name + L".bmp";
    sprintf_s(what, "保存图片 %ls", path.c_str());
    Check(SaveBitmap(path, bitmap, size.cx, size.cy, bits), what);
    SelectObject(dc, old);
    DeleteObject(bitmap);
    DeleteDC(dc);
}

int wmain(int argc, wchar_t **argv)
{
    SetConsoleOutputCP(CP_UTF8);
    if (argc > 1 && wcscmp(argv[1], L"--upgraded") == 0)
    {
        return CheckUpgraded();
    }
    std::wstring dir = argc > 1 ? argv[1] : L".";
    CreateDirectoryW(dir.c_str(), nullptr);
    CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);

    // 字集
    Check(Hfwb::CharsetAllows(HFWB_CHARSET_TGHZ, L"中国", 2), "通用规范汉字表收“中国”");
    const WCHAR ext[] = { 0xD840, 0xDC00 };   // U+20000
    Check(!Hfwb::CharsetAllows(HFWB_CHARSET_TGHZ, ext, 2), "通用规范汉字表不收 U+20000");
    Check(!Hfwb::CharsetAllows(HFWB_CHARSET_GBK, ext, 2), "GBK 不收 U+20000");
    Check(Hfwb::CharsetAllows(HFWB_CHARSET_ALL, ext, 2), "全部汉字收 U+20000");
    Check(Hfwb::CharsetAllows(HFWB_CHARSET_TGHZ, L"，……", 3), "字符集不管标点");

    // 码表三档：86、98 各一个文件，按档筛选
    for (int v = 0; v < 2; v++)
    {
        const WCHAR *file = v ? L"haifengwubi98.hfwb" : L"haifengwubi86.hfwb";
        WCHAR path[MAX_PATH];
        CHfwbTable table;
        bool opened = Hfwb::FindInstallFile(file, path, MAX_PATH) && table.Open(path);
        Check(opened, v ? "打开 98 码表" : "打开 86 码表");
        if (!opened)
        {
            continue;
        }
        auto contains = [](CSampleImeArray<CCandidateListItem> &list, const WCHAR *word)
        {
            for (UINT i = 0; i < list.Count(); i++)
            {
                const CStringRange &r = list.GetAt(i)->_ItemString;
                if (r.GetLength() == wcslen(word) && wmemcmp(r.Get(), word, r.GetLength()) == 0)
                {
                    return true;
                }
            }
            return false;
        };
        CSampleImeArray<CCandidateListItem> none, smallTier, medium, large;
        table.Lookup(v ? L"ggte" : L"ggtt", 4, HfwbLexiconLevel(HFWB_LEXICON_NONE), &none);
        table.Lookup(v ? L"ggte" : L"ggtt", 4, HfwbLexiconLevel(HFWB_LEXICON_SMALL), &smallTier);
        bool singlesOnly = true;
        for (UINT i = 0; i < none.Count(); i++)
        {
            singlesOnly = singlesOnly && none.GetAt(i)->_ItemString.GetLength() <= 2;   // 扩展区单字占两个码元
        }
        Check(singlesOnly && !contains(none, L"五笔") && contains(smallTier, L"五笔"), "无词库只出单字，小词库有“五笔”");
        smallTier.Clear();
        table.Lookup(L"aaaa", 4, HfwbLexiconLevel(HFWB_LEXICON_SMALL), &smallTier);
        table.Lookup(L"aaaa", 4, HfwbLexiconLevel(HFWB_LEXICON_MEDIUM), &medium);
        table.Lookup(L"aaaa", 4, HfwbLexiconLevel(HFWB_LEXICON_LARGE), &large);
        Check(!contains(smallTier, L"恭恭敬敬") && contains(medium, L"恭恭敬敬") && !contains(medium, L"茉莉花茶") && contains(large, L"茉莉花茶")
              && smallTier.Count() < medium.Count() && medium.Count() < large.Count(),
              "小、中、大词库依次多出词组");

        // Z 键万能查询：z 代任意字母，带完整编码；名次在前的先列
        std::vector<CHfwbTable::WildcardHit> hits;
        table.LookupWildcard(L"itzu", 4, L'z', HfwbLexiconLevel(HFWB_LEXICON_MEDIUM), 300, &hits);
        bool hasHai = false;
        for (const CHfwbTable::WildcardHit &hit : hits)
        {
            hasHai = hasHai || (hit.length == 1 && hit.text[0] == L'海' && memcmp(hit.code, "itxu", 4) == 0);
        }
        Check(hasHai, "万能键：itzu 查到“海”，标出编码 itxu");
        hits.clear();
        table.LookupWildcard(L"z", 1, L'z', HfwbLexiconLevel(HFWB_LEXICON_MEDIUM), 300, &hits);
        Check(hits.size() >= 25 && hits[0].length == 1 && hits[0].text[0] == L'工' && hits[0].code[0] == 'a' && hits[0].code[1] == 0,
              "万能键：单打 z 先列各键的一级简码（a 工）");
        hits.clear();
        table.LookupWildcard(L"zzzz", 4, L'z', HfwbLexiconLevel(HFWB_LEXICON_MEDIUM), 300, &hits);
        Check(hits.size() == 300, "万能键：zzzz 至多列 300 个");
    }

    // 联想词表
    std::vector<Hfwb::WordRef> words;
    Hfwb::LookupAssociations(L"中", 1, 5, &words);
    bool assocOK = words.size() == 5;
    std::wstring shown;
    for (const auto &w : words)
    {
        assocOK = assocOK && w.length > 1 && w.text[0] == L'中';
        shown += std::wstring(w.text, w.length) + L" ";
    }
    printf("联想 中 → %s\n", Hfwb::WideToUtf8(shown.c_str(), shown.size()).c_str());
    Check(assocOK, "联想词表查“中”");
    words.clear();
    Hfwb::LookupAssociations(L"中国", 2, 3, &words);
    Check(!words.empty() && wcsncmp(words[0].text, L"中国", 2) == 0 && words[0].length > 2, "联想词表查“中国”");
    words.clear();
    Hfwb::LookupAssociations(L"茉莉", 2, 30, &words, HfwbAssocLevel(HFWB_LEXICON_MEDIUM));
    bool mediumHasTea = false;
    for (const auto &w : words) mediumHasTea = mediumHasTea || (w.length == 4 && wcsncmp(w.text, L"茉莉花茶", 4) == 0);
    words.clear();
    Hfwb::LookupAssociations(L"茉莉", 2, 30, &words, HfwbAssocLevel(HFWB_LEXICON_LARGE));
    bool largeHasTea = false;
    for (const auto &w : words) largeHasTea = largeHasTea || (w.length == 4 && wcsncmp(w.text, L"茉莉花茶", 4) == 0);
    Check(!mediumHasTea && largeHasTea, "联想词语按词库档位筛选");
    words.clear();
    Hfwb::LookupAssociations(L"中", 1, 5000, &words, HfwbAssocLevel(HFWB_LEXICON_SMALL));
    size_t smallCount = words.size();
    words.clear();
    Hfwb::LookupAssociations(L"中", 1, 5000, &words, HfwbAssocLevel(HFWB_LEXICON_MEDIUM));
    Check(smallCount > 0 && words.size() > smallCount, "联想词语：小词库比中词库少");

    // 自定义短语
    Hfwb::PhraseSet phrases;
    Hfwb::ParseCustomPhrases(L"# 说明\r\nhfwb 海峰五笔\r\nQM\t孙\\n海峰\r\nbad\r\ntoolong x\r\n  dz   深圳  \r\n", &phrases);
    Check(phrases.byCode.size() == 3, "自定义短语条数");
    Check(phrases.byCode[L"hfwb"].size() == 1 && phrases.byCode[L"hfwb"][0] == L"海峰五笔", "自定义短语 hfwb");
    Check(phrases.byCode[L"qm"].size() == 1 && phrases.byCode[L"qm"][0] == L"孙\n海峰", "自定义短语转义与大写编码");
    Check(phrases.byCode[L"dz"].size() == 1 && phrases.byCode[L"dz"][0] == L"深圳", "自定义短语去掉首尾空白");

    // 调频记录：记两次，再清除
    Hfwb::FrequencyReset();
    Hfwb::FrequencyRecord(L"86", L"wqiy", L"你", 1);
    Hfwb::FrequencyRecord(L"86", L"wqiy", L"你", 1);
    Check(Hfwb::FrequencyCount(L"86", L"wqiy", L"你", 1) == 2, "调频记录两次");
    Check(Hfwb::FrequencyCount(L"98", L"wqiy", L"你", 1) == 0, "86、98 调频记录分开");
    for (int i = 0; i < 3000; i++)
    {
        Hfwb::FrequencyRecord(L"86", L"abcd", L"测试词语", 4);   // 流水满 256 KB 时并入汇总
    }
    Check(Hfwb::FrequencyCount(L"86", L"abcd", L"测试词语", 4) == 3000, "调频记录并入汇总后次数不变");
    for (int i = 0; i < 9; i++)
    {
        Hfwb::FrequencyRecord(L"86", L"agrr", L"薄型气缸", 4);
    }
    for (int i = 0; i < 3; i++)
    {
        Hfwb::FrequencyRecord(L"86", L"agrr", L"菌斑控制", 4);
    }
    CheckRemovedWord();
    Check(Hfwb::FrequencyReset(), "清除调频记录");

    // 书名号的层次：与 macOS 版的自检用同一组用例
    auto marks = [](const WCHAR *keys)
    {
        CPunctuationNestPair pair(L'<', 0x300A, 0x3008, L'>', 0x300B, 0x3009);
        std::wstring out;
        for (; *keys; keys++)
        {
            out.push_back(pair.Next(*keys));
        }
        return out;
    };
    const struct { const WCHAR *keys; const WCHAR *want; } titles[] = {
        { L"<>", L"《》" }, { L"<<>>", L"《〈〉》" }, { L"<<<>>>", L"《〈〈〉〉》" }, { L"><<>>", L"》《〈〉》" }, { L"<><>", L"《》《》" } };
    for (const auto &t : titles)
    {
        std::wstring got = marks(t.keys);
        char what[160];
        sprintf_s(what, "书名号的层次：%s 出 %s", Hfwb::WideToUtf8(t.keys, wcslen(t.keys)).c_str(), Hfwb::WideToUtf8(got.c_str(), got.size()).c_str());
        Check(got == t.want, what);
    }

    // 数字后的句号、逗号、冒号保持英文：程序交键的几种办法都要认得出前面是数字。
    // 每种办法打 1、9、句点、6、句点、句点：头两个句点前面是数字，第三个不是
    const struct { int asks; bool always; const char *name; } routes[] = {
        { 1, false, "先问，说不收就不再交来" }, { 1, true, "问过以后，说了不收照样交来" }, { 2, false, "连问两声" },
        { 2, true, "连问两声，照样交来" }, { 0, true, "不问就交来" } };
    for (const auto &route : routes)
    {
        CDigitMemory memory;
        std::string seen;
        for (const char *key = "19.6.."; *key; key++)
        {
            bool isPoint = *key == '.';
            WPARAM vk = isPoint ? VK_OEM_PERIOD : *key;
            BOOL isEaten = FALSE;
            bool after = false, first = true, steady = true;
            auto press = [&](BOOL isAsking)
            {
                memory.KeyDown(vk, 1, isAsking);
                isEaten = isPoint && !memory.AfterDigit();
                memory.Typed(!isPoint);
                steady = steady && (first || after == (memory.AfterDigit() != FALSE));
                after = memory.AfterDigit() != FALSE;
                first = false;
            };
            for (int i = 0; i < route.asks; i++)
            {
                press(TRUE);
            }
            if (isEaten || route.always)
            {
                press(FALSE);
            }
            memory.KeyUp(vk);
            seen += !steady ? '?' : isPoint ? (after ? '.' : 'o') : *key;
        }
        char what[200];
        sprintf_s(what, "数字后的句点（%s）：19.6.. 出 %s", route.name, seen.c_str());
        Check(seen == "19.6.o", what);
    }

    // 设置
    HfwbSettings defaults;
    HfwbSettingsDefaults(&defaults);
    Check(defaults.adjustFrequency == 1 && defaults.pageSize == 5 && defaults.fontSize == 16 && defaults.switchKey == HFWB_SWITCH_SHIFT
          && defaults.halfWidthPunctuation == 0 && defaults.customPhrases == 1 && defaults.associations == 0
          && defaults.wildcardZ == 1 && defaults.scheme == HFWB_SCHEME_86 && defaults.lexicon == HFWB_LEXICON_MEDIUM,
          "设置默认值");
    Check(!HfwbSettingsSetDWORD(HFWB_S_PAGESIZE, 12), "每页个数越界不写");
    Check(!HfwbSettingsSetDWORD(HFWB_S_FONTSIZE, 17), "字号不在可选值里不写");

    // 候选窗外观
    std::vector<Sample> five = { { L"海峰", nullptr }, { L"海", nullptr }, { L"浊", nullptr }, { L"潮流", nullptr }, { L"海峰五笔", nullptr } };
    std::vector<Sample> hints = { { L"一", nullptr }, { L"五", L"g" }, { L"于", L"f" }, { L"天", L"d" }, { L"王", L"s" } };
    std::vector<Sample> rare = { { L"\xD840\xDC00", nullptr }, { L"\xD86E\xDC34", nullptr }, { L"龘", nullptr } };
    HfwbSettings light = defaults;
    light.theme = HFWB_THEME_LIGHT;
    HfwbSettings dark = defaults;
    dark.theme = HFWB_THEME_DARK;
    HfwbSettings vertical = light;
    vertical.vertical = 1;
    HfwbSettings big = light;
    big.fontSize = 22;
    RenderShot(dir, L"horizontal_light", light, 96, five, 0, FALSE, TRUE, -1);
    RenderShot(dir, L"horizontal_dark", dark, 96, five, 1, TRUE, TRUE, 3);
    RenderShot(dir, L"horizontal_150", light, 144, five, 0, FALSE, TRUE, -1);
    RenderShot(dir, L"vertical_light", vertical, 96, five, 2, TRUE, TRUE, -1);
    RenderShot(dir, L"hints_light", light, 96, hints, 0, FALSE, TRUE, -1);
    RenderShot(dir, L"rare_big", big, 96, rare, 0, FALSE, FALSE, -1);

    CoUninitialize();
    printf("%s：%d 项失败\n", g_failures ? "自检未通过" : "自检通过", g_failures);
    return g_failures ? 1 : 0;
}
