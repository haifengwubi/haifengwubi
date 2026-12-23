# 海峰五笔 Windows 输入法（TSF 文本服务）
#   cmake -S platforms/windows/tsf -B build/windows/x64 -A x64
#   cmake --build build/windows/x64 --config Release
# Arm 版 Windows 用 Arm64X 文件（Arm64 程序与 x64 程序共用一个 DLL），分两步构建，见 arm64x.cmake：
#   cmake -S platforms/windows/tsf -B build/windows/arm64 -A ARM64 -DBUILD_AS_ARM64X=ARM64
#   cmake --build build/windows/arm64 --config Release
#   cmake -S platforms/windows/tsf -B build/windows/arm64ec -A ARM64EC -DBUILD_AS_ARM64X=ARM64EC
#   cmake --build build/windows/arm64ec --config Release --target HaifengWubi
cmake_minimum_required(VERSION 3.20)
project(HaifengWubi LANGUAGES CXX RC)

# 版本号取自仓库根目录的 VERSION
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../../../VERSION" HFWB_VERSION_LINES)
list(GET HFWB_VERSION_LINES 0 HFWB_VERSION)
string(REPLACE "." "," HFWB_VERSION_COMMA "${HFWB_VERSION}")

# 版本不变、只重打 Windows 安装包时，../RESPIN 写成“版本:打包号”，打包号从 2 起；版本一换，自动作废（见 RELEASING.md）。
# 重打过的，版本显示成 10.0.1-2，文件版本的第四位也是打包号
file(STRINGS "${CMAKE_CURRENT_SOURCE_DIR}/../RESPIN" HFWB_RESPIN LIMIT_COUNT 1)
string(REGEX REPLACE ":.*" "" HFWB_RESPIN_VERSION "${HFWB_RESPIN}")
string(REGEX REPLACE ".*:" "" HFWB_RESPIN_NUMBER "${HFWB_RESPIN}")
if("${HFWB_RESPIN_VERSION}" STREQUAL "${HFWB_VERSION}")
    set(HFWB_VERSION_COMMA "${HFWB_VERSION_COMMA},${HFWB_RESPIN_NUMBER}")
    set(HFWB_VERSION "${HFWB_VERSION}-${HFWB_RESPIN_NUMBER}")
else()
    set(HFWB_VERSION_COMMA "${HFWB_VERSION_COMMA},0")
endif()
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

# 安装时把“海峰五笔”加进用户的键盘列表（已在列表里就不动）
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

# 载入测试：装好后分别以 x86、x64、Arm64 版运行，检查各类程序里输入法能否载入、激活（CI 用，不随安装包发布）
add_executable(hfwb-loadtest test/loadtest.cpp)
target_compile_definitions(hfwb-loadtest PRIVATE UNICODE _UNICODE NDEBUG)
target_compile_options(hfwb-loadtest PRIVATE /utf-8 /W3 /EHsc)
target_link_libraries(hfwb-loadtest PRIVATE ole32 oleaut32 uuid)

# 打字测试：装好后运行，把按键交给输入法，核对上屏的字（CI 用，不随安装包发布）
add_executable(hfwb-typetest test/typetest.cpp)
target_compile_definitions(hfwb-typetest PRIVATE UNICODE _UNICODE NDEBUG)
target_compile_options(hfwb-typetest PRIVATE /utf-8 /W3 /EHsc)
target_link_libraries(hfwb-typetest PRIVATE ole32 oleaut32 uuid user32 advapi32)

if(DEFINED BUILD_AS_ARM64X)
    set(ARM64X_TARGETS HaifengWubi)
    include("${CMAKE_CURRENT_SOURCE_DIR}/arm64x.cmake")
endif()
