# Väinölang --- A Purpose-Built Systems Language for Väinö OS

**Project:** Möykky / Väinö OS\
**Document:** Language vision, design principles and research
foundations\
**Status:** Research and design proposal\
**Baseline:** Zig 0.16.x-derived Väinölang\
**Date:** 26 November 2026

------------------------------------------------------------------------

## 1. Executive Summary

Väinölang should not aim to become a general-purpose language that
happens to be usable for operating systems. It should become a
**purpose-built systems programming language whose primary design
environment is Väinö OS**.

The goal is not to hide the machine. The goal is to expose the machine
through precise, explicit, compiler-understood abstractions.

Väinölang should combine:

-   Zig's explicit resource management, compile-time capabilities and
    freestanding suitability.
-   Rust's ownership, borrowing and address-stability ideas.
-   Linear type systems' treatment of resources as non-duplicable
    values.
-   Ada/SPARK's contracts, effect descriptions and static verification.
-   Capability architectures such as CHERI's model of bounded authority.
-   Operating-system-specific knowledge of physical memory, virtual
    memory, DMA, MMIO, interrupts and execution contexts.

No existing language provides this complete combination as a ready-made
solution. This is a design opportunity, not proof that a new language is
automatically justified. Väinölang must demonstrate measurable
advantages in the OS it is built to serve.

**Strategic constraint:** Väinö OS must continue to advance
independently of Väinölang. The OS is the product; the language is a
parallel long-term investment. New language capabilities should be
introduced when real OS requirements justify them.

## 2. Existing Foundation: What Väinölang Already Has

The current language is derived from Zig 0.16.x. Most language behaviour
remains Zig-shaped, while the project selectively adopts newer Zig
improvements rather than following upstream releases wholesale.

The current `LANGUAGE.md` describes these implemented divergences:

### 2.1 Implemented language work

-   `vaara "reason" { ... }` marks scoped dangerous operations.
-   With the module's `-fvaara-strict` option enabled, selected pointer
    conversions and function-scope assembly are rejected outside `vaara`
    blocks.
-   `lainaa x` expresses a read-only borrow.
-   `lainaa mut x` expresses an exclusive mutable borrow.
-   `luovuta x` explicitly moves ownership and marks the source binding
    as moved-from.
-   The current borrow and move checks are compiler-enforced, not merely
    style rules.
-   The `vaino` support module centralises selected capability-rights
    and MMIO-related helpers.
-   `@divCeil` has been selectively adopted from newer Zig development.

The documented M2 implementation was validated on an LLVM stage3
compiler based on `0.16.0-dev.36`, with the listed positive and negative
tests and the full `test-cases` suite passing at the time recorded in
`LANGUAGE.md`.

### 2.2 Current limitations that must remain visible

The current memory model is deliberately a pragmatic subset, not a
complete borrow checker.

Documented limitations include:

-   Borrow and move analysis is primarily based on plain identifiers.
-   Field and index paths are not comprehensively tracked.
-   Transitive handle aliases are not comprehensively tracked.
-   Some block-result and call-result escape paths are unchecked.
-   Borrow checking is lexical and does not perform general lifetime
    inference.
-   `vaara` strict enforcement is currently opt-in per module.
-   Capability lending as a direct extension of ownership and borrowing
    remains a future design direction.
-   A distinct Väinölang error model has not yet been specified.
-   A Väinölang-owned module, compile-time, standard-library and build
    model remains future work.

These limits are not defects to conceal. They define the boundary
between current behaviour and future design.

**Source of truth:** the current compiler implementation and the
project's `LANGUAGE.md` take precedence over this proposal. This
document describes intended research directions; it does not declare
planned features implemented.

## 3. Design Goals

Väinölang should optimise for the following properties, in this order:

1.  **Memory and resource safety without mandatory garbage collection.**
2.  **Explicit authority and capability discipline.**
3.  **Precise hardware control without unnecessary assembly.**
4.  **Predictable execution and resource use in kernel contexts.**
5.  **Safe concurrency, including interrupt and device interaction.**
6.  **Freestanding operation with no unnecessary runtime assumptions.**
7.  **Compile-time validation and generation for system structures.**
8.  **Verifiability and auditable unsafe boundaries.**
9.  **A compiler and toolchain that can be maintained by a small
    project.**
10. **Selective compatibility with useful Zig developments, without
    making upstream compatibility the language's purpose.**

### 3.1 Non-goals

Väinölang should not initially aim to:

-   Replace every use of Zig in the wider ecosystem.
-   Become a general-purpose application language.
-   Require garbage collection.
-   Eliminate all assembly as an ideological objective.
-   Prove every program correct automatically.
-   Reimplement LLVM.
-   Recreate all of Zig's standard library before there is a concrete
    need.
-   Adopt every Rust feature or reproduce Rust's entire type system.
-   Make every hardware operation safe by pretending that hardware has
    no sharp edges.

The language must preserve an explicit route to low-level operations.
Safety should come from making authority, invariants and dangerous
operations visible and checkable---not from hiding the machine.

## 4. The Core Idea: Memory Is More Than an Address

A general-purpose language often treats a pointer primarily as a typed
address. A systems language must reason about more.

For Väinölang, a memory reference may need to express:

-   **Location:** where the memory is.
-   **Extent:** which bytes may be accessed.
-   **Ownership:** who is responsible for the region.
-   **Permission:** which operations are allowed.
-   **Lifetime:** how long the reference remains valid.
-   **Stability:** whether the object may move.
-   **Execution context:** where and when access is legal.
-   **Device relationship:** whether a CPU, DMA-capable device or
    another processor may access it.
-   **Provenance:** from which existing authority the reference was
    derived.

These properties should not necessarily be bundled into one enormous
pointer type. The language should define a coherent model in which the
compiler can check the properties that are statically knowable, while
runtime and hardware mechanisms enforce the rest.

This is the central proposed identity of Väinölang:

> **A memory reference is not merely an address. It is a typed, bounded
> and time-limited authority to access a resource under defined
> conditions.**

## 5. Proposed Language Model

The following are design targets, not current features.

### 5.1 Ownership, borrowing and lifetimes

Build on the existing `luovuta`, `lainaa` and `lainaa mut` constructs.

Long-term targets:

-   Track ownership through fields, arrays, slices, aggregates and
    nested structures.
-   Track aliases and derived references.
-   Detect use-after-move and double moves across supported control-flow
    paths.
-   Prevent mutable and incompatible shared access to the same region.
-   Prevent references from escaping the owner's valid lifetime.
-   Introduce lifetime or region reasoning where lexical checking is
    insufficient.
-   Support explicit ownership transfer between kernel subsystems.
-   Make partial moves and reinitialisation rules precise.
-   Define sound behaviour for generic functions and compile-time
    evaluation.

The objective is not to copy Rust's syntax or every detail of its borrow
checker. Rust demonstrates the value of static ownership and borrowing;
Väinölang should choose the least complex model that safely expresses
its kernel and driver requirements.

### 5.2 Linear resources

Explore linear or affine types for resources whose lifecycle must be
explicit.

Candidate resources include:

-   Physical memory frames.
-   DMA buffers and descriptors.
-   Page-table ownership.
-   Device handles.
-   Interrupt registrations.
-   Locks and guards.
-   I/O queue entries.
-   File and socket handles.
-   Capability tokens.
-   Service and session handles.

A linear resource should not be duplicated freely. Its lifecycle should
make it difficult or impossible to forget release, release twice, or use
it after consumption.

The exact distinction between *linear* (must be consumed exactly once)
and *affine* (may be consumed at most once) needs deliberate design.
Some OS resources need explicit disposal; others may be safely abandoned
or reclaimed by an enclosing owner.

Austral is a useful research reference because it makes linear resources
and capability-style APIs explicit, while also discussing the trade-offs
between simplicity, ergonomics and exception handling.

### 5.3 Pinning and address stability

Some kernel objects must remain at a stable address after they become
visible to other structures or devices.

Potential cases:

-   Intrusive linked-list nodes.
-   Self-referential structures.
-   DMA descriptor rings.
-   Interrupt and completion structures.
-   Objects referenced by hardware or asynchronous operations.

Rust's `Pin` demonstrates a useful abstraction: after a value is pinned,
safe code must not move it in a way that invalidates address-sensitive
invariants.

Väinölang should investigate a native address-stability model. It must
define:

-   When an object becomes pinned.
-   Whether pinning is permanent for the object's lifetime.
-   Which operations are permitted while pinned.
-   How destruction and device completion interact.
-   Whether pinning applies to a value, a memory region or a specific
    allocation.
-   How pinning composes with ownership transfer and DMA.

Pinning is not a replacement for ownership or lifetime checking. It
addresses a different property: stability of location.

### 5.4 Initialization tracking

The compiler should distinguish allocated storage from valid,
initialized values.

Potential guarantees:

-   No read of uninitialized fields.
-   Safe partial initialization of aggregates.
-   Explicit construction of hardware-visible structures.
-   Correct handling of unions and tagged variants.
-   No accidental use of a value before all required invariants hold.
-   Clear rules for zeroed memory versus initialized values.

This is especially important for page tables, descriptors, interrupt
frames and structures shared with devices.

### 5.5 Typed memory domains

Investigate whether memory domains should be represented by distinct
types or compiler-understood abstractions.

Candidate domains:

-   Stack memory.
-   General heap memory.
-   Kernel heap memory.
-   Physical memory frames.
-   Virtual memory mappings.
-   MMIO regions.
-   DMA-coherent memory.
-   DMA streaming-mapped memory.
-   Per-CPU memory.
-   Interrupt-safe or preallocated memory pools.
-   Static and compile-time storage.

The compiler should prevent accidental interchange of physically
distinct concepts---for example, treating a physical address as an
ordinary virtual pointer without an explicit mapping operation.

Do not assume every domain needs a new primitive type. Some may be
library abstractions backed by a smaller set of language rules.

## 6. Hardware as a First-Class Language Domain

Väinölang should expose machine operations directly and precisely.

### 6.1 Address spaces and memory access

Potential language-level facilities:

-   Distinct physical and virtual address types.
-   Explicit address-space conversion.
-   Typed MMIO access.
-   Volatile access semantics.
-   Explicit memory barriers.
-   Atomic operations with defined memory ordering.
-   Architecture-specific intrinsics.
-   CPU feature detection.
-   Control-register and MSR access.
-   Cache maintenance operations where required.
-   Interrupt enable/disable and state save/restore primitives.

The language must not conflate `volatile`, atomics and memory barriers.
They solve different problems:

-   Volatile concerns observable accesses, especially to memory-mapped
    hardware.
-   Atomics define synchronisation between concurrent execution agents
    under a memory model.
-   Barriers constrain ordering at the compiler, CPU or device interface
    as specified by the target architecture.

Zig 0.16's published language reference lists some atomic documentation
as TODO and describes async functions as having regressed, with a
lower-level I/O-oriented direction planned. This is a concrete example
of why Väinölang should evaluate upstream features against its own
requirements rather than assume the host language already provides a
complete OS concurrency model.

### 6.2 DMA as an ownership protocol

DMA is not just a pointer passed to a device.

The language and OS APIs should model transitions such as:

1.  CPU owns and prepares a buffer.
2.  The OS validates size, alignment, mapping and device permissions.
3.  Ownership or access authority is transferred to the device.
4.  The CPU does not access the buffer in ways forbidden during device
    ownership.
5.  Completion or cancellation is observed.
6.  Required cache synchronisation occurs.
7.  Ownership returns to the CPU or the buffer is safely retired.

The exact rules depend on hardware coherence, IOMMU support and the DMA
mapping API. The language should make these transitions explicit without
pretending that a type checker alone can verify device behaviour.

### 6.3 Execution contexts

Explore context types or effect constraints for code that runs under
different restrictions.

Examples:

-   Normal kernel context.
-   Interrupt context.
-   Non-blocking context.
-   No-allocation context.
-   Preemption-disabled context.
-   Per-CPU context.
-   Device-completion context.

A function could declare that it is legal only in a particular context,
or that it has restrictions such as *does not block* or *does not
allocate*.

The compiler should reject known-invalid calls---for example, calling a
potentially blocking function from a context where blocking is
forbidden.

This requires a sound effect model and explicit treatment of indirect
calls, function pointers and external code.

## 7. Concurrency and Synchronisation

Memory safety alone does not make concurrent code correct.

Väinölang should investigate:

-   A well-defined atomic memory model.
-   Explicit memory-order semantics.
-   Ownership-aware locks and lock guards.
-   Reader/writer synchronisation.
-   Interrupt-safe locking rules.
-   Per-CPU data access.
-   Safe publication of shared objects.
-   Data-race prevention where statically possible.
-   Deadlock-resistant API patterns.
-   Lock-free primitives where justified.
-   Clear rules for interactions between CPU threads, interrupts and DMA
    devices.

The language should not promise that all deadlocks can be prevented
statically. Instead, it should make lock ordering, blocking behaviour
and context restrictions expressible and checkable.

## 8. Contracts, Effects and Verification

Ada/SPARK provides a valuable model for specifying what a subprogram
requires and guarantees.

Väinölang should consider optional, progressively stronger contracts.

### 8.1 Preconditions and postconditions

A function may state:

-   Preconditions that callers must satisfy.
-   Postconditions that the implementation must establish.
-   Invariants that must remain true.
-   Bounds on values and indices.
-   Relationships between inputs and outputs.

Illustrative pseudocode---not proposed final syntax:

``` text
function allocate_page(...)
    requires free_pages > 0
    ensures result.is_owned
    ensures free_pages == old(free_pages) - 1
```

### 8.2 Effects and global state

Investigate declarations of:

-   Which global state a function reads.
-   Which global state it modifies.
-   Which resources it consumes.
-   Which capabilities it requires.
-   Whether it allocates.
-   Whether it blocks.
-   Whether it may fail or panic.

SPARK's `Global` and `Depends` aspects are useful references for
describing global effects and data dependencies.

A Väinölang effect model should begin small. It should not become a
complex annotation system that programmers cannot keep accurate.

### 8.3 Verification levels

Separate different levels of assurance:

1.  Compiler-enforced type and ownership rules.
2.  Static analysis of bounds, arithmetic and control flow.
3.  Runtime assertions and diagnostic checks.
4.  Formal proof of selected functions or modules.
5.  Integration tests and hardware fault-injection tests.
6.  System-level evidence on documented hardware.

A successful compilation is not a proof of system correctness.

## 9. Error Handling and Failure Semantics

Väinölang's error model remains an open design area.

The language should preserve explicit, freestanding-friendly error
handling without mandatory hidden allocation.

Investigate clear distinctions between:

-   Expected recoverable errors.
-   Resource exhaustion.
-   Device and I/O errors.
-   Cancellation and timeout.
-   Programmer errors and violated invariants.
-   Unrecoverable kernel failures.

The language should make it clear which operations may fail and ensure
that failure paths do not silently discard owned resources.

Linear resources and exception-like control flow require particular
care: every exit path must preserve or dispose of resources according to
explicit rules.

Do not settle the final syntax before the semantics and interaction with
ownership have been specified.

## 10. Compile-Time Programming and System Description

Zig's compile-time programming is a major strength worth preserving.

Väinölang should explore compiler-checked generation and validation of:

-   Register maps.
-   Interrupt tables.
-   ABI structures.
-   Page-table formats.
-   Capability tables.
-   Device descriptions.
-   CPU feature configurations.
-   System-call tables.
-   Static resource budgets.
-   Hardware-specific code paths.
-   Kernel configuration and feature selection.

Compile-time code should eventually have language-defined semantics
rather than being an accidental dependency on Zig implementation
details.

The goal is not to move arbitrary runtime complexity into compile time.
It is to validate static system structure before the OS boots.

## 11. Modules, ABI and Toolchain Independence

Long-term language independence may require Väinölang-owned designs for:

-   Module boundaries and visibility.
-   Kernel, driver and userland layering.
-   Stable and versioned ABI definitions.
-   Calling conventions and data layout.
-   ELF and linker integration.
-   Freestanding targets.
-   Build descriptions.
-   Reproducible builds.
-   Debug information and source-level debugging.
-   Compiler diagnostics and static analysis integration.

This work should be delayed until the language semantics require it.

LLVM should remain a candidate backend rather than an ideological
dependency to either preserve forever or replace immediately. The
project should minimise the amount of compiler infrastructure it must
own and maintain.

## 12. What Existing Languages and Projects Teach

No single reference should be copied wholesale. Each demonstrates a
particular design technique.

### 12.1 Zig --- explicit low-level programming

Useful ideas:

-   No mandatory garbage collector.
-   No default allocator hidden in ordinary code.
-   Explicit allocator passing.
-   Compile-time programming.
-   Direct control over data layout and low-level operations.
-   Freestanding and kernel suitability.

Lesson for Väinölang: retain explicit control and avoid hidden runtime
obligations.

### 12.2 Rust --- ownership, borrowing and pinning

Useful ideas:

-   Ownership and borrowing as language-enforced rules.
-   Prevention of many use-after-free and aliasing errors.
-   Pinning for address-sensitive data.
-   Safe abstractions around unsafe operations.

Lesson for Väinölang: static memory safety can be practical, but address
stability and device interaction require additional concepts beyond
ordinary borrowing.

### 12.3 Austral --- linear resources and capabilities

Useful ideas:

-   Linear types for resources that must not be duplicated.
-   Explicit resource lifecycle.
-   Capability-style APIs.
-   A deliberate preference for a smaller, understandable type system.

Lesson for Väinölang: resource safety can extend beyond memory to
handles, locks, services and authority tokens. Also study the trade-offs
between linearity, borrowing and error handling.

### 12.4 Ada and SPARK --- contracts and static proof

Useful ideas:

-   Preconditions and postconditions.
-   Invariants.
-   Global-state and data-dependency descriptions.
-   Static analysis and proof of selected properties.

Lesson for Väinölang: a language can describe not only what types a
function accepts, but what it promises and what state it may affect.

### 12.5 CHERI --- hardware-enforced authority

Useful ideas:

-   Capabilities combine an address with bounds and permissions.
-   Capability validity is protected by hardware metadata.
-   Authority can be narrowed but not arbitrarily increased.
-   Capabilities can represent access to services as well as memory.

Lesson for Väinölang: capability security and memory safety are related
but distinct. A software language can model authority, while hardware
such as CHERI can enforce some properties below the language level.

CHERI is an architectural research direction, not an assumption that
Möykky hardware will support CHERI.

### 12.6 seL4 --- formal verification of an operating-system kernel

Useful ideas:

-   A formal specification can be connected to implementation
    correctness.
-   Selected configurations have machine-checked proofs.
-   Binary correctness has been established for specific supported
    configurations.
-   Proof assumptions and excluded components are explicitly documented.

Lesson for Väinölang: the language should make verification easier, but
a safe language does not itself prove an OS correct. Specifications,
trusted boundaries, hardware assumptions and proof evidence still
matter.

seL4's published assumptions are especially instructive: assembly, boot
code, hardware behaviour, cache/TLB management and DMA assumptions
remain important parts of the assurance story.

## 13. Proposed Development Priorities

These are research priorities, not a committed implementation schedule.

### Priority 1 --- Complete the memory model

-   Expand ownership tracking beyond plain identifiers.
-   Track field, index and aggregate access paths.
-   Improve alias and escape analysis.
-   Define lifetime and region semantics.
-   Specify partial moves and initialisation.
-   Add soundness-focused positive and negative tests.

### Priority 2 --- Connect capabilities to ownership

-   Define capability transfer as an authority-limited borrow or move
    where appropriate.
-   Specify revocation semantics.
-   Define how memory-region ownership and capability rights interact.
-   Prevent authority amplification through derived references.
-   Clarify which guarantees are compile-time, runtime or
    hardware-enforced.

### Priority 3 --- Model address stability and device memory

-   Design pinning or an equivalent address-stability mechanism.
-   Define physical and virtual address types.
-   Specify MMIO access.
-   Specify DMA ownership and synchronisation transitions.
-   Test device lifecycle and cancellation cases.

### Priority 4 --- Define execution contexts and concurrency

-   Specify atomics and memory ordering.
-   Define interrupt and non-blocking contexts.
-   Add no-allocation or bounded-allocation constraints where useful.
-   Model lock ownership and interrupt-safe locking.
-   Test concurrent and interrupt-driven scenarios.

### Priority 5 --- Add contracts and effects

-   Start with function preconditions and postconditions.
-   Add global-state and resource-effect descriptions.
-   Integrate static analysis.
-   Select a small number of kernel components for stronger
    verification.

### Priority 6 --- Gradually own the toolchain

-   Define the language's semantic compatibility policy.
-   Keep upstream Zig changes in a reviewed adoption process.
-   Version language divergences.
-   Develop Väinölang-native module and build concepts only when
    justified.
-   Preserve reproducible compiler and OS builds.

## 14. How to Decide Whether a Feature Belongs in Väinölang

Every proposed language feature should answer these questions:

1.  Which real Väinö OS problem does it solve?
2.  Can the problem be solved adequately by a library or coding
    convention?
3.  What new guarantees does the compiler provide?
4.  What is the runtime and code-size cost?
5.  Does it preserve direct hardware control?
6.  Does it complicate the compiler disproportionately?
7.  Can its semantics be explained precisely?
8.  Can it be tested with positive and negative compiler tests?
9.  Does it interact soundly with ownership, capabilities and error
    handling?
10. Does it make OS code easier to review and maintain?

A feature should not be added merely because another language has it.

## 15. The Definition of Success

Väinölang succeeds when it makes Väinö OS measurably safer, more
predictable and easier to maintain than the same system would be using
the unmodified Zig baseline.

Evidence should include:

-   Fewer unstructured raw-pointer operations.
-   Auditable and shrinking dangerous-code boundaries.
-   Compiler rejection of realistic memory and resource misuse cases.
-   Explicit DMA and device ownership transitions.
-   Clear concurrency and interrupt-context rules.
-   Reproducible low-level code generation.
-   No unacceptable runtime or performance overhead.
-   Reduced complexity in kernel and driver implementations.
-   Documented limitations and trusted assumptions.

The aim is not to claim that all bugs are impossible. The aim is to make
important classes of errors unrepresentable, make remaining dangerous
operations explicit, and provide evidence for the properties that
matter.

## 16. Relationship to Möykky and Väinö OS

The project has three distinct responsibilities:

-   **Möykky defines the product promises.**
-   **Väinö OS implements the product and its system architecture.**
-   **Väinölang evolves to express and enforce the requirements
    discovered while building the OS.**

The language must not block OS progress.

Väinö OS continues on its current Zig 0.16-derived foundation while
Väinölang develops in parallel. New language features should enter
production only after they have a precise specification, compiler tests,
documented limitations and a real OS use case.

This keeps the language grounded in engineering reality rather than
speculative completeness.

## 17. Guiding Principle

> **Do not hide the machine. Make the machine, memory, authority and
> resource lifecycle understandable to the compiler.**

Väinölang does not need to be the best language for every kind of
software.

It should become an exceptionally good language for building and
maintaining Väinö OS.

The long-term ambition is a language in which the most dangerous parts
of operating-system development---memory ownership, device access, DMA,
concurrency, interrupts and authority transfer---are explicit and
increasingly checkable.

**Zig is the starting point. Väinölang is the destination.**

------------------------------------------------------------------------

## References

The references below support the research comparisons and design
inspirations. They do not imply that Väinölang has implemented the cited
features.

### Project source

**\[P1\] Väinölang --- `LANGUAGE.md`.** Current project description,
implementation status, memory model, divergence registry and design
principles. User-provided project document, 26 November 2026.

### Zig

**\[1\] Zig 0.16.0 Documentation.** Official language documentation.\
https://ziglang.org/documentation/0.16.0/

Relevant topics include memory management, allocators, compile-time
parameters, atomics, async status and address-space casts.

### Rust

**\[2\] The Rust Programming Language --- Understanding Ownership.**\
https://doc.rust-lang.org/book/ch04-00-understanding-ownership.html

**\[3\] Rust Standard Library --- `std::pin`.**\
https://doc.rust-lang.org/std/pin/

Explains address stability, self-referential structures and the role of
pinning.

**\[4\] Linux Kernel Documentation --- Rust.**\
https://docs.kernel.org/rust/

Describes the separation between generated bindings and reviewed
abstractions that encapsulate unsafe kernel interfaces.

### Linear types and capabilities

**\[5\] The Austral Language Specification.**\
https://austral-lang.org/spec/spec.html

Discusses linear types, resource lifecycle, borrowing, capabilities, and
the trade-offs involved in linearity and exceptions.

### Ada and SPARK

**\[6\] SPARK Reference Manual --- Subprograms.**\
https://docs.adacore.com/spark2014-docs/html/lrm/subprograms.html

Documents contracts and the `Global` and `Depends` aspects.

**\[7\] SPARK Reference Manual --- Language-Defined Aspects and
Attributes.**\
https://docs.adacore.com/spark2014-docs/html/lrm/language-defined-aspects-and-attributes.html

Lists SPARK-specific aspects including `Pre`, `Post`, `Global`,
`Depends`, `Contract_Cases` and state-related aspects.

### CHERI

**\[8\] CHERI Alliance --- Capabilities.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/capabilities/

Explains capability references, bounds, permissions, tags, authority
derivation and compartmentalisation.

**\[9\] CHERI Alliance --- Bounds.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/bounds/

Explains spatial bounds, subobject bounds and limitations such as
temporal safety.

**\[10\] CHERI Alliance --- Permissions.**\
https://cheri-alliance.github.io/build/technology/cheri-capabilities/permissions/

Explains least-privilege permissions and the distinction between data
access and capability authority.

### Formal verification and seL4

**\[11\] seL4 --- Proofs.**\
https://sel4.net/Verification/proofs.html

Summarises functional correctness, binary correctness and security proof
claims for verified configurations.

**\[12\] seL4 --- What the Proofs Assume.**\
https://www.sel4.systems/Verification/assumptions.html

Documents assumptions concerning assembly, hardware, boot code, virtual
memory, DMA and information-flow channels.

**\[13\] seL4 --- Frequently Asked Questions.**\
https://sel4.net/About/FAQ.html

Clarifies the meaning and limits of the verification claims.

------------------------------------------------------------------------

## Research and interpretation notes

-   The description of current Väinölang behaviour is derived from
    project source \[P1\].
-   Zig, Rust, Austral, SPARK, CHERI and seL4 are used as comparative
    references, not as claims that their designs can be combined without
    trade-offs.
-   The proposed Väinölang features are design recommendations and
    research questions, not implemented functionality.
-   The claim that no existing language provides the complete proposed
    combination is a scoped assessment of the references reviewed here,
    not a mathematically provable claim that no such language exists.
-   Formal verification proves stated properties under stated
    assumptions. It does not establish that a system satisfies every
    user expectation or is immune to every hardware, operational or
    security failure.
