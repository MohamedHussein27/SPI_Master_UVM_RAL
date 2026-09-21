# SPI Master UVM Sequence Library

This document covers every sequence in `spi_seq_pkg.sv`, what it drives, which
numbered requirement(s) from the **SPI Master Controller Specification (Rev 1.1)**
it targets, and the gotchas I ran into while building/reading it. It's written
against the actual code in this repo, not a summary of the spec — where the two
disagree or where the code has an open issue, it's called out explicitly below.

---

## 1. How the library is organized

Every sequence extends `spi_base_seq` (itself a `uvm_reg_sequence`), which gives
all children three things:

- `get_model()` — pulls `apb_config_obj` out of the config DB and casts
  `model` to `spi_reg_block` via `spi_model()`.
- `status` / `rdata` — shared `uvm_status_e` / `uvm_reg_data_t` members so every
  sequence doesn't redeclare them.
- `wait_done(rm, max_polls=50)` — polls `STATUS` over the frontdoor until
  `BUSY==0 && TX_EMPTY==1`, fatals after 50 polls. This is the standard
  "did the transfer finish" gate used everywhere.

```
spi_base_seq
 ├─ apb_reset_sequence
 ├─ spi_reg_reset_check_seq   (R2)
 ├─ spi_rw_readback_seq       (R1)
 ├─ spi_status_check_seq      (R7, R11, R12, R13)
 ├─ spi_int_stat_seq          (R13, R16, R17)
 ├─ spi_tx_rx_fifo_seq        (R10, R14, R15)
 ├─ spi_ctrl_en_flush_seq     (R3)
 ├─ spi_main_transfer_seq     (R19 — sanity/happy-path, not in the spec matrix)
 ├─ spi_protocol_sweep_seq    (R4, R5, R6, R7, R8, R24, R25 — via monitor/SB)
 └─ spi_backdoor_seq          (methodology only, no R-number)
```

---

## 2. The volatile / mirror rule — and a real inconsistency to fix

The pattern used throughout: for a `volatile=0` field, a frontdoor `read()`
refreshes the RAL mirror, so `get_mirrored_value()` is safe to compare against
afterward. For a `volatile=1` field, the mirror is **not** refreshed on read,
so you must compare `rdata` (the literal `PRDATA`) against your own expected
value — never the mirror.

**Where it actually stands in this codebase (from `spi_regs_pkg.sv`, the source
of truth):**

| Register | volatile | Why |
|---|---|---|
| CTRL | 0 | software-owned state |
| STATUS | **1** | every field's `.configure()` call passes `volatile=1` — HW updates BUSY/FULL/EMPTY/OVF independently |
| TX_DATA | 1 | write has a FIFO-push side effect, no storage |
| RX_DATA | 1 | read has a FIFO-pop side effect |
| CLK_DIV | 0 | software-owned |
| SS_CTRL | 0 | software-owned |
| INT_EN | 0 | software-owned |
| INT_STAT | 1 | HW sets bits asynchronously (W1C) |
| DELAY | 0 | software-owned |

**⚠️ The comment block at the very top of `spi_seq_pkg.sv` (lines 1–19) says
STATUS is `volatile=0`** — that's stale and contradicts both the register
definitions and the per-sequence comments later in the same file (which
correctly treat STATUS as volatile=1 and say so explicitly, e.g. in
`spi_status_check_seq` and `spi_ctrl_en_flush_seq`). Fix that header comment
before anyone else reads it and gets the opposite of what the code actually
does.

**⚠️ Bug in `spi_reg_reset_check_seq.check_nonvolatile()` STATUS call:**
```systemverilog
rm.STATUS.read(status, rdata, UVM_FRONTDOOR);
check_volatile("STATUS", rm.STATUS, rdata, 32'h7F);
```
`check_volatile`'s signature is `(reg_name, rdata_in, exp, mask)` — this call
passes the **register handle** `rm.STATUS` where `rdata_in` belongs, and the
actual read data `rdata` where `exp` belongs. That's a class handle landing in
a `uvm_reg_data_t` slot, which won't do what you want (and may not even
compile cleanly depending on your simulator's strictness). As written, STATUS's
reset value (`0x12`) is not actually being checked against anything meaningful
in `spi_reg_reset_check_seq` — worth fixing to
`check_volatile("STATUS", rdata, 32'h12, 32'h7F)` before you trust that R2
coverage includes STATUS.

---

## 3. Sequence-by-sequence

### `apb_reset_sequence`
Drives 5 cycles of `PRESETn=0` as raw `apb_seq_item`s directly through the
driver (not through the reg model — this has to happen before the model can
talk to anything), deasserts reset, then calls `model.reset("HARD")` to snap
every RAL mirror back to its configured reset value. Every other sequence
assumes this ran first.

### `spi_reg_reset_check_seq` — R2
Reads all 9 registers over the frontdoor right after reset and checks each
against its spec reset value (`CTRL=0x00`, `STATUS=0x12`, `CLK_DIV=0x00`, etc.).
Splits into `check_nonvolatile()` (compares PRDATA, then mirror, against
`get_reset("HARD")`) and `check_volatile()` (compares PRDATA only). See §2 above
for the STATUS argument-order bug in this sequence specifically.

### `spi_rw_readback_seq` — R1
For every volatile=0 R/W register (CTRL, CLK_DIV, SS_CTRL, INT_EN, DELAY),
writes a value, reads it back, and checks PRDATA matches (masked) and that the
mirror matches PRDATA. CTRL is walked through each field individually (EN,
MSTR, MODE bits, LSB_FIRST, LOOPBACK, WIDTH) rather than one big value, which
makes a failure easy to localize to a single bit. WIDTH=2'b11 is deliberately
never written (spec §8.3 marks it undefined behavior). TX_DATA/RX_DATA are
correctly excluded — WO/RO registers by definition have no write-then-readback
to check.

### `spi_status_check_seq`
Exercises STATUS end to end using **only** `rdata`, per the volatile=1 rule:
1. Reset values: `RX_EMPTY=1`, `TX_EMPTY=1`, `BUSY=0`, `TX_FULL=0`, `RX_FULL=0`.
2. Pushes 8 words → checks **TX_FULL** (R11's "8th entry" boundary).
3. `wait_done()` → checks BUSY=0, TX_EMPTY=1 (part of R7's contract).
4. Reuses the STATUS read from `wait_done()` to check **RX_FULL** after 8
   loopback transfers land (R12's boundary, on the RX side).
5. Pushes 9 words into an already-full TX FIFO → checks **TX_OVF** sets (R13),
   then clears it via `INT_STAT` W1C (not a STATUS write — STATUS is RO, this
   is the only legal way to clear TX_OVF) and re-checks it dropped.

Note this sequence relies on loopback (CTRL bit 5) being set from an earlier
`CTRL` write to get RX FIFO traffic — worth double-checking your CTRL value at
each step if you extend this, since a stray EN=0 anywhere silently stops the
FIFO from filling and every downstream check will read stale STATUS values.

### `spi_int_stat_seq` — R13, R16, R17
1. Fires one transfer, checks `INT_STAT[TRANSFER_DONE]` (bit 4) sets.
2. R17: writes 0 to INT_STAT → confirms no effect (bit stays set).
3. R17: writes 1 → confirms it clears (true W1C behavior).
4. R16: sets `INT_EN=0`, fires another transfer, confirms `INT_STAT` still
   captures the event — i.e. `INT_EN` gates **IRQ**, not the sticky status
   latch itself. (IRQ=0 confirmation is left to the scoreboard, not asserted
   here.)
5. TX_OVF (R13) using the **freeze-fill-unfreeze** pattern (see §4) — write
   `EN=0` first, blast 9 bytes into TX_DATA so the 9th is a guaranteed
   overflow since nothing can drain, check `INT_STAT[TX_OVF]`, then re-enable.

### `spi_tx_rx_fifo_seq` — R10, R14, R15
Uses freeze-fill-unfreeze to safely fill the RX FIFO via loopback (freeze,
push 8 bytes to TX, unfreeze, `wait_done()` — now RX is exactly full), then
freezes again, pushes a 9th byte, unfreezes to force it through and trigger
**RX_OVF** (R14). Then drains all 8 real bytes and checks FIFO order against
the original `tx_data[]` array (R10), and finally checks that reading RX_DATA
while empty returns 0 **and** does not spuriously set RX_OVF (R15) — this is
checked twice, once on the RX_DATA read itself and once by re-reading STATUS.

### `spi_ctrl_en_flush_seq` — R3
Starts an active transfer with 3 bytes queued, then writes `CTRL.EN=0`
mid-flight and checks the live STATUS shows `TX_EMPTY=1`, `RX_EMPTY=1`,
`BUSY=0` — i.e. `EN=0` is a hard, immediate flush of both FIFOs and the
shifter, not just a "stop after current word" pause. Straightforward and the
shortest sequence in the file.

### `spi_main_transfer_seq` — R19 (not in the spec's requirement matrix, but useful)
This is the §8.1-style happy-path sanity check: configure CLK_DIV/CTRL/SS_CTRL,
push one byte (`0xA5`) with loopback enabled, wait, deassert SS, and confirm
the byte comes back unchanged on RX_DATA. It's a good "is the environment even
alive" smoke test to run before the heavier sequences — it isn't part of the
sequence-to-requirement matrix from the spec doc, but it does exercise R19
(loopback routes MOSI internally to RX).

### `spi_protocol_sweep_seq` — R4, R5, R6, R7, R8, R24, R25 (checked passively)
Nested loop over 4 modes × 2 bit-orders × 3 widths = 24 configurations. For
each one: builds CTRL from scratch, **forces LOOPBACK=1** every iteration,
asserts SS, pushes a width-appropriate payload (`0xA5` / `0xBEEF` /
`0xDEADBEEF`), waits for completion, drains RX_DATA, and disables the core
before the next iteration. This sequence does no correctness checking itself
— that's the point. It exists purely to generate 24 distinct physical
waveforms on SCLK/MOSI/MISO so the passive `spi_monitor` + `spi_scoreboard`
(and your SVA) can verify CPOL/CPHA timing, bit order, transfer length, and
the clock-divider math independently.

One thing worth being deliberate about: because LOOPBACK is hardwired on for
every sweep iteration, this sequence is really only proving the SPI core's
*internal* timing generation is self-consistent — it's not exercising a real
external SPI slave. If your monitor/scoreboard checks are also derived from
the same internal loopback path, make sure you have at least one non-loopback
directed test elsewhere so you're not just checking the core against itself.

### `spi_backdoor_seq` — methodology, no R-number
Gated behind `` `ifdef BACKDOOR_ENABLE `` — **compile with
`+define+BACKDOOR_ENABLE` or this sequence silently no-ops** (just logs
"Skipped"). Three checks:
1. `UVM_BACKDOOR` write+read on CTRL — confirms mirror and backdoor path agree,
   then a frontdoor read confirms the RTL itself actually changed.
2. `poke()` a deliberately illegal value (`0xDEAD_BEEF`) into CLK_DIV, `peek()`
   it back, confirm it landed in the RTL.
3. Confirms the CLK_DIV mirror was **not** touched by the poke — proving
   `peek()`/`poke()` genuinely bypass the RAL predictor.

This only works because `CLK_DIV` was given a direct HDL path
(`clk_div`, Group A in `spi_reg_block_pkg.sv`) and `CTRL` fields were given
individual `add_hdl_path_slice()` mappings onto the real flip-flops
(`ctrl_en`, `ctrl_mstr`, etc.) rather than a single block path. STATUS was
deliberately left with an empty HDL path and **no** slices, so it can't be
poked at all — that's a real, verifiable design choice in
`spi_reg_block_pkg.sv`, not just a claim in the docs: trying to poke STATUS
would hit an unmapped register and error out, which is exactly the
"don't let anyone inject into a read-only combinational wire" guard this
sequence's block comment describes.

---

## 4. Patterns worth remembering

**Freeze-Fill-Unfreeze.** The FIFO/interrupt overflow sequences all hit the
same problem: to reliably force an overflow you need to push more entries than
the FIFO can hold *before* the core has a chance to drain any of them, but the
core is running on SCLK (derived from PCLK) while your APB pushes happen on
PCLK — so a naive "push 9 times" is a race against however fast the core
drains. The fix used everywhere here is the same three-step move:
1. Write `CTRL.EN=0` (freeze the shifter, but keep `MSTR`/`LOOPBACK` set).
2. Push everything you need via APB — nothing can drain because the FSM is
   held in reset.
3. Write `CTRL.EN=1` (unfreeze) and let it all shift out deterministically.

This shows up in `spi_int_stat_seq` (TX_OVF), `spi_tx_rx_fifo_seq` (RX_OVF),
and is implicitly how `spi_status_check_seq` gets a clean TX_FULL reading.

**W1C verification needs three reads, not one.** To actually prove a bit is
W1C (not just "clearable"), you need: (a) confirm it's set, (b) write 0 and
confirm it's *still* set, (c) write 1 and confirm it's now clear. Skipping
step (b) only proves the bit is clearable, not that 0-writes are no-ops — R17
specifically requires both halves, and `spi_int_stat_seq` checks both.

**Backdoor access needs per-field HDL slices for anything that isn't a plain
storage register.** A single block-level `.configure()` path only works when
a register maps cleanly onto one contiguous RTL signal. The moment a register
is built from scattered flip-flops (like `CTRL`, which touches `ctrl_en`,
`ctrl_mstr`, `ctrl_mode`, etc. separately) or is a pure combinational
read-out (`STATUS`), you need `add_hdl_path_slice()` per field, or you need to
leave the path empty and accept that register can't be poked at all.

**`get_mirrored_value()` is only ever as fresh as your last frontdoor read**,
and only for `volatile=0` fields. It's tempting to reach for it because it
avoids an extra bus transaction, but for STATUS/TX_DATA/RX_DATA/INT_STAT it
will silently return stale or meaningless data — always double-check a
register's `volatile` flag in `spi_regs_pkg.sv` before deciding which one to
trust in a new check.

---

## 5. Requirement coverage — what's actually in this file vs. what's not

Cross-referencing against the spec's 25 requirements, this sequence file
currently drives stimulus for: **R1, R2, R3, R7 (partial), R10, R11
(partial), R12 (partial), R13, R14, R15, R16, R17, R19, R24 & R25 (via
sweep), R4–R8 (via sweep + passive checking)**.

Not yet exercised by any sequence here (per the spec, these are meant to be
covered by SVA/scoreboard instead, but worth tracking explicitly so nothing
falls through the cracks):
- **R9** (TX_DATA push order) — no dedicated push-order check exists; only
  pop order (R10) is directly verified.
- **R18** (W1C race — same-PCLK event vs. clear) — needs a targeted
  force/inject test or SVA; not something a plain sequence can hit reliably.
- **R20** (`SS_n[i] = !SS_EN[i] | SS_VAL[i]`) — `spi_rw_readback_seq` proves
  SS_CTRL read/write, but nothing checks the resulting `SS_n` pin behavior.
- **R21** (DELAY half-cycles between transfers) — DELAY is write/read-checked
  (R1) but no sequence here actually verifies the inserted idle cycles.
- **R22** (PSLVERR=0, PREADY=1 always) — APB protocol-level, intended for SVA.
- **R23** (reserved offsets 0x24+) — no sequence touches offsets outside the
  9 mapped registers.

Worth adding directed sequences (or confirming SVA coverage) for R9, R20, and
R21 in particular before calling this environment complete — R18, R22, R23 are
reasonably left to assertions per the spec's own §10.2 guidance.