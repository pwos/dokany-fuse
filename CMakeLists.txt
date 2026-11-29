# Builds the Dokany FUSE library (dokan_fuse) with MSVC from the upstream source in cloned/.
# Run build.ps1: it clones and patches the source first.
cmake_minimum_required(VERSION 3.20)
project(dokany_fuse LANGUAGES C CXX RC)

set(DOKANY_SOURCE_DIR "${CMAKE_CURRENT_SOURCE_DIR}/cloned" CACHE PATH "Dokany source tree")
set(FUSE_DIR "${DOKANY_SOURCE_DIR}/dokan_fuse")

if(NOT MSVC OR NOT CMAKE_SIZEOF_VOID_P EQUAL 8)
    message(FATAL_ERROR "Only 64-bit MSVC builds are supported.")
endif()
if(NOT EXISTS "${FUSE_DIR}/src/fusemain.cpp")
    message(FATAL_ERROR "No Dokany source in ${DOKANY_SOURCE_DIR}. Run build.ps1.")
endif()

# The DLL name differs from the original dokanfuse2.dll, so a program linked with this build can never load
# the installed library from System32 by mistake.
set(DLL_NAME dokanfuse2-patched)

# static C++ runtime
set(CMAKE_MSVC_RUNTIME_LIBRARY "MultiThreaded$<$<CONFIG:Debug>:Debug>")

# The upstream .def file names the library (LIBRARY dokanfuse2). That name ends up in the import library,
# so changing the output file name is not enough: generate a copy with the new name.
set(UPSTREAM_DEF "${FUSE_DIR}/src/dokanfuse.def")
set(RENAMED_DEF "${CMAKE_CURRENT_BINARY_DIR}/${DLL_NAME}.def")
file(READ "${UPSTREAM_DEF}" def_text)
string(REGEX REPLACE "LIBRARY[ \t]+dokanfuse2" "LIBRARY\t${DLL_NAME}" renamed_def_text "${def_text}")
if(renamed_def_text STREQUAL def_text)
    message(FATAL_ERROR "'LIBRARY dokanfuse2' not found in ${UPSTREAM_DEF}.")
endif()
file(CONFIGURE OUTPUT "${RENAMED_DEF}" CONTENT "${renamed_def_text}" @ONLY)
set_property(DIRECTORY APPEND PROPERTY CMAKE_CONFIGURE_DEPENDS "${UPSTREAM_DEF}")

add_library(dokanfuse SHARED
    "${FUSE_DIR}/src/dokanfuse.cpp"
    "${FUSE_DIR}/src/fusemain.cpp"
    "${FUSE_DIR}/src/utils.cpp"
    "${FUSE_DIR}/src/fuse_helpers.c"
    "${FUSE_DIR}/src/fuse_opt.c"
    "${FUSE_DIR}/src/dokanfuse.rc"
    "${RENAMED_DEF}"
)
set_target_properties(dokanfuse PROPERTIES OUTPUT_NAME ${DLL_NAME})
target_include_directories(dokanfuse PRIVATE "${DOKANY_SOURCE_DIR}/sys" "${FUSE_DIR}/include" "${FUSE_DIR}/src")
# the same definitions as in upstream dokan_fuse.vcxproj
target_compile_definitions(dokanfuse PRIVATE
    FUSE_USE_VERSION=27 _FILE_OFFSET_BITS=64 fuse_EXPORTS _CRT_SECURE_NO_WARNINGS UNICODE _UNICODE)
# PDB also for Release. /PDBALTPATH keeps the full path of the PDB on the build machine out of the DLL.
# No dokan2.lib: dokan2.dll is loaded at run time (LoadLibraryW in dokanfuse.cpp).
target_compile_options(dokanfuse PRIVATE "$<$<COMPILE_LANGUAGE:C,CXX>:/Zi>")
target_link_options(dokanfuse PRIVATE /DEBUG /OPT:REF /OPT:ICF "/PDBALTPATH:${DLL_NAME}.pdb")

# Output: the same header layout as in the Dokany SDK (include/fuse.h and include/fuse/)
install(TARGETS dokanfuse RUNTIME DESTINATION bin ARCHIVE DESTINATION lib)
install(FILES $<TARGET_PDB_FILE:dokanfuse> DESTINATION bin)
install(FILES "${FUSE_DIR}/include/old/fuse.h" DESTINATION include)
install(FILES
    "${FUSE_DIR}/include/fuse.h"
    "${FUSE_DIR}/include/fuse_common.h"
    "${FUSE_DIR}/include/fuse_opt.h"
    "${FUSE_DIR}/include/fuse_sem_fix.h"
    "${FUSE_DIR}/include/fuse_win.h"
    "${FUSE_DIR}/include/utils.h"
    DESTINATION include/fuse)
install(FILES
    "${CMAKE_CURRENT_SOURCE_DIR}/COPYING"
    "${CMAKE_CURRENT_SOURCE_DIR}/COPYING.LESSER"
    "${DOKANY_SOURCE_DIR}/license.lgpl.txt"
    DESTINATION licenses)
