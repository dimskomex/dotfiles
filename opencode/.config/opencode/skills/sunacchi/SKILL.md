---
name: sunacchi
description: >-
  Drive Sunacchi, this repo's code-reuse (ROP/JOP) compiler, to find gadgets and
  gadget chains inside a compiled binary and reason about what each one does.
  Use this skill whenever the task touches sunacchi.py, the gadget database
  (gadgets.db / Database / FastDB), the SearchEngine query language, or anytime
  someone wants to search a binary for a gadget that sets a register, writes
  memory, pivots the stack, or to build a ROP/JOP chain that achieves a given
  machine-state effect (e.g. "find a pop rdi", "get rax = 0x3b", "chain to
  control rdi, rsi, rdx"). Reach for it even when the words "gadget" or "ROP"
  aren't used but the goal is clearly to query this binary's instruction
  sequences by their semantic effect. It explains what Sunacchi does, how to run
  it, the query DSL, and — importantly — how to drive it from an automated
  (non-interactive) session, since piping into its REPL crashes.
---

# Sunacchi

Sunacchi is a **code-reuse compiler (CRC)**: it finds Return/Jump-Oriented
Programming (ROP/JOP) **gadgets** in a compiled binary and composes them into
**chains** that produce a requested effect on machine state. It is a BSc thesis
project living in this repo.

## Hard rule: never read the target executable

Do **not** read, open, dump, disassemble, or otherwise inspect the contents of
the target binary yourself — not with `Read`, not with `cat`/`xxd`/`objdump`/
`readelf`/`strings`, not by loading its bytes in Python. Sunacchi is the only
component that touches the executable's bytes: your job is to drive Sunacchi and
reason about the **gadgets and S-VEX it returns**, never about the raw binary.
This holds even if reading it looks like a shortcut (e.g. to "confirm" a gadget
or find an address) and even if the user's phrasing seems to invite it. If you
genuinely need something that only the binary holds, get it through Sunacchi's
output (gadget `address` / `raw_asm` / `svex`), or ask the user — do not open
the file. The one permitted interaction is passing its *path* to `GadgetFinder`
/ the config so Sunacchi can process it.

You query it by the *semantic effect* you want (e.g. "write anything into
`rdi`", "set `rax` to `0x3b`", "store `rsi` at `[rdi]`"), not by matching
assembly text. Under the hood every gadget is lifted to a normalized symbolic
form called **S-VEX** (a list of `destination = expression` assignments), and
queries match against that. This is why `pop rdi; ret`, `mov rdi, rax; ret`,
and an `add rdi, rcx; ret` can all answer a query about `rdi` — they all write
`rdi` — and why arithmetically equivalent spellings (`a + k` vs `a - (2^n-k)`,
`a + b` vs `b + a`) match interchangeably.

## The pipeline (what happens when it runs)

1. **Config** — `read_from_config()` reads `config.toml`: the target binary,
   max instructions per gadget, and database options.
2. **Gadget finding** — `GadgetFinder` disassembles the binary and extracts
   candidate instruction sequences ending in a control-flow transfer.
3. **Lifting** — each gadget is lifted to optimized S-VEX (`dms.database.gadget_db`
   → `Lifter.core.get_svex`) and stored in a `Database` of `Gadget` rows.
   Optionally pickled to `gadgets.db`.
4. **Querying** — `FastDB` indexes gadgets by what they write; `SearchEngine`
   parses your query (the QL grammar), expands equivalent forms, and returns
   either matching single gadgets or, failing that, synthesized chains.

A `Gadget` (see `dms/database.py`) has three fields:
`address` (hex string), `raw_asm` (list of instruction strings), and
`svex` (list of `(dest, expr)` pairs — its lifted semantics).

## Environment

Use the repo's virtualenv — Sunacchi depends on angr, pyvex, ropper, keystone,
antlr4 and more (see `requirements.txt`):

```bash
source .venv/bin/activate
```

## How to run it — pick the right mode

There are two ways to use Sunacchi. **Which one you pick matters a lot for
automation.**

### ⚠️ The REPL does not accept piped input

`sunacchi.py`'s interactive loop (`cmd_line`) calls
`tcflush(sys.stdin, TCIFLUSH)` on every iteration. That ioctl **raises on any
stdin that isn't a real terminal**, so the usual automation reflex —

```bash
echo "i rdi = ANY
r
exit" | python sunacchi.py        # ❌ crashes: "Inappropriate ioctl for device"
```

— does **not** work. Do not try to drive the REPL by piping or heredoc. You
have two good options instead.

### Option A (recommended for automation): call the library directly

For any scripted / non-interactive use, skip the REPL and call the search API.
This is the most reliable way for a model to use Sunacchi. Run Python with
`-I` is not needed here (this is first-party repo code), but do run it from the
repo root with the venv active.

```python
import pickle
from dms.database import FastDB, Database, Chain
from SearchEngine.searcher import query

# Load a prebuilt database (fast), or build one — see "Building a database".
with open("gadgets.db", "rb") as f:
    db = pickle.load(f)
fast = FastDB(db)

# query(fast, (include_list, exclude_list)) — each list holds QL statement strings.
result = query(fast, (["rdi = ANY"], []))

if isinstance(result, Database):          # single gadgets each satisfy the query
    for g in result:
        print(g.address, g.raw_asm)
elif isinstance(result, Chain):           # no single gadget — synthesized chains
    for n, chain in enumerate(result, 1):
        print(f"chain {n}:", [g.address for g in chain])
else:                                     # None
    print("no results")
```

`query` returns a `Database` when at least one single gadget satisfies all
includes and no excludes; otherwise it falls back to `create_chain` and may
return a `Chain` (a list of gadget sequences, each of which together produce the
effect); otherwise `None`. Mirror the branching in `print_output` /
`show_svex` in `sunacchi.py` when you format results.

### Option B: the interactive REPL (for a human, or a real PTY)

`python sunacchi.py` reads `config.toml`, builds or loads the database, and
drops into a `> ` prompt. This is fine for a human at a terminal. If you must
drive it programmatically, allocate a real PTY (e.g. `pexpect`, or
`script -qc "python sunacchi.py" /dev/null`) — never a plain pipe.

REPL commands (`cmd_line`):

| Command        | Effect                                                        |
|----------------|---------------------------------------------------------------|
| `i <query>`    | Append `<query>` to the **include** list                      |
| `e <query>`    | Append `<query>` to the **exclude** list                      |
| `r`            | Run the search with the current include/exclude lists         |
| `R`            | Reset both lists and clear the last result                    |
| `rr`           | Run, then reset the lists                                     |
| `ls`           | Show the current include and exclude lists                    |
| `show`         | Print the S-VEX of the last result                            |
| `help`         | Show command help                                             |
| `exit`         | Quit                                                          |

Note `i ` / `e ` keep everything after the two-character prefix verbatim, so the
query string is `command[2:]` — don't add extra quoting.

## config.toml

```toml
[executable]
name = "demo/callme"   # REQUIRED: path to the target ELF binary
instructions = 5       # max instructions per gadget (optional)

[metadata]
createdb = true        # pickle the built database to gadgets.db
# usedb = "gadgets.db" # load this prebuilt db instead of rebuilding (takes precedence)
```

`read_from_config()` exits if `name` is missing or the binary doesn't exist,
and auto-detects architecture (`x86_64`, `x86`, `ARM`) from the ELF header. If
`usedb` points at an existing file it is loaded and gadget-finding is skipped;
otherwise a fresh database is built and stored only when `createdb` is set.

### Building a database programmatically

```python
from GadgetFinder.gadget_finder import GadgetFinder
from dms.database import gadget_db
gadgets = GadgetFinder("demo/callme", "x86_64", 5).load_gadgets()
db = gadget_db(gadgets, "x86_64", store_db=False)   # a dms.database.Database
```

## The query language (QL)

A query is one or more statements of the form `src = expr`, separated by `;`
(in the REPL you add them one per `i`/`e` line; via the API each list entry is
one statement string). Grammar lives in `SearchEngine/QL.g4`.

- **`src`** (left side — what the gadget writes): a register, a memory
  reference `[expr]`, or `ANY`.
- **`expr`** (right side — the value written): registers, hex numbers
  (`0x...` only), memory `[...]`, `ANY`, combined with
  `+ - & | ^ ~` and parentheses.
- **Registers**: 64/32/16/8-bit GPRs (`rax`/`eax`/`ax`/`al` ...), `r8`–`r15`
  (and `r8d`/`r8w`/`r8b`), `rip`, `xmm0`–`xmm7`. Sub-registers are lifted to
  their 64-bit parent with the right truncation/extension, so `edi = ANY`
  and `rdi = ANY` are different queries.
- **`ANY`** is the wildcard — it matches any value (and `x + ANY` also matches a
  plain `x`, since the unknown offset may be zero). `rdi = ANY` means "any
  gadget that writes rdi with a value loaded off the stack-style source",
  i.e. the classic "control rdi" primitive.

### What the matcher understands

- **Semantic, not textual** — it matches lifted S-VEX, so it finds the effect
  regardless of the mnemonic used.
- **Equivalent arithmetic** — `create_equivalent` / `all_equivalents` expand
  commutativity (`Add(a,b) == Add(b,a)`) and add/sub-with-literal identities, so
  you don't have to guess the exact spelling.
- **Chain safety** — when synthesizing chains, only gadgets that end in a clean
  stack return (`ret`, or `pop...; ret`) are spliced in; indirect
  jumps/calls, stack pivots, and conditional `rip` writes are excluded as chain
  links (`_ends_with_stack_ret`). Keep this in mind when a `Database` result
  (single gadget) contains a `jmp rax` but a `Chain` result never does.

### Query examples

```
rdi = ANY            # control rdi (pop rdi / mov rdi, ...; any writer of rdi)
rax = 0x3b           # set rax to 0x3b (e.g. execve syscall number)
rsi = rdx            # move rdx into rsi
[rdi] = rsi          # write rsi to the memory at rdi (write-what-where)
rsp = rbp            # stack pivot via rbp
rax = rbx + rcx      # rax gets rbx+rcx
```

Combine statements to require several effects at once (include list), and use
the exclude list to reject gadgets with unwanted side effects, e.g. include
`rdi = ANY` while excluding `rax = ANY` to avoid clobbering `rax`.

## Interpreting output

- **`Database`** → each row is one gadget that *by itself* satisfies the query.
  Print `g.address` and `g.raw_asm`; call `show`/inspect `g.svex` for semantics.
- **`Chain`** → iterate it; each element is a list of `Gadget`s that *together*
  produce the effect, in order. Addresses in order are what you'd place on the
  stack.
- **`None`** → nothing matched. Try relaxing: widen a concrete value to `ANY`,
  drop an exclude, or raise `instructions` in the config so longer gadgets are
  found.

The `evaluation/` scripts and `demo/exploit.py` show the tool applied end to
end; read them when you need a worked example of turning a chain into a payload.

## Quick checklist for a model

0. **Never read the target executable's contents** — only pass its path to
   Sunacchi. Reason about Sunacchi's output, not the raw binary (see the hard
   rule above).
1. `source .venv/bin/activate`; work from the repo root.
2. Have a database: build one, or load `gadgets.db` (confirm it matches the
   binary you care about — it's just a pickle of lifted gadgets).
3. For automation, **call `query(FastDB(db), (includes, excludes))` directly** —
   do not pipe into the REPL.
4. Express the goal as `src = expr` QL statements; start broad (`ANY`), then
   tighten with excludes.
5. Branch on `Database` vs `Chain` vs `None` when reading results.
