SIM ?= icarus
TOPLEVEL_LANG ?= verilog

COMPILE_ARGS += -g2012

VERILOG_SOURCES += $(PWD)/dma_engine.sv

TOPLEVEL = dma_engine
MODULE = test_dma

COCOTB_MAKEFILES = $(shell python3 -m cocotb_tools.config --makefiles)
include $(COCOTB_MAKEFILES)/Makefile.sim
