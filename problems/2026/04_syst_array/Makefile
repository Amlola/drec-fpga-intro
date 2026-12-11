SIM ?= icarus
TOPLEVEL_LANG := verilog
TOPLEVEL := sa_flow_ctl
MODULE := sa_flow_ctl_tb

VERILOG_SOURCES := \
	sa/pe.sv \
	sa/sr.sv \
	sa/delay_line.sv \
	sa/sa_core.sv \
	sa/sa_top.sv \
	flow_ctl/fifo.sv \
	flow_ctl/credit_cnt.sv \
	sa_flow_ctl.sv
SIM_BUILD := build
COCOTB_RESULTS_FILE := build/results.xml

include $(shell cocotb-config --makefiles)/Makefile.sim
