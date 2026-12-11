SIM ?= icarus
TOPLEVEL_LANG := verilog
TOPLEVEL := axis_fifo
MODULE := axis_fifo_tb

VERILOG_SOURCES := src/fifo.sv src/axis_fifo.sv
SIM_BUILD := build
COCOTB_RESULTS_FILE := build/results.xml

include $(shell cocotb-config --makefiles)/Makefile.sim
