# Single-Channel DMA Controller Engine (AMBA APB3 & Cocotb)

A synthesizable, single-channel Direct Memory Access (DMA) controller designed in **SystemVerilog (IEEE 1800-2012)** with an **ARM AMBA 3 APB Slave** control interface. The design offloads autonomous byte-stream memory-to-memory transfers from the CPU and is verified using an event-driven Python testbench with **Cocotb** and **Icarus Verilog**.

## Architecture & Control Flow

The DMA core separates APB register configuration from an autonomous 6-state transfer Finite State Machine (`dma_engine.sv`):

## Module Connectivity

```
                       +-----------------------+
   AMBA APB3 Slave --->|  Control & Status     |
   (PADDR, PWDATA,     |  Registers            |
    PSEL, PENABLE)     |  (SRC, DST, LEN, CTRL)|
                       +-----------+-----------+
                                   |
                                   v
                       +-----------------------+
                       |   6-State DMA FSM     |
                       | IDLE -> READ_REQ ->   |
                       | READ_WAIT -> WRITE_REQ|
                       | -> UPDATE -> DONE     |
                       +-----------+-----------+
                                   |
                                   v
                       +-----------------------+
   System Memory   <-->|  Memory Master Bus    |
   Interface           |  (mem_addr, mem_read, |
                       |   mem_write, w/rdata) |
                       +-----------------------+

```

## Memory-Mapped Register Map (paddr[3:0])

Offset	Register Name		Access	Bitfield & Description
* 0x0	SRC_ADDR_REG		R/W	Source base address ([7:0])
* 0x4	DST_ADDR_REG		R/W	Destination base address ([7:0])
* 0x8	LEN_REG			R/W	Transfer payload length in bytes ([7:0])
* 0xC	CTRL_STATUS_REG		R/W	[0]: START (self-clearing trigger)
					[1]: BUSY (read-only active status)
					[2]: DONE (transfer completion flag)

## FSM States
* ST_IDLE: Waits for START == 1 and LEN > 0, latches src_ptr, dst_ptr, and bytes_left.
* ST_READ_REQ: Asserts mem_read with mem_addr = src_ptr.
* ST_READ_WAIT: Captures incoming mem_rdata into the internal staging buffer (temp_buf).
* ST_WRITE_REQ: Drives mem_wdata = temp_buf and asserts mem_write at mem_addr = dst_ptr.
* ST_UPDATE: Increments src_ptr and dst_ptr, decrements bytes_left, loops back to ST_READ_REQ until bytes_left == 1.
* ST_DONE: Asserts done_flag and returns cleanly to ST_IDLE.

## Verification Suite (test_dma.py)
Automated self-checking verification environment built with Cocotb:

* APB3 Bus Drivers: Reusable 2-phase apb_write and apb_read coroutines.

* System Memory Behavioral Model: Background coroutine emulating a 256-byte synchronous RAM responding to mem_read and mem_write strobes.

* End-to-End Transfer Check: Configures source/destination pointers, polls CTRL_STATUS_REG until DONE == 1, and verifies byte-exact payload integrity across the target memory range.

## Quick Start & Execution
### Prerequisites
* Linux / WSL2
* Icarus Verilog (iverilog >= 12.0)
* Python 3.10+ with cocotb

### Run Test Suite
make clean && make
