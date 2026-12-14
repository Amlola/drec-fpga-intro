from itertools import cycle, repeat
from random import Random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge


NUM_PRODUCTS = 3
TIMEOUT = 100_000


def gen_rand_bit(seed):
    rng = Random(seed)
    while True:
        yield rng.getrandbits(1)


def make_matrix(rng, rows, cols, width):
    return [[rng.getrandbits(width) for _ in range(cols)] for _ in range(rows)]


def product_rows(a, b):
    for row in a:
        yield [sum(x * y for x, y in zip(row, col)) for col in zip(*b)]


def pack_vector(values, width):
    mask = (1 << width) - 1
    data = 0
    for i, value in enumerate(values):
        data |= (value & mask) << (i * width)
    return data


class TB:
    def __init__(self, dut):
        self.dut = dut
        self.tx_pause = repeat(False)
        self.rx_pause = repeat(False)
        cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    async def reset(self):
        dut = self.dut
        dut.rst_n.value = 0
        dut.i_vld.value = 0
        dut.is_b.value = 0
        dut.i_data.value = 0
        dut.i_rdy.value = 0
        await ClockCycles(dut.clk, 3)
        dut.rst_n.value = 1
        await RisingEdge(dut.clk)

    async def write_vector(self, data, is_b):
        dut = self.dut
        await FallingEdge(dut.clk)
        while next(self.tx_pause):
            dut.i_vld.value = 0
            await FallingEdge(dut.clk)

        dut.is_b.value = is_b
        dut.i_data.value = data
        dut.i_vld.value = 1
        await RisingEdge(dut.clk)
        while not dut.o_rdy.value:
            await RisingEdge(dut.clk)

    async def load_inputs(self, pairs, width):
        for a, b in pairs:
            for col in zip(*b):
                await self.write_vector(pack_vector(col, width), is_b=1)
            for row in a:
                await self.write_vector(pack_vector(row, width), is_b=0)

        await FallingEdge(self.dut.clk)
        self.dut.i_vld.value = 0

    async def read_row(self, continuous=False):
        dut = self.dut
        held = None
        while True:
            await FallingEdge(dut.clk)
            dut.i_rdy.value = int(not next(self.rx_pause))
            await RisingEdge(dut.clk)

            if continuous:
                assert dut.o_vld.value, "Gap between consecutive result rows"
            if held is not None:
                assert dut.o_vld.value and int(dut.o_data.value) == held, "Row changed during stall"
            if dut.o_vld.value:
                data = int(dut.o_data.value)
                if dut.i_rdy.value:
                    return data
                held = data

    async def check_products(self, continuous=False):
        size = int(self.dut.SIZE.value)
        width = int(self.dut.WIDTH.value)
        rows = 64 if continuous else max(size, int(self.dut.FIFO_DEPTH.value) + 1)
        rng = Random(42)
        pairs = []
        for _ in range(NUM_PRODUCTS):
            b = make_matrix(rng, size, size, width)
            a = make_matrix(rng, rows, size, width)
            pairs.append((a, b))

        tx = cocotb.start_soon(self.load_inputs(pairs, width))
        for i, (a, b) in enumerate(pairs):
            for j, row in enumerate(product_rows(a, b)):
                expected = pack_vector(row, width)
                actual = await self.read_row(continuous and j > 0)
                assert actual == expected, (
                    f"Product {i}, row {j}: got {actual:x}, expected {expected:x}"
                )

        await tx
        self.dut.i_rdy.value = 0
        await ClockCycles(self.dut.clk, 2 * size + 1)
        assert not self.dut.o_vld.value, "Extra row received"


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    tb = TB(dut)
    await tb.reset()
    await tb.check_products(continuous=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def input_idle(dut):
    tb = TB(dut)
    await tb.reset()
    tb.tx_pause = cycle([0, 1, 1, 0])
    await tb.check_products()


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def output_backpressure(dut):
    tb = TB(dut)
    await tb.reset()
    tb.rx_pause = repeat(True)
    transfer = cocotb.start_soon(tb.check_products())

    size = int(dut.SIZE.value)
    depth = int(dut.FIFO_DEPTH.value)
    await ClockCycles(dut.clk, 2 * depth + 3 * size + 3)
    assert dut.o_vld.value and not dut.o_rdy.value, "Expected backpressure"

    tb.rx_pause = repeat(False)
    await transfer


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    tb = TB(dut)
    await tb.reset()
    tb.tx_pause = gen_rand_bit(23)
    tb.rx_pause = gen_rand_bit(37)
    await tb.check_products()
