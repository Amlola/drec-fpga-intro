from collections import deque
from random import Random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge


def pack(values, width):
    mask = (1 << width) - 1
    return sum((value & mask) << (lane * width) for lane, value in enumerate(values))


def matrix_inputs(size, width, depth):
    rng = Random(42)
    inputs = []
    for _ in range(3):
        b = [[rng.randrange(1 << width) for _ in range(size)] for _ in range(size)]
        for col in range(size):
            inputs.append((True, pack([row[col] for row in b], width), None))
        for _ in range(max(size, depth + 1)):
            a = [rng.randrange(1 << width) for _ in range(size)]
            c = [sum(a[k] * b[k][col] for k in range(size)) for col in range(size)]
            inputs.append((False, pack(a, width), pack(c, width)))
    return inputs


async def reset(dut):
    dut.rst_n.value = 0
    dut.i_vld.value = 0
    dut.i_data.value = 0
    dut.is_b.value = 0
    dut.i_rdy.value = 0
    cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())
    await ClockCycles(dut.clk, 3)
    assert dut.o_vld.value == 0
    dut.rst_n.value = 1


async def check_product(dut, idle=False, backpressure=False):
    size = int(dut.SIZE.value)
    width = int(dut.WIDTH.value)
    depth = int(dut.FIFO_DEPTH.value)
    inputs = matrix_inputs(size, width, depth)
    expected = deque()
    tx_rng = Random(23)
    rx_rng = Random(37)
    await reset(dut)

    index = 0
    gap = 0
    held = None
    idle_b = False
    idle_a = False
    input_stall = False
    output_stall = False
    drain = 0
    for tick in range(40 * len(inputs) + 2 * size):
        await FallingEdge(dut.clk)
        valid = index < len(inputs) and gap == 0
        is_b, data, result = inputs[index] if index < len(inputs) else (False, 0, None)
        ready = True
        if backpressure:
            ready = tick > 6 * (depth + size) and rx_rng.random() >= 0.4
        dut.i_vld.value = int(valid)
        dut.is_b.value = int(is_b)
        dut.i_data.value = data if valid else 0
        dut.i_rdy.value = int(ready)

        await RisingEdge(dut.clk)
        if held is not None:
            assert dut.o_vld.value == 1 and int(dut.o_data.value) == held
        held = None
        if dut.o_vld.value:
            assert expected, f"Unexpected output at cycle {tick}"
            actual = int(dut.o_data.value)
            assert actual == expected[0], f"Cycle {tick}: got {actual:x}, expected {expected[0]:x}"
            if ready:
                expected.popleft()
            else:
                held = actual
                output_stall = True

        if gap:
            if index < len(inputs):
                idle_b |= is_b
                idle_a |= not is_b
            gap -= 1
        elif valid and dut.o_rdy.value:
            if not is_b:
                expected.append(result)
            index += 1
            if idle:
                gap = tx_rng.randrange(3)
        elif valid:
            input_stall = True

        if index == len(inputs) and not expected:
            drain += 1
            if drain > 2 * size + depth:
                break
    else:
        raise AssertionError(f"Timeout: {index}/{len(inputs)} inputs, {len(expected)} rows pending")

    if idle:
        assert idle_b and idle_a, "Expected input gaps during both B and A"
    if backpressure:
        assert input_stall and output_stall, "Expected stalls at both interfaces"


@cocotb.test()
async def test_continuous(dut):
    await check_product(dut)


@cocotb.test()
async def test_input_idle(dut):
    await check_product(dut, idle=True)


@cocotb.test()
async def test_output_backpressure(dut):
    await check_product(dut, backpressure=True)


@cocotb.test()
async def test_idle_and_backpressure(dut):
    await check_product(dut, idle=True, backpressure=True)
