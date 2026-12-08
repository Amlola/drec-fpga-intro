TOP_TB_NAME := sa_flow_tb

TB_LIST := src/sa_flow_tb.sv

RTL_LIST := \
	src/sa_flow_ctl.sv \
	src/fifo.sv \
	src/credit_cnt.sv \
	src/pe.sv \
	src/sr.sv \
	src/sa_core.sv \
	src/sa_top.sv \
	src/delay_line.sv

VCD_FILE := dump.vcd

ifeq ($(GUI), 1)
VSIM_FLAGS :=
else
VSIM_FLAGS := -c -do 'vcd file $(VCD_FILE); vcd add -r /$(TOP_TB_NAME)/*; run -all'
endif

vsim: $(TB_LIST) $(RTL_LIST)
	vlog $^
	vsim work.$(TOP_TB_NAME) $(VSIM_FLAGS) $(VSIM_LIBS)

verilator: $(TB_LIST) $(RTL_LIST)
	verilator --binary --top-module $(TOP_TB_NAME) -Wno-fatal $^
	./obj_dir/V$(TOP_TB_NAME)

sim: $(TB_LIST) $(RTL_LIST)
	mkdir -p build
	iverilog -g2012 -s $(TOP_TB_NAME) -o build/$(TOP_TB_NAME) $^
	vvp build/$(TOP_TB_NAME)

lint: $(RTL_LIST) 
	verilator --lint-only $^

clean:
	rm -rf transcript work obj_dir build/$(TOP_TB_NAME)

waves: $(VCD_FILE)
	gtkwave $(VCD_FILE) &

.PHONY: clean verilator sim waves vsim
