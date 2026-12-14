SIM ?= icarus
TOPLEVEL_LANG := verilog
TOPLEVEL := sa_accel
MODULE := sa_accel_tb

VERILOG_SOURCES := \
	sa/pe.sv \
	sa/sr.sv \
	sa/delay_line.sv \
	sa/sa_core.sv \
	sa/sa_top.sv \
	flow_ctl/fifo.sv \
	flow_ctl/credit_cnt.sv \
	sa_flow_ctl.sv \
	addr_gen.sv \
	sa_axi.sv \
	axil2reg_rd.sv \
	axil2reg_wr.sv \
	axil2reg.sv \
	sa_accel.sv
SIM_BUILD := build
COCOTB_RESULTS_FILE := build/results.xml

include $(shell cocotb-config --makefiles)/Makefile.sim
