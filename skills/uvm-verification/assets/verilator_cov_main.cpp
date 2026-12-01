// verilator_cov_main.cpp — Verilator main that writes code coverage.
// `verilator --binary` (5.0x) does not save coverage; build with this instead:
//   verilator --cc --exe --build --timing --coverage-line --coverage-toggle \
//     --coverage-user -CFLAGS -DVM_TOP_NAME=Vtb --top-module tb \
//     verilator_cov_main.cpp <files>
// Plusarg: +cov_file=<path> (default coverage.dat). Merge seeds with
//   verilator_coverage -write merged.dat cov_*.dat
#include <memory>
#include <string>
#include "verilated.h"
#include "verilated_cov.h"
#include VM_TOP_HEADER

int main(int argc, char** argv) {
    const std::unique_ptr<VerilatedContext> ctx{new VerilatedContext};
    ctx->commandArgs(argc, argv);
#if VM_TRACE
    ctx->traceEverOn(true);  // $dumpvars needs this (build with --trace)
#endif
    const std::unique_ptr<VM_TOP> top{new VM_TOP{ctx.get()}};
    while (!ctx->gotFinish()) {
        top->eval();
        if (!top->eventsPending()) break;
        ctx->time(top->nextTimeSlot());
    }
    top->final();
    const char* arg = ctx->commandArgsPlusMatch("cov_file=");
    std::string path = (arg && *arg) ? std::string(arg).substr(10) : "coverage.dat";
    ctx->coveragep()->write(path.c_str());
    return 0;
}
