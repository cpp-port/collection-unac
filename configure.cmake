include("${SETTINGS_FILE}")

if(PHASE STREQUAL "configure")
    set(driver_dir "${BINARY_DIR}/driver")
    file(MAKE_DIRECTORY "${driver_dir}")
    file(WRITE "${driver_dir}/CMakeLists.txt" [=[
cmake_minimum_required(VERSION 3.24)
project(unac LANGUAGES C)
set(UNAC_SRC "" CACHE PATH "Verified upstream unac sources")
set(UNAC_VERSION "" CACHE STRING "Upstream version")
set(UNAC_ICONV_INCLUDE_DIR "" CACHE PATH "Staged iconv headers")
set(UNAC_ICONV_LIBRARY "" CACHE FILEPATH "Staged iconv import library")
option(__REACTOS__ "Target Windows XP/ReactOS" OFF)
# Upstream 1.8.0 passes int* to convert(..., size_t*) in unac_string.
# Correct the generated build copy, preserving the verified source tree.
file(READ "${UNAC_SRC}/unac.c" adapted_source)
foreach(variable IN ITEMS utf16_length utf16_unaccented_length)
    string(FIND "${adapted_source}" "int ${variable} = 0;" position)
    if(position LESS 0)
        message(FATAL_ERROR "Unsupported unac source: missing ${variable} declaration")
    endif()
    string(REPLACE "int ${variable} = 0;" "size_t ${variable} = 0;"
        adapted_source "${adapted_source}")
endforeach()
file(WRITE "${CMAKE_CURRENT_BINARY_DIR}/unac-adapted.c" "${adapted_source}")
add_library(unac SHARED "${CMAKE_CURRENT_BINARY_DIR}/unac-adapted.c")
target_include_directories(unac PRIVATE "${UNAC_SRC}" "${UNAC_ICONV_INCLUDE_DIR}")
target_link_libraries(unac PRIVATE "${UNAC_ICONV_LIBRARY}")
target_compile_definitions(unac PRIVATE HAVE_VSNPRINTF
    "UNAC_VERSION=\"${UNAC_VERSION}\"" _CRT_SECURE_NO_WARNINGS)
if(__REACTOS__)
    target_compile_definitions(unac PRIVATE __REACTOS__ _WIN32_WINNT=0x0501
        WINVER=0x0501 __USE_MINGW_ANSI_STDIO=0)
endif()
if(MINGW)
    # The legacy source casts typed pointer addresses in iconv conversions.
    target_compile_options(unac PRIVATE -fno-strict-aliasing)
    target_link_options(unac PRIVATE -static-libgcc)
endif()
set_target_properties(unac PROPERTIES
    OUTPUT_NAME unac RUNTIME_OUTPUT_NAME unac ARCHIVE_OUTPUT_NAME unac
    PDB_NAME unac PREFIX "" SUFFIX ".dll"
    DEBUG_POSTFIX "" RELEASE_POSTFIX "" WINDOWS_EXPORT_ALL_SYMBOLS ON)
install(TARGETS unac RUNTIME DESTINATION bin ARCHIVE DESTINATION lib LIBRARY DESTINATION lib)
install(FILES "${UNAC_SRC}/unac.h" DESTINATION include)
]=])
    set(configure_args -G Ninja
        "-DCMAKE_BUILD_TYPE=${CMAKE_BUILD_TYPE}"
        "-DCMAKE_INSTALL_PREFIX=${UNAC_INSTALL_DIR}"
        "-DUNAC_SRC=${SOURCE_DIR}" "-DUNAC_VERSION=${UNAC_VERSION}"
        "-DUNAC_ICONV_INCLUDE_DIR=${UNAC_ICONV_INCLUDE_DIR}"
        "-DUNAC_ICONV_LIBRARY=${UNAC_ICONV_LIBRARY}"
        "-D__REACTOS__=${__REACTOS__}")
    foreach(name IN ITEMS CMAKE_C_COMPILER CMAKE_RC_COMPILER CMAKE_MAKE_PROGRAM)
        if(${name})
            list(APPEND configure_args "-D${name}=${${name}}")
        endif()
    endforeach()
    if(MSVC)
        if(CMAKE_BUILD_TYPE STREQUAL "Debug")
            list(APPEND configure_args "-DCMAKE_C_FLAGS_DEBUG=/MDd /Zi /Ob0 /Od /RTC1"
                "-DCMAKE_SHARED_LINKER_FLAGS_DEBUG=/DEBUG")
        else()
            list(APPEND configure_args "-DCMAKE_C_FLAGS_RELEASE=/MD /O2 /Ob2 /DNDEBUG")
        endif()
    endif()
    execute_process(COMMAND "${CMAKE_COMMAND}" -S "${driver_dir}" -B "${BINARY_DIR}/out"
        ${configure_args} RESULT_VARIABLE result)
elseif(PHASE STREQUAL "build")
    execute_process(COMMAND "${CMAKE_COMMAND}" --build "${BINARY_DIR}/out"
        --parallel "${UNAC_JOBS}" RESULT_VARIABLE result)
elseif(PHASE STREQUAL "install")
    execute_process(COMMAND "${CMAKE_COMMAND}" --install "${BINARY_DIR}/out"
        RESULT_VARIABLE result)
    if(MSVC AND EXISTS "${BINARY_DIR}/out/unac.pdb")
        file(COPY_FILE "${BINARY_DIR}/out/unac.pdb" "${UNAC_INSTALL_DIR}/bin/unac.pdb")
    endif()
else()
    message(FATAL_ERROR "Unknown PHASE: ${PHASE}")
endif()
if(NOT result EQUAL 0)
    message(FATAL_ERROR "unac ${PHASE} failed with exit code ${result}")
endif()
