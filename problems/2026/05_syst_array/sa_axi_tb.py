import logging
from random import getrandbits

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
from cocotbext.axi import AxiBus, AxiRam


TIMEOUT = 100_000


def gen_rand_bit():
    while True:
        yield getrandbits(1)


def make_matrix(size, width):
    return [[getrandbits(width) for _ in range(size)] for _ in range(size)]


def pack(rows, width):
    mask = (1 << width) - 1
    return b"".join((x & mask).to_bytes(width // 8, "little") for row in rows for x in row)


def product_rows(a, b):
    for row in a:
        yield [sum(x * y for x, y in zip(row, col)) for col in zip(*b)]


class TB:
    def __init__(self, dut):
        self.dut = dut
        logging.getLogger("cocotb.sa_axi.m_axi").setLevel(logging.WARNING)
        self.axi_ram = AxiRam(
            AxiBus.from_prefix(dut, "m_axi"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False,
            size=2**16
        )
        cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    async def reset(self):
        dut = self.dut
        dut.i_start_b.value = 0
        dut.i_start_a.value = 0
        dut.i_count.value = 0
        dut.rst_n.value = 0
        await RisingEdge(dut.clk)
        dut.rst_n.value = 1
        await RisingEdge(dut.clk)

    async def start(self, signal):
        signal.value = 1
        await RisingEdge(self.dut.clk)
        signal.value = 0
        await RisingEdge(self.dut.o_done)
        await RisingEdge(self.dut.clk)

    async def check_stream(self, rows):
        dut = self.dut
        await RisingEdge(dut.m_axi_wvalid)
        for row in range(rows):
            await RisingEdge(dut.clk)
            assert dut.m_axi_wvalid.value and dut.m_axi_wready.value, f"Gap at output row {row}"

    async def check_products(self, continuous=False):
        dut = self.dut
        size = int(dut.SIZE.value)
        width = int(dut.WIDTH.value)

        matrix_bytes = size * size * width // 8

        for i, (count, load_b) in enumerate(((1, True), (3, False), (8, True))):
            if load_b:
                b = make_matrix(size, width)
                addr_b = 0x1000 + i * matrix_bytes
                self.axi_ram.write(addr_b, pack(zip(*b), width))
                dut.i_addr_b.value = addr_b
                await self.start(dut.i_start_b)

            addr_a = 0x2000 + i * 0x1000
            addr_c = 0x6000 + i * 0x1000
            expected = []
            for j in range(count):
                a = make_matrix(size, width)
                self.axi_ram.write(addr_a + j * matrix_bytes, pack(a, width))
                expected.append(pack(product_rows(a, b), width))

            dut.i_addr_a.value = addr_a
            dut.i_addr_c.value = addr_c
            dut.i_count.value = count
            if continuous:
                stream = cocotb.start_soon(self.check_stream(count * size))
            await self.start(dut.i_start_a)
            if continuous:
                await stream

            for j, result in enumerate(expected):
                addr = addr_c + j * matrix_bytes
                actual = self.axi_ram.read(addr, matrix_bytes)
                assert actual == result, f"Wrong product at {addr:#x}"


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    tb = TB(dut)
    await tb.reset()
    await tb.check_products(continuous=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def read_idle(dut):
    tb = TB(dut)
    await tb.reset()
    tb.axi_ram.read_if.ar_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.read_if.r_channel.set_pause_generator(gen_rand_bit())
    await tb.check_products()


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def write_backpressure(dut):
    tb = TB(dut)
    await tb.reset()
    tb.axi_ram.write_if.aw_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.w_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.b_channel.set_pause_generator(gen_rand_bit())
    await tb.check_products()


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    tb = TB(dut)
    await tb.reset()
    tb.axi_ram.read_if.ar_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.read_if.r_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.aw_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.w_channel.set_pause_generator(gen_rand_bit())
    tb.axi_ram.write_if.b_channel.set_pause_generator(gen_rand_bit())
    await tb.check_products()
