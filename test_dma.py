import cocotb
from cocotb.clock import Clock
from cocotb.triggers import Timer, RisingEdge

# =============================================================================
# 1. ARM AMBA 3 APB Bus Functional Model (BFM) Drivers
# =============================================================================
async def apb_write(dut, addr, data):
	dut.psel.value = 1
	dut.penable.value = 0
	dut.pwrite.value = 1
	dut.paddr.value = addr
	dut.pwdata.value = data
	await RisingEdge(dut.clk)
	dut.penable.value = 1
	await RisingEdge(dut.clk)
	dut.psel.value = 0
	dut.penable.value = 0
	dut.pwrite.value = 0

async def apb_read(dut, addr):
	dut.psel.value = 1
	dut.penable.value = 0
	dut.pwrite.value = 0
	dut.paddr.value = addr
	await RisingEdge(dut.clk)
	dut.penable.value = 1
	await RisingEdge(dut.clk)
	read_val = int(dut.prdata.value)
	dut.psel.value = 0
	dut.penable.value = 0
	return read_val

# ==============================================================================
# 2. Behavioral System Memory Model (Synchronous RAM)
# ==============================================================================
async def memory_model(dut, mem):
	dut.mem_rdata.value = 0
	while(True):
		await RisingEdge(dut.clk)
		addr = int(dut.mem_addr.value)
		if (int(dut.mem_read.value)==1):
			dut.mem_rdata.value = mem[addr]
		elif (int(dut.mem_write.value)==1):
			mem[addr] = int(dut.mem_wdata.value)

# ==============================================================================
# TEST: End-to-End DMA Transfer Verification Test
# ==============================================================================
@cocotb.test()
async def test_dma_transfer(dut):
	# Step 1: Start 100 MHz system clock (10 ns period)
	cocotb.start_soon(Clock(dut.clk, 10, unit="ns").start())

	# Step 2: Apply active-low hardware reset and initialize all bus inputs
	dut.rst_n.value = 0
	dut.psel.value = 0
	dut.penable.value = 0
	dut.pwrite.value = 0
	dut.paddr.value = 0
	dut.pwdata.value = 0
	dut.mem_rdata.value = 0

	await RisingEdge(dut.clk)
	await RisingEdge(dut.clk)
	dut.rst_n.value = 1
	await RisingEdge(dut.clk)

	# Step 3: Initialize 256-byte system memory and load test payload [0xA0..0xA7]
	mem = [0] * 256
	cocotb.start_soon(memory_model(dut, mem))
	for i in range(8):
		mem[0x10 + i] = 0xA0 + i

	# Step 4: Configure DMA control registers via APB3 and assert START trigger
	await apb_write(dut, 0x0, 0x10)  # SRC_ADDR_REG = 0x10
	await apb_write(dut, 0x4, 0x50)  # DST_ADDR_REG = 0x50
	await apb_write(dut, 0x8, 8)     # LEN_REG = 8 байт
	await apb_write(dut, 0xC, 1)     # CTRL_STATUS_REG: START = 1

	# Step 5: Poll CTRL_STATUS_REG until the DONE flag (bit 2) is asserted
	for _ in range(100):
		status = await apb_read(dut, 0xC)
		if (status >> 2) & 1:
			break
	else:
		assert False, "Timeout: DMA did not finish!"

	# Step 6: Verify byte-exact payload integrity at the destination address range
	for i in range(8):
		assert mem[0x50 + i] == mem[0x10 + i], f"Mismatch at offset {i}"
	dut._log.info("SUCCESS: All 8 bytes accurately transferred from 0x10 to 0x50.")
