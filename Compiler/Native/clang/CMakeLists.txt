# The C++ compiler of Compile: Clang and its linker lld-link for x86, as one small dll. Built by build-clang.ps1.
include_directories(${LLVM_EXTERNAL_CLANG_SOURCE_DIR}/include ${LLVM_BINARY_DIR}/tools/clang/include ${LLVM_EXTERNAL_LLD_SOURCE_DIR}/include)
add_llvm_library(ahkcc SHARED ahkcc.cpp
	LINK_COMPONENTS Support Option MC Object X86 Passes TargetParser
	LINK_LIBS clangBasic clangFrontend clangDriver clangCodeGen clangFrontendTool lldCOFF lldCommon)
