import logging
from random import getrandbits

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import RisingEdge
from cocotbext.axi import AxiBus, AxiLiteBus, AxiLiteMaster, AxiRam, AxiResp


CTRL = 0x00
STATUS = 0x04
ADDR_B = 0x08
ADDR_A = 0x0C
ADDR_C = 0x10
COUNT = 0x14
INFO = 0x18

LOAD_B = 1
START_A = 2
BUSY = 1
DONE = 2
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
        logging.getLogger("cocotb.sa_accel.m_axi").setLevel(logging.WARNING)
        logging.getLogger("cocotb.sa_accel.s_axil").setLevel(logging.WARNING)
        self.axil = AxiLiteMaster(
            AxiLiteBus.from_prefix(dut, "s_axil"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False
        )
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
        dut.rst_n.value = 0
        await RisingEdge(dut.clk)
        dut.rst_n.value = 1
        await RisingEdge(dut.clk)

    async def write_reg(self, addr, value):
        response = await self.axil.write(addr, value.to_bytes(4, "little"))
        assert response.resp == AxiResp.OKAY, f"Write failed at {addr:#x}"

    async def read_reg(self, addr):
        response = await self.axil.read(addr, 4)
        assert response.resp == AxiResp.OKAY, f"Read failed at {addr:#x}"
        return int.from_bytes(response.data, "little")

    async def start(self, command):
        await self.write_reg(CTRL, command)
        while await self.read_reg(STATUS) != DONE:
            pass

    async def check_stream(self, rows):
        dut = self.dut
        await RisingEdge(dut.m_axi_wvalid)
        for row in range(rows):
            await RisingEdge(dut.clk)
            assert dut.m_axi_wvalid.value and dut.m_axi_wready.value, f"Gap at output row {row}"

    async def check_products(self, continuous=False):
        info = await self.read_reg(INFO)
        size = info >> 16
        width = info & 0xFFFF
        matrix_bytes = size * size * width // 8

        for i, (count, load_b) in enumerate(((1, True), (3, False), (8, True))):
            if load_b:
                b = make_matrix(size, width)
                addr_b = 0x1000 + i * matrix_bytes
                self.axi_ram.write(addr_b, pack(zip(*b), width))
                await self.write_reg(ADDR_B, addr_b)
                await self.start(LOAD_B)

            addr_a = 0x2000 + i * 0x1000
            addr_c = 0x6000 + i * 0x1000
            expected = []
            for j in range(count):
                a = make_matrix(size, width)
                self.axi_ram.write(addr_a + j * matrix_bytes, pack(a, width))
                expected.append(pack(product_rows(a, b), width))

            await self.write_reg(ADDR_A, addr_a)
            await self.write_reg(ADDR_C, addr_c)
            await self.write_reg(COUNT, count)
            if continuous:
                stream = cocotb.start_soon(self.check_stream(count * size))
            await self.start(START_A)
            if continuous:
                await stream

            for j, result in enumerate(expected):
                addr = addr_c + j * matrix_bytes
                actual = self.axi_ram.read(addr, matrix_bytes)
                assert actual == result, f"Wrong product at {addr:#x}"


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def registers(dut):
    tb = TB(dut)
    await tb.reset()
    assert await tb.read_reg(STATUS) == 0
    assert await tb.read_reg(INFO) == (int(dut.SIZE.value) << 16) | int(dut.WIDTH.value)

    await tb.write_reg(ADDR_A, 0x12345678)
    await tb.axil.write(ADDR_A + 1, b"\xab")
    addr_mask = (1 << int(dut.ADDR_WIDTH.value)) - 1
    assert await tb.read_reg(ADDR_A) == (0x1234AB78 & addr_mask)

    await tb.write_reg(COUNT, 0xFFFFFFFF)
    assert await tb.read_reg(COUNT) == (1 << int(dut.CNT_WIDTH.value)) - 1

    assert (await tb.axil.read(0x20, 4)).resp == AxiResp.SLVERR
    assert (await tb.axil.write(STATUS, bytes(4))).resp == AxiResp.SLVERR


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    tb = TB(dut)
    await tb.reset()
    await tb.check_products(continuous=True)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def busy(dut):
    tb = TB(dut)
    await tb.reset()
    tb.axi_ram.read_if.r_channel.pause = True
    await tb.write_reg(ADDR_B, 0x1000)
    await tb.write_reg(CTRL, LOAD_B)
    assert await tb.read_reg(STATUS) == BUSY
    response = await tb.axil.write(CTRL, bytes([LOAD_B]))
    assert response.resp == AxiResp.SLVERR

    tb.axi_ram.read_if.r_channel.pause = False
    while await tb.read_reg(STATUS) == BUSY:
        pass
    assert await tb.read_reg(STATUS) == DONE


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    tb = TB(dut)
    for bus in (tb.axil, tb.axi_ram):
        for channel in (
            bus.write_if.aw_channel,
            bus.write_if.w_channel,
            bus.write_if.b_channel,
            bus.read_if.ar_channel,
            bus.read_if.r_channel
        ):
            channel.set_pause_generator(gen_rand_bit())

    await tb.reset()
    await tb.check_products()
