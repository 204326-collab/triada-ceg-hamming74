# SPDX-FileCopyrightText: © 2026 esauqch
# SPDX-License-Identifier: Apache-2.0

import random

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles, FallingEdge, RisingEdge, Timer


@cocotb.test()
async def test_hamming74(dut):
    dut._log.info("Start")

    clock = Clock(dut.clk, 10, unit="us")
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 1)

    dut._log.info("Sweep all 4-bit words x all error positions (0=no error, 1-7=inject)")

    for data in range(16):
        for err_pos in range(8):
            # Change inputs mid-cycle (away from the rising edge) so the
            # registered outputs never race the same clock edge they're
            # driven on.
            await FallingEdge(dut.clk)
            dut.ui_in.value = (err_pos << 4) | data
            await RisingEdge(dut.clk)
            await Timer(1, unit="ns")  # let the registered outputs settle

            uo = int(dut.uo_out.value)
            decoded = uo & 0xF
            error_flag = (uo >> 4) & 1
            expected_error = 1 if err_pos != 0 else 0

            assert decoded == data, (
                f"data={data:#06b} err_pos={err_pos}: decoded={decoded:#06b}, "
                f"expected {data:#06b} (single-bit error was not corrected)"
            )
            assert error_flag == expected_error, (
                f"data={data:#06b} err_pos={err_pos}: error_flag={error_flag}, "
                f"expected {expected_error}"
            )

    dut._log.info("All single-bit-error cases corrected successfully")


@cocotb.test()
async def test_hamming74_random(dut):
    dut._log.info("Start random smoke test")

    clock = Clock(dut.clk, 10, unit="us")
    cocotb.start_soon(clock.start())

    dut.ena.value = 1
    dut.ui_in.value = 0
    dut.uio_in.value = 0
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 5)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 1)

    num_trials = 200
    dut._log.info(f"Running {num_trials} random data/error-position trials")

    for _ in range(num_trials):
        data = random.randint(0, 15)
        err_pos = random.randint(0, 7)

        await FallingEdge(dut.clk)
        dut.ui_in.value = (err_pos << 4) | data
        await RisingEdge(dut.clk)
        await Timer(1, unit="ns")

        uo = int(dut.uo_out.value)
        decoded = uo & 0xF
        error_flag = (uo >> 4) & 1
        expected_error = 1 if err_pos != 0 else 0

        assert decoded == data, (
            f"data={data:#06b} err_pos={err_pos}: decoded={decoded:#06b}, "
            f"expected {data:#06b} (single-bit error was not corrected)"
        )
        assert error_flag == expected_error, (
            f"data={data:#06b} err_pos={err_pos}: error_flag={error_flag}, "
            f"expected {expected_error}"
        )

    dut._log.info(f"All {num_trials} random trials corrected successfully")
