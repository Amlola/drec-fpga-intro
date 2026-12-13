from itertools import cycle
from random import Random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, RisingEdge
from cocotbext.axi import AxiStreamBus, AxiStreamSink, AxiStreamSource


NUM_PACKETS = 40
TIMEOUT = 100_000


class TB:
    def __init__(self, dut):
        self.dut = dut
        self.word_bytes = len(dut.s_axis_tdata) // 8

        self.tx = AxiStreamSource(
            AxiStreamBus.from_prefix(dut, "s_axis"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False,
        )
        self.rx = AxiStreamSink(
            AxiStreamBus.from_prefix(dut, "m_axis"),
            dut.clk,
            dut.rst_n,
            reset_active_level=False,
        )

        cocotb.start_soon(Clock(dut.clk, 10, units="ns").start())

    async def reset(self):
        self.dut.rst_n.value = 0
        await ClockCycles(self.dut.clk, 3)
        self.dut.rst_n.value = 1
        await RisingEdge(self.dut.clk)

    async def send_and_check(self, packets):
        for packet in packets:
            await self.tx.send(packet)

        for i, expected in enumerate(packets):
            frame = await self.rx.recv()
            assert frame.tdata == expected, (
                f"Packet {i}: got {frame.tdata.hex()}, expected {expected.hex()}"
            )

        await ClockCycles(self.dut.clk, 3)
        assert self.rx.empty(), "Extra packet received"


def gen_rand_bit(seed):
    rng = Random(seed)
    while True:
        yield rng.getrandbits(1)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def simple(dut):
    tb = TB(dut)
    await tb.reset()

    packets = [i.to_bytes(tb.word_bytes, "little") for i in range(NUM_PACKETS)]
    await tb.send_and_check(packets)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def input_idle(dut):
    tb = TB(dut)
    await tb.reset()
    tb.tx.set_pause_generator(cycle([0, 1, 1, 0]))

    packets = [bytes(range(n)) for n in range(1, 2 * tb.word_bytes + 2)]
    await tb.send_and_check(packets)


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def output_backpressure(dut):
    tb = TB(dut)
    await tb.reset()
    tb.rx.pause = True

    depth = int(dut.DEPTH.value)
    packets = [bytes([i % 256]) * tb.word_bytes for i in range(1, depth + 2)]
    transfer = cocotb.start_soon(tb.send_and_check(packets))

    await ClockCycles(dut.clk, depth + 4)
    assert dut.s_axis_tready.value == 0, "Full FIFO still accepts data"

    first_word = int.from_bytes(packets[0], "little")
    for _ in range(3):
        await RisingEdge(dut.clk)
        assert dut.m_axis_tvalid.value and int(dut.m_axis_tdata.value) == first_word

    tb.rx.pause = False
    await transfer


@cocotb.test(timeout_time=TIMEOUT, timeout_unit="ns")
async def stress(dut):
    tb = TB(dut)
    await tb.reset()
    tb.tx.set_pause_generator(gen_rand_bit(23))
    tb.rx.set_pause_generator(gen_rand_bit(37))

    depth = int(dut.DEPTH.value)
    rng = Random(42)
    packets = []
    for _ in range(NUM_PACKETS):
        size = rng.randint(1, 2 * depth * tb.word_bytes)
        packets.append(rng.randbytes(size))

    await tb.send_and_check(packets)
