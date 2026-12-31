// The C++ compiler of Compile: Clang and its linker (lld-link) as a dll with one function.  Everything else in it is unchanged
// source code of LLVM; see build-clang.ps1 for its version and the settings.
//
//   int AhkCC(const char *args, char *log, int logSize)
//     args: UTF-8, each argument followed by "\n". The first one is "clang" (options as for clang -c) or "lld-link".
//     log: gets the messages, null-terminated and shortened if necessary.  Returns 0 if successful.
#include "clang/Basic/DiagnosticOptions.h"
#include "clang/Driver/Compilation.h"
#include "clang/Driver/Driver.h"
#include "clang/Frontend/CompilerInstance.h"
#include "clang/Frontend/TextDiagnosticPrinter.h"
#include "clang/FrontendTool/Utils.h"
#include "lld/Common/Driver.h"
#include "llvm/Support/TargetSelect.h"
#include "llvm/Support/VirtualFileSystem.h"
#include "llvm/TargetParser/Host.h"

LLD_HAS_DRIVER(coff)

static int Clang(llvm::ArrayRef<const char *> aArgs, llvm::raw_ostream &aLog)
// Does what clang.exe does: the driver makes the detailed options of the compiler out of aArgs, then the compiler runs, but
// in this process.
{
	auto fs = llvm::vfs::getRealFileSystem();
	clang::DiagnosticOptions options;
	auto diags = clang::CompilerInstance::createDiagnostics(*fs, options, new clang::TextDiagnosticPrinter(aLog, options));
	clang::driver::Driver driver(aArgs[0], llvm::sys::getDefaultTargetTriple(), *diags, "clang LLVM compiler", fs);
	std::unique_ptr<clang::driver::Compilation> compilation(driver.BuildCompilation(aArgs));
	if (!compilation || diags->hasErrorOccurred())
		return 1;
	for (auto &job : compilation->getJobs())
	{
		auto invocation = std::make_shared<clang::CompilerInvocation>();
		// The first argument is "-cc1".
		if (!clang::CompilerInvocation::CreateFromArgs(*invocation, llvm::ArrayRef(job.getArguments()).drop_front(), *diags, aArgs[0]))
			return 1;
		invocation->getFrontendOpts().DisableFree = false; // The process goes on.
		invocation->getCodeGenOpts().DisableFree = false;
		clang::CompilerInstance compiler(invocation);
		compiler.setVirtualFileSystem(fs);
		compiler.createDiagnostics(new clang::TextDiagnosticPrinter(aLog, compiler.getDiagnosticOpts()));
		compiler.setVerboseOutputStream(aLog);
		if (!clang::ExecuteCompilerInvocation(&compiler) || compiler.getDiagnostics().hasErrorOccurred())
			return 1;
	}
	return 0;
}

extern "C" __declspec(dllexport) int AhkCC(const char *aArgs, char *aLog, int aLogSize)
{
	static bool initialized = [] {
		LLVMInitializeX86TargetInfo(), LLVMInitializeX86Target(), LLVMInitializeX86TargetMC();
		LLVMInitializeX86AsmPrinter(), LLVMInitializeX86AsmParser();
		return true;
	}();
	std::string text = aArgs, log;
	llvm::SmallVector<const char *, 64> args;
	for (size_t start = 0, end; (end = text.find('\n', start)) != std::string::npos; start = end + 1)
		text[end] = '\0', args.push_back(text.data() + start);
	int result = 1;
	{
		llvm::raw_string_ostream stream(log);
		if (!args.empty() && !strcmp(args[0], "lld-link"))
			result = lld::lldMain(args, stream, stream, {{lld::WinLink, &lld::coff::link}}).retCode;
		else if (!args.empty())
			result = Clang(args, stream);
	}
	if (aLogSize > 0)
	{
		size_t length = std::min(log.size(), (size_t)aLogSize - 1);
		memcpy(aLog, log.data(), length);
		aLog[length] = '\0';
	}
	return result;
}
