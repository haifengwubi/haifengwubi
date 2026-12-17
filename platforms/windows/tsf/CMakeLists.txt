# 海峰五笔 Windows 输入法（TSF 文本服务）
#   cmake -S platforms/windows/tsf -B build/windows/x64 -A x64
#   cmake --build build/windows/x64 --config Release
cmake_minimum_required(VERSION 3.20)
project(HaifengWubi LANGUAGES CXX RC)

# 版本号取自仓库根目录的 VERSION
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../../../VERSION" HFWB_VERSION_LINES)
list(GET HFWB_VERSION_LINES 0 HFWB_VERSION)
string(REPLACE "." "," HFWB_VERSION_COMMA "${HFWB_VERSION}")
set(HFWB_VERSION_COMMA "${HFWB_VERSION_COMMA},0")
configure_file(hfwb_version.h.in "${CMAKE_CURRENT_BINARY_DIR}/hfwb_version.h" @ONLY)

# 静态链接 C 运行库：输入法 DLL 会被载入各种程序，不能依赖目标机器装了 VC 运行库
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

set(SOURCES
    ActiveLanguageProfileNotifySink.cpp BaseDictionaryEngine.cpp BaseWindow.cpp
    CandidateListUIPresenter.cpp CandidateRenderer.cpp CandidateWindow.cpp Compartment.cpp Composition.cpp
    CompositionProcessorEngine.cpp DictionaryParser.cpp DictionarySearch.cpp DisplayAttribute.cpp
    DisplayAttributeInfo.cpp DisplayAttributeProvider.cpp DllMain.cpp EditSession.cpp EndComposition.cpp
    EnumDisplayAttributeInfo.cpp EnumTfCandidates.cpp File.cpp FileMapping.cpp FunctionProviderSink.cpp
    GetTextExtentEditSession.cpp Globals.cpp HfwbData.cpp HfwbSettings.cpp HfwbTable.cpp KeyEventSink.cpp
    KeyHandler.cpp KeyHandlerEditSession.cpp KeyStateCategory.cpp LangBarMenu.cpp LanguageBar.cpp RegKey.cpp
    Register.cpp SampleIME.cpp SampleIMEBaseStructure.cpp SearchCandidateProvider.cpp Server.cpp
    StartComposition.cpp TableDictionaryEngine.cpp TextEditSink.cpp TfInputProcessorProfile.cpp
    TfTextLayoutSink.cpp ThreadFocusSink.cpp ThreadMgrEventSink.cpp TipCandidateList.cpp
    TipCandidateString.cpp
)

add_library(HaifengWubi SHARED ${SOURCES} HaifengWubi.rc HaifengWubi.def)
target_include_directories(HaifengWubi PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_definitions(HaifengWubi PRIVATE UNICODE _UNICODE _WINDOWS _USRDLL NDEBUG)
target_compile_options(HaifengWubi PRIVATE /utf-8 /W3 /EHsc /GS /wd4996)
# 候选窗用 Direct2D、DirectWrite 绘制，圆角与边框色交给 DWM
target_link_libraries(HaifengWubi PRIVATE shlwapi advapi32 user32 gdi32 ole32 oleaut32 uuid imm32 shell32 d2d1 dwrite dwmapi)
set_property(TARGET HaifengWubi APPEND_STRING PROPERTY LINK_FLAGS " /DYNAMICBASE /NXCOMPAT")

# 安装时把两个键盘配置加进用户的键盘列表
add_executable(hfwb-setup hfwb-setup.cpp)
target_compile_definitions(hfwb-setup PRIVATE UNICODE _UNICODE)
target_compile_options(hfwb-setup PRIVATE /utf-8 /W3)
set_target_properties(hfwb-setup PROPERTIES LINK_FLAGS "/SUBSYSTEM:CONSOLE")

# 设置程序：外观、输入、五笔、词库四页，与输入法共用设置和数据代码
add_executable(hfwb-settings WIN32 settings/SettingsApp.cpp settings/settings.rc settings/settings.manifest
    HfwbSettings.cpp HfwbData.cpp)
target_include_directories(hfwb-settings PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_SOURCE_DIR}/settings" "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_definitions(hfwb-settings PRIVATE UNICODE _UNICODE NDEBUG)
target_compile_options(hfwb-settings PRIVATE /utf-8 /W3 /EHsc /wd4996)
target_link_libraries(hfwb-settings PRIVATE comctl32 shell32 ole32 advapi32 user32 gdi32)

# 自检：附加数据、设置、候选窗排版与绘制（构建时运行，不随安装包发布）
add_executable(hfwb-selftest test/selftest.cpp CandidateRenderer.cpp HfwbSettings.cpp HfwbData.cpp HfwbTable.cpp
    SampleIMEBaseStructure.cpp)
target_include_directories(hfwb-selftest PRIVATE "${CMAKE_CURRENT_SOURCE_DIR}" "${CMAKE_CURRENT_BINARY_DIR}")
target_compile_definitions(hfwb-selftest PRIVATE UNICODE _UNICODE NDEBUG)
target_compile_options(hfwb-selftest PRIVATE /utf-8 /W3 /EHsc /wd4996)
target_link_libraries(hfwb-selftest PRIVATE d2d1 dwrite shell32 ole32 advapi32 user32 gdi32)
