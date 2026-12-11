from itertools import cycle

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge
from cocotbext.axi import AxiStreamBus, AxiStreamSink, AxiStreamSource


async def setup(dut):
    dut.rst_n.setimmediatevalue(0)
    tx = AxiStreamSource(AxiStreamBus.from_prefix(dut, "s_axis"), dut.clk,
                         dut.rst_n, reset_active_level=False)
    rx = AxiStreamSink(AxiStreamBus.from_prefix(dut, "m_axis"), dut.clk,
                       dut.rst_n, reset_active_level=False)
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await ClockCycles(dut.clk, 3)
    assert dut.m_axis_tvalid.value == 0
    dut.rst_n.value = 1
    await FallingEdge(dut.clk)
    assert dut.m_axis_tvalid.value == 0
    assert dut.s_axis_tready.value == 1
    return tx, rx


@cocotb.test(timeout_time=20, timeout_unit="us")
async def test_full_and_drain(dut):
    tx, rx = await setup(dut)
    rx.pause = True
    depth = int(dut.DEPTH.value)
    width = len(dut.s_axis_tdata) // 8
    packets = [((i + 1) % (1 << (8 * width))).to_bytes(width, "little") for i in range(depth + 1)]
    for packet in packets:
        await tx.send(packet)

    await ClockCycles(dut.clk, depth + 5)
    for _ in range(4):
        await RisingEdge(dut.clk)
        assert dut.s_axis_tvalid.value == 1 and dut.s_axis_tready.value == 0
        assert dut.m_axis_tvalid.value == 1 and dut.m_axis_tready.value == 0
        assert int(dut.m_axis_tdata.value) == int.from_bytes(packets[0], "little")
        assert int(dut.m_axis_tkeep.value) == (1 << width) - 1
        assert dut.m_axis_tlast.value == 1

    rx.pause = False
    for expected in packets:
        assert bytes((await rx.recv()).tdata) == expected
    await ClockCycles(dut.clk, 4)
    assert dut.m_axis_tvalid.value == 0 and rx.empty()


async def check_packets(dut, idle=False, backpressure=False):
    tx, rx = await setup(dut)
    if idle:
        tx.set_pause_generator(cycle([0, 0, 1, 1, 0]))
    if backpressure:
        rx.set_pause_generator(cycle([1, 1, 1, 0, 0, 1, 0]))

    width = len(dut.s_axis_tdata) // 8
    packets = [bytes((n + i) % 256 for i in range(1 + n % (4 * width)))
               for n in range(40)]
    for packet in packets:
        await tx.send(packet)
    for expected in packets:
        received = await rx.recv()
        assert bytes(received.tdata) == expected
    await ClockCycles(dut.clk, 8)
    assert dut.m_axis_tvalid.value == 0 and rx.empty()


@cocotb.test(timeout_time=20, timeout_unit="us")
async def test_continuous(dut):
    await check_packets(dut)


@cocotb.test(timeout_time=20, timeout_unit="us")
async def test_input_idle(dut):
    await check_packets(dut, idle=True)


@cocotb.test(timeout_time=20, timeout_unit="us")
async def test_output_backpressure(dut):
    await check_packets(dut, backpressure=True)


@cocotb.test(timeout_time=20, timeout_unit="us")
async def test_idle_and_backpressure(dut):
    await check_packets(dut, idle=True, backpressure=True)
