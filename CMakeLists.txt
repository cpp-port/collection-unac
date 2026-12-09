cmake_minimum_required(VERSION 3.24)
project(unac_external LANGUAGES C)
include(ExternalProject)
include(ProcessorCount)

if(NOT WIN32 OR CMAKE_CONFIGURATION_TYPES)
    message(FATAL_ERROR "Use Windows with a single-configuration generator (Ninja) and separate Debug/Release directories")
endif()
if(NOT CMAKE_BUILD_TYPE)
    set(CMAKE_BUILD_TYPE Release CACHE STRING "unac configuration" FORCE)
endif()
if(NOT CMAKE_BUILD_TYPE MATCHES "^(Debug|Release|RelWithDebInfo|MinSizeRel)$")
    message(FATAL_ERROR "Unsupported CMAKE_BUILD_TYPE: ${CMAKE_BUILD_TYPE}")
endif()

option(__REACTOS__ "Target Windows XP/ReactOS" OFF)
if(__REACTOS__)
    if(NOT MINGW OR NOT CMAKE_SIZEOF_VOID_P EQUAL 4)
        message(FATAL_ERROR "XP requires 32-bit MinGW targeting MSVCRT, without UCRT")
    endif()
    include(CheckCSourceCompiles)
    check_c_source_compiles("#include <_mingw.h>\n#ifdef _UCRT\n#error UCRT is unavailable on XP\n#endif\nint main(void) { return 0; }" UNAC_XP_MSVCRT_TOOLCHAIN)
    if(NOT UNAC_XP_MSVCRT_TOOLCHAIN)
        message(FATAL_ERROR "The XP toolchain must use MSVCRT, not UCRT")
    endif()
    set(profile xp)
else()
    if(NOT MSVC AND NOT MINGW)
        message(FATAL_ERROR "Supported Windows compilers: MSVC and MinGW")
    endif()
    set(profile windows)
endif()

set(UNAC_VERSION "1.8.0" CACHE STRING "Pinned unac release")
set(UNAC_SHA256 "" CACHE STRING "SHA256 for a custom release")
set(UNAC_URL "" CACHE STRING "Optional archive URL or local file")
set(UNAC_SOURCE_DIR "" CACHE PATH "Optional existing unmodified sources")
set(UNAC_INSTALL_DIR "${CMAKE_CURRENT_BINARY_DIR}/install" CACHE PATH "Installed unac SDK")

ProcessorCount(default_jobs)
if(NOT default_jobs)
    set(default_jobs 4)
endif()
set(UNAC_JOBS "${default_jobs}" CACHE STRING "Parallel build jobs")
if(NOT UNAC_JOBS MATCHES "^[1-9][0-9]*$")
    message(FATAL_ERROR "UNAC_JOBS must be positive")
endif()

get_filename_component(UNAC_INSTALL_DIR "${UNAC_INSTALL_DIR}" ABSOLUTE)

set(hash_1.8.0 29d316e5b74615d49237556929e95e0d68c4b77a0a0cfc346dc61cf0684b90bf)
if(UNAC_SHA256)
    set(archive_hash "${UNAC_SHA256}")
else()
    set(archive_hash "${hash_${UNAC_VERSION}}")
endif()
if(NOT archive_hash AND NOT UNAC_SOURCE_DIR)
    message(FATAL_ERROR "Supply UNAC_SHA256 for unlisted releases")
endif()

if(CMAKE_C_COMPILER_ARCHITECTURE_ID STREQUAL "ARM64")
    set(target_arch arm64)
elseif(CMAKE_SIZEOF_VOID_P EQUAL 8)
    set(target_arch x64)
else()
    set(target_arch Win32)
endif()

if(MSVC)
    set(toolchain_name msvc)
else()
    set(toolchain_name mingw)
endif()

get_filename_component(default_external_root
    "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/external_build" ABSOLUTE)
set(EXTERNAL_BUILD_ROOT "${default_external_root}" CACHE PATH "Shared external_build root")
get_filename_component(EXTERNAL_BUILD_ROOT "${EXTERNAL_BUILD_ROOT}" ABSOLUTE)

if(DEFINED EXTERNAL_BUILD_HEADER_STORAGE_ROOT)
    set(storage_root "${EXTERNAL_BUILD_HEADER_STORAGE_ROOT}")
else()
    get_filename_component(storage_root
        "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/storage-windows" ABSOLUTE)
endif()
set(UNAC_ICONV_ROOT "${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}" CACHE PATH "Staged iconv profile")
set(UNAC_ICONV_INCLUDE_DIR "${UNAC_ICONV_ROOT}/include" CACHE PATH "Directory containing iconv.h")
if(MSVC)
    set(iconv_import_name iconv.lib)
else()
    set(iconv_import_name libiconv.dll.a)
endif()
find_file(UNAC_ICONV_LIBRARY NAMES "${iconv_import_name}"
    PATHS "${UNAC_ICONV_ROOT}/library" "${UNAC_ICONV_ROOT}/third/library" NO_DEFAULT_PATH)
if(NOT EXISTS "${UNAC_ICONV_INCLUDE_DIR}/iconv.h" OR NOT UNAC_ICONV_LIBRARY)
    message(FATAL_ERROR "unac requires staged port/base/iconv for ${target_arch}/${CMAKE_BUILD_TYPE}; set UNAC_ICONV_ROOT, UNAC_ICONV_INCLUDE_DIR and UNAC_ICONV_LIBRARY if needed")
endif()

set(build_root "${EXTERNAL_BUILD_ROOT}/.build/unac/${toolchain_name}/${target_arch}/${CMAKE_BUILD_TYPE}")
set(settings "${CMAKE_CURRENT_BINARY_DIR}/unac-settings.cmake")
set(settings_content "# Generated unac settings\n")
foreach(name IN ITEMS CMAKE_C_COMPILER CMAKE_RC_COMPILER CMAKE_MAKE_PROGRAM
        CMAKE_SIZEOF_VOID_P CMAKE_C_COMPILER_ARCHITECTURE_ID CMAKE_BUILD_TYPE
        MSVC MINGW __REACTOS__ UNAC_VERSION UNAC_INSTALL_DIR UNAC_JOBS
        UNAC_ICONV_INCLUDE_DIR UNAC_ICONV_LIBRARY)
    string(APPEND settings_content "set(${name} [==[${${name}}]==])\n")
endforeach()
file(CONFIGURE OUTPUT "${settings}" CONTENT "${settings_content}" @ONLY)

if(UNAC_SOURCE_DIR)
    if(NOT EXISTS "${UNAC_SOURCE_DIR}/unac.h" OR NOT EXISTS "${UNAC_SOURCE_DIR}/unac.c")
        message(FATAL_ERROR "UNAC_SOURCE_DIR must contain unac sources")
    endif()
    set(source_arguments SOURCE_DIR "${UNAC_SOURCE_DIR}" DOWNLOAD_COMMAND "")
else()
    if(UNAC_URL)
        set(download_url "${UNAC_URL}")
    else()
        set(download_url "https://deb.debian.org/debian/pool/main/u/unac/unac_${UNAC_VERSION}.orig.tar.gz")
    endif()
    set(source_arguments
        SOURCE_DIR "${EXTERNAL_BUILD_ROOT}/unac"
        DOWNLOAD_DIR "${EXTERNAL_BUILD_ROOT}/.downloads/unac"
        URL "${download_url}"
        URL_HASH "SHA256=${archive_hash}"
        DOWNLOAD_EXTRACT_TIMESTAMP TRUE)
endif()

file(MAKE_DIRECTORY "${UNAC_INSTALL_DIR}/include")
if(MSVC)
    set(implib "${UNAC_INSTALL_DIR}/lib/unac.lib")
else()
    set(implib "${UNAC_INSTALL_DIR}/lib/libunac.dll.a")
endif()
set(dll "${UNAC_INSTALL_DIR}/bin/unac.dll")

add_library(unac SHARED IMPORTED GLOBAL)
set_target_properties(unac PROPERTIES
    IMPORTED_IMPLIB "${implib}"
    IMPORTED_LOCATION "${dll}"
    INTERFACE_INCLUDE_DIRECTORIES "${UNAC_INSTALL_DIR}/include"
    IMPORTED_NO_SYSTEM TRUE)
add_library(Unac::Unac ALIAS unac)

ExternalProject_Add(unac_build ${source_arguments}
    PREFIX "${build_root}"
    BINARY_DIR "${build_root}/build"
    CONFIGURE_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DSOURCE_DIR=<SOURCE_DIR>" "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=configure
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=build
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    INSTALL_COMMAND "${CMAKE_COMMAND}" "-DSETTINGS_FILE=${settings}"
        "-DBINARY_DIR=<BINARY_DIR>" -DPHASE=install
        -P "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake"
    BUILD_BYPRODUCTS "${implib}" "${dll}"
    LOG_DOWNLOAD ON LOG_CONFIGURE ON LOG_BUILD ON LOG_INSTALL ON LOG_OUTPUT_ON_FAILURE ON)

ExternalProject_Add_StepDependencies(unac_build configure "${settings}"
    "${CMAKE_CURRENT_SOURCE_DIR}/configure.cmake")

if(DEFINED EXTERNAL_BUILD_HEADER_STORAGE_ROOT)
    set(storage_root "${EXTERNAL_BUILD_HEADER_STORAGE_ROOT}")
else()
    get_filename_component(storage_root
        "${CMAKE_CURRENT_SOURCE_DIR}/../../../../operating_system/storage-windows" ABSOLUTE)
endif()

ExternalProject_Add_Step(unac_build stage_outputs
    COMMAND "${CMAKE_COMMAND}"
        "-DSDK_DIR=${UNAC_INSTALL_DIR}"
        "-DSTORAGE_PROFILE_DIR=${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}"
        "-DMSVC=${MSVC}"
        -P "${CMAKE_CURRENT_SOURCE_DIR}/stage-outputs.cmake"
    DEPENDEES install
    ALWAYS TRUE
    COMMENT "Staging unac outputs into ${storage_root}/${target_arch}/${CMAKE_BUILD_TYPE}")

add_dependencies(unac unac_build)
message(STATUS "unac ${UNAC_VERSION}: ${profile}, ${target_arch}, ${CMAKE_BUILD_TYPE}, install=${UNAC_INSTALL_DIR}")
