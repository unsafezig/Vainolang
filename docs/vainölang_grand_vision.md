# Väinölang — Grand Vision Roadmap

**Long-Term Language Architecture and Development Direction**

| | |
|---|---|
| **Project** | Väinölang |
| **Primary operating system** | Zinux / Väinö OS |
| **Initial compiler foundation** | Zig 0.16.x |
| **Target** | An independent, hardware-oriented, mathematically precise and memory-safe systems programming language |
| **Horizon** | 2027 and beyond |
| **Document type** | Strategic roadmap |

---

## 1. The Grand Vision

Väinölang is a systems programming language designed to serve as the primary implementation language of Zinux and Väinö OS.

It begins as a deliberate evolution of Zig, but its destination is an independent language with its own semantics, compiler frontend, development tools and build infrastructure.

The language is designed around the requirements of operating systems and low-level software.

Its ultimate purpose is to make it possible to develop an entire operating system using one coherent programming language, without sacrificing direct hardware control, predictable performance or memory safety.

Väinölang aims to combine five fundamental capabilities:

1. **Mathematical precision** — operations, numerical types and memory boundaries have explicit and predictable semantics.
2. **Memory safety** — ownership, borrowing and resource lifetimes are controlled and checked wherever practical.
3. **Capability security** — access to memory, devices and privileged operations is governed by explicit authority.
4. **Hardware control** — processors, memory, interrupts and devices are directly accessible through well-defined language capabilities.
5. **Compiler verification** — important system invariants can be checked before the resulting software is executed.

These capabilities are not independent language features. They form one integrated design philosophy.

The goal is not to hide the machine behind abstractions.

The goal is to make programming the machine more precise, understandable and verifiable.

Zig is the starting point. Väinölang is the destination.

---

## 2. Foundational Principles

These principles govern the entire evolution of Väinölang.

### 2.1 Zinux drives language development

Zinux is the primary consumer and development environment of Väinölang.

Language features should originate from actual operating system requirements or clearly demonstrated improvements to systems programming.

Zinux must never become dependent on unfinished language experiments.

The language exists to support the operating system, not the other way around.

### 2.2 Independence is the destination

Zig provides the initial compiler and language foundation.

Compatibility is maintained where it is useful, but it is not a permanent requirement.

Väinölang gradually establishes ownership of:

- Language semantics
- Native syntax
- Compiler frontend
- Type system
- Memory model
- Build infrastructure
- ABI definitions
- Development tools
- Core language facilities

Existing infrastructure should be replaced only when a native solution provides a meaningful benefit.

### 2.3 Hardware must remain visible

The language must expose the underlying machine.

Programmers must be able to control:

- Physical and virtual memory
- CPU instructions
- Registers
- Interrupts
- Atomic operations
- Memory barriers
- DMA
- MMIO
- Device interfaces
- Architecture-specific functionality

Abstractions should simplify repetitive work without removing necessary hardware control.

### 2.4 Safety must be practical and enforceable

The language should prevent invalid operations wherever possible.

However, safety mechanisms must remain suitable for kernel development.

The objective is not to make every operation impossible without a proof. It is to make dangerous assumptions explicit, restrict accidental misuse and provide meaningful compiler guarantees.

### 2.5 No unnecessary runtime

Väinölang must remain suitable for freestanding development.

It must not require:

- Garbage collection
- Mandatory heap allocation
- Hidden runtime initialization
- Unnecessary operating system services
- Implicit resource destruction

Runtime support may exist where useful, but it must remain explicit and optional.

### 2.6 Performance is fundamental

Compile-time guarantees are preferred over runtime overhead.

The language must support predictable machine-level behavior and efficient code generation.

Safety and performance should be designed together rather than treated as opposing goals.

### 2.7 Development proceeds deliberately

Every major language change requires research, design, implementation, testing and documentation.

No major architectural decision should be rushed merely to advance a roadmap phase.

---

## 3. Language Identity

Väinölang will establish its own identity gradually.

One defining characteristic is the use of Finnish syntax for deliberately introduced Väinölang-native language features.

### 3.1 Finnish-native syntax

Features inherited from Zig retain their existing syntax unless there is a specific reason to change it.

Väinölang-native features use Finnish terminology.

Examples:

| Feature | Syntax |
|---|---|
| Borrowing | `lainaa` |
| Mutable borrowing | `lainaa mut` |
| Ownership transfer | `luovuta` |
| Dangerous scope | `vaara` |

Inherited syntax includes:

| Feature | Syntax |
|---|---|
| Constants | `const` |
| Variables | `var` |
| Functions | `fn` |
| Structures | `struct` |
| Enumerations | `enum` |

This distinction makes the language's evolution visible.

A programmer can identify whether a feature originates from the Zig foundation or represents an intentional Väinölang design decision.

Finnish-native syntax is part of the language identity, not merely a naming convention.

English aliases are not planned for the initial native syntax model.

Internal compiler terminology, diagnostics identifiers and implementation structures may remain English.

### 3.2 Controlled divergence

Väinölang must not diverge from Zig merely to become different.

Every intentional divergence must:

1. Solve a real problem or provide a meaningful improvement.
2. Have explicitly defined semantics.
3. Be implemented in the compiler.
4. Have positive and negative tests.
5. Be documented.
6. Be validated against Zinux where relevant.

### 3.3 Language specification

As Väinölang establishes independent semantics, its documentation must progressively become an authoritative language specification.

The specification must distinguish:

- Implemented behavior
- Accepted language semantics
- Transitional Zig behavior
- Planned functionality
- Experimental functionality

The compiler implementation remains the source of truth for actual behavior during the transition, but undocumented implementation behavior must not silently become permanent language design.

---

## 4. Development Architecture and Governance

Väinölang and Zinux develop together while maintaining separate responsibilities.

The operating system must remain functional independently of unfinished language development.

### 4.1 Branch-based development model

The standard development cycle is:

1. Establish a validated Zinux main baseline.
2. Create a dedicated development branch.
3. Develop the relevant Väinölang changes.
4. Test the compiler and language semantics.
5. Validate against real Zinux consumer code.
6. Perform architecture and QEMU integration testing where applicable.
7. Resolve regressions.
8. Integrate the validated result into Zinux main.
9. Continue operating system development from the updated baseline.

This cycle repeats throughout the project's lifetime.

### 4.2 Main branch protection

Zinux main must never depend on unfinished experimental language features.

The operating system must retain a working and reproducible development environment.

A language experiment that is not ready for integration remains isolated.

### 4.3 Consumer-driven design

Zinux is the primary environment for discovering language requirements.

The language must not force unnecessary complexity into the operating system.

When an abstraction creates more problems than it solves, the abstraction must be reconsidered.

### 4.4 Scope classification

Every proposed language capability belongs to one of three categories.

**Core direction**

A fundamental part of Väinölang's intended identity.

**Conditional capability**

A capability that should be developed when actual Zinux requirements justify it.

**Research direction**

An area worth investigating without committing to a particular implementation.

These classifications prevent the roadmap from becoming an unconditional implementation contract.

---

## 5. Grand Development Roadmap

The following phases describe the long-term architectural direction.

They are not fixed annual milestones.

Phases may overlap, and their implementation order can change when actual requirements justify it.

Every major area receives its own detailed design document before implementation decisions are finalized. Those documents live in [`docs/design/`](design/README.md) and are the operational bridge between this roadmap (the *what* and *why*) and the compiler implementation (the *how*).

### 5.0 Design Document Map

Each phase has one design document. The document follows the decision framework in §7 and separates accepted decisions, proposed designs, open research questions and deferred functionality.

| Phase | Design document | Status |
|---|---|---|
| I — Foundations & Independence | [`design/phase-01-language-foundations.md`](design/phase-01-language-foundations.md) | active |
| II — Ownership & Memory Safety | [`design/phase-02-ownership-memory-safety.md`](design/phase-02-ownership-memory-safety.md) | active (core implemented) |
| III — Mathematical & Numerical Semantics | [`design/phase-03-numerical-semantics.md`](design/phase-03-numerical-semantics.md) | designed |
| IV — Unified Memory & Capability | [`design/phase-04-memory-capability.md`](design/phase-04-memory-capability.md) | designed |
| V — DMA & Hardware Ownership | [`design/phase-05-dma-hardware-ownership.md`](design/phase-05-dma-hardware-ownership.md) | active |
| VI — Native Hardware & Driver | [`design/phase-06-native-hardware-driver.md`](design/phase-06-native-hardware-driver.md) | designed |
| VII — Concurrency & Multiprocessor Safety | [`design/phase-07-concurrency.md`](design/phase-07-concurrency.md) | designed |
| VIII — Security, Secrets & Cryptography | [`design/phase-08-secrets-cryptography.md`](design/phase-08-secrets-cryptography.md) | active (consumer pull) |
| IX — Compiler Verification | [`design/phase-09-verification.md`](design/phase-09-verification.md) | designed |
| X — Independent Compiler & Toolchain | [`design/phase-10-independent-toolchain.md`](design/phase-10-independent-toolchain.md) | research |
| XI — Language Core & Ecosystem | [`design/phase-11-language-core-ecosystem.md`](design/phase-11-language-core-ecosystem.md) | research |
| XII — Complete OS Support | [`design/phase-12-complete-os-support.md`](design/phase-12-complete-os-support.md) | research |

Status vocabulary is defined in [`docs/design/README.md`](design/README.md). "Active" phases are currently pulled by concrete Zinux work; "designed" phases have a committed architecture awaiting a consumer requirement; "research" phases are investigated without an implementation commitment (per §4.4 scope classification).

### Phase I — Language Foundations and Independence

**Scope classification: Core direction**

Establish the fundamental language identity and the boundaries between inherited Zig functionality and Väinölang-native semantics.

Long-term objectives:

- Establish independent language semantics.
- Define the rules governing divergence from Zig.
- Establish Finnish-native syntax conventions.
- Develop an authoritative language specification.
- Define language versioning and compatibility policies.
- Establish compiler diagnostics conventions.
- Define the relationship between language features and compiler implementation.
- Maintain controlled compatibility during the transition.

The language should become increasingly independent without requiring unnecessary rewrites.

**Destination:** Väinölang has a clearly defined identity and an independently documented language model.

### Phase II — Ownership and Memory Safety

**Scope classification: Core direction**

Develop a practical and increasingly comprehensive ownership model.

The existing `lainaa`, `luovuta` and `vaara` mechanisms provide the foundation.

Long-term objectives:

- Ownership tracking
- Borrow checking
- Explicit resource transfers
- Resource lifetime management
- Error-path ownership validation
- Partial moves where justified
- Alias safety
- Memory boundary checking
- Resource cleanup semantics
- Dangerous-operation auditing

The initial model should remain deliberately conservative.

More sophisticated analysis must be justified by real Zinux development requirements.

The language must define resource behavior across normal returns, errors, deferred cleanup, cancellation, panic and abort.

Complete guarantees must not be claimed where the compiler cannot establish them.

**Destination:** Memory ownership and resource lifetimes become explicit, predictable and compiler-enforced wherever practical.

### Phase III — Mathematical and Numerical Semantics

**Scope classification: Core direction**

Make numerical operations precise and predictable.

Long-term objectives:

- Checked arithmetic
- Wrapping arithmetic
- Saturating arithmetic
- Explicit overflow behavior
- Division and remainder semantics
- Signed and unsigned integer rules
- Floating-point semantics
- Strong numerical types
- Bounded integer types
- Compile-time constraints
- Alignment and size guarantees
- Address arithmetic

The language must define behavior consistently across optimization and build modes.

Semantic types should prevent accidental mixing of unrelated quantities.

Examples include:

- Bytes
- Pages
- Alignment
- Physical addresses
- Virtual addresses
- Device addresses
- CPU identifiers
- Interrupt identifiers

Full dependent types are not a prerequisite.

The objective is to introduce mathematical precision incrementally, without unnecessary type-system complexity.

**Destination:** Numerical and address-related operations have explicit semantics suitable for low-level systems software.

### Phase IV — Unified Memory and Capability Architecture

**Scope classification: Core direction**

Unify memory ownership, access permissions and capability security.

Long-term objectives:

- Explicit memory regions
- Distinct address-space types
- Memory permission models
- Ownership-aware capability interfaces
- Read and write authority
- Shared and exclusive access
- Mapping lifecycle management
- Memory isolation
- Capability transfer and revocation semantics

Physical, virtual, kernel, user, MMIO and DMA address spaces must not be treated as interchangeable.

The language and Zinux capability architecture should increasingly share one coherent model.

**Destination:** Memory access is governed by explicit ownership, permissions and authority.

### Phase V — DMA and Hardware Resource Ownership

**Scope classification: Core direction**

Model the relationship between CPU memory and independent hardware access.

Long-term objectives:

- DMA ownership transitions
- Buffer lifecycle management
- Completion synchronization
- Cancellation and timeout semantics
- Device failure handling
- IOMMU integration
- Device isolation
- Interrupt-driven completion
- Resource recovery

The distinction between static and dynamic guarantees is fundamental.

The compiler can check valid ownership transitions, permitted operations and required synchronization paths.

Runtime mechanisms must verify actual hardware events, including device completion, cancellation and reset.

A timeout alone must never be treated as proof that a device has stopped accessing memory.

**Destination:** CPU and device ownership transitions are explicitly controlled and integrated with the memory model.

### Phase VI — Native Hardware and Driver Architecture

**Scope classification: Core direction**

Make hardware and driver programming a first-class strength of Väinölang.

Long-term objectives:

- Typed MMIO regions
- Typed hardware registers
- Register access permissions
- Bit-field definitions
- Explicit volatile semantics
- Architecture-aware hardware operations
- IRQ resource interfaces
- DMA resource interfaces
- Device identification
- Driver lifecycle management
- Common hardware resource interfaces
- PCIe, USB, storage, network and platform device support

Drivers should receive explicitly granted resources instead of unrestricted access to arbitrary hardware addresses.

Common initialization, permission handling and resource lifecycle management should be reusable.

The language should simplify driver development without hiding device-specific behavior.

**Destination:** New drivers can be developed with less repetitive low-level code while preserving direct hardware control and explicit safety boundaries.

### Phase VII — Concurrency and Multiprocessor Safety

**Scope classification: Core direction**

Establish a well-defined concurrency model for operating system development.

Long-term objectives:

- Atomic types and operations
- Explicit memory ordering
- Shared and exclusive access
- Lock ownership
- IRQ-safe synchronization
- CPU-local resources
- Cross-core synchronization
- Data-race detection where statically possible
- Interrupt-context rules
- Locking and resource lifecycle semantics

The language must distinguish ordinary memory access from atomic and synchronized access.

The model must account for multiple CPU cores and interrupt-driven execution.

**Destination:** Concurrency is an explicit part of the language's safety and hardware model.

### Phase VIII — Security, Secrets and Cryptography

**Scope classification: Core direction**

> **Consumer pull (active).** Zinux is already moving its asymmetric
> crypto stack toward post-quantum primitives
> (`Zinux/docs/QUANTUM_SECURITY.md`, Phase Q §19). Its **Step 6** — the
> `Secret<T>`/`Public<T>` language types, forced zeroization (including
> panic/abort paths), and capability-based crypto operations where
> *permission to operate* is separated from *permission to read the key* —
> is exactly this phase's language responsibility. The design document
> [`design/phase-08-secrets-cryptography.md`](design/phase-08-secrets-cryptography.md)
> tracks the language side of that dependency so the two repos stay in
> step.

Integrate secret handling and cryptographic security into the language and operating system architecture.

Cryptography must be treated as a layered system.

#### Language responsibilities

- Secret-aware types
- Public and secret data separation
- Restricted copying of secret material
- Restricted formatting, logging and serialization
- Explicit secret lifetime management
- Best-effort zeroization and defined cleanup guarantees
- Auditable handling of sensitive memory

Potential type concepts include `Secret<T>` and `Public<T>`.

Secret data must not accidentally become printable or serializable through ordinary interfaces.

Zeroization guarantees must distinguish normal execution paths from panic, abort and hardware failure conditions.

#### Zinux responsibilities

- Capability-based cryptographic operations
- Protected key storage
- Key isolation
- Restricted signing and decryption interfaces
- Memory protection
- Secure boot integration
- Hardware security integration where available
- IOMMU isolation for relevant device operations

The intended principle is that possessing the authority to perform a cryptographic operation does not imply the authority to read the underlying key.

#### Cryptographic library responsibilities

Cryptographic primitives belong primarily to Zinux's cryptographic libraries, not to the language itself.

Long-term objectives:

- Established cryptographic algorithms
- Audited implementations
- Constant-time implementations
- Independent testing
- Formal verification where practical
- Hardware acceleration where appropriate

Väinölang may eventually provide carefully specified mechanisms for protecting constant-time implementations from unsafe compiler transformations.

However, constant-time behavior must never be assumed merely because a function is written in Väinölang.

**Destination:** Sensitive information is protected throughout its lifecycle, and cryptographic authority is separated from access to secret key material.

### Phase IX — Compiler Verification and Static Guarantees

**Scope classification: Core direction**

Make the compiler increasingly capable of checking important system invariants.

Long-term objectives:

- Compile-time constraints
- Ownership verification
- Resource lifecycle validation
- Memory boundary checking
- Type invariants
- Valid state transitions
- Capability validation
- Static DMA usage checks
- Concurrency analysis
- Secret-handling restrictions

The compiler must clearly distinguish:

- Statically checked properties
- Runtime-verified properties
- Properties that cannot be guaranteed by the language

Verification should remain practical and should not require unnecessary runtime infrastructure.

#### Compiler correctness

The compiler itself must become an increasingly trustworthy component.

Testing should include:

- Differential testing against Zig while semantics are shared
- Property-based testing
- Fuzzing
- Regression testing
- Optimization correctness testing
- Architecture-specific validation
- Formal verification of selected critical components where justified

Differential testing is especially valuable during the period when Zig remains a meaningful reference implementation.

**Destination:** Important system-level invariants are checked systematically, with clearly documented guarantees and limitations.

### Phase X — Independent Compiler and Toolchain

**Scope classification: Core direction**

Gradually replace Zig-specific compiler and development infrastructure with Väinölang-owned components.

#### Compiler frontend

Develop a Väinölang-native frontend capable of parsing and semantically analyzing the language independently.

An important intermediate milestone is a Väinölang-written frontend that can generate compatible intermediate representation for an existing backend.

This provides a measurable step toward self-hosting without requiring a complete compiler rewrite.

#### Intermediate representation

Develop language-owned compiler representations where justified.

The compiler architecture must support:

- Native language semantics
- Ownership checking
- Hardware-aware operations
- Static verification
- Multiple target architectures
- Optimization

#### Backend strategy

The initial long-term strategy is pragmatic.

LLVM or another suitable existing backend may remain a permanent code-generation component.

A fully independent machine-code backend is not a prerequisite for Väinölang independence.

An independent backend should be considered only when a concrete technical requirement justifies the investment.

The language must own its semantics and frontend even if code generation remains delegated to an external backend.

#### Self-hosting

Progress toward a Väinölang-written compiler should be incremental.

Self-hosting is a long-term objective, not an immediate requirement.

The transition must preserve reproducible builds and a working bootstrap path.

#### Native build and linking

Long-term objectives:

- Väinölang-owned build descriptions
- Cross-compilation
- Architecture selection
- Linker integration
- ELF support
- Kernel image generation
- Reproducible builds
- Dependency management

**Destination:** Väinölang owns its language implementation, compiler frontend and build infrastructure, while backend dependencies are governed by deliberate architectural decisions.

### Phase XI — Language Core and Development Ecosystem

**Scope classification: Core direction**

Establish the minimum infrastructure needed for a mature independent language.

Long-term objectives:

- Minimal language core
- Freestanding support
- Core memory primitives
- Atomic interfaces
- Compile-time utilities
- Native formatter
- Language Server Protocol support
- Compiler diagnostics
- Documentation tooling
- Debugging integration
- Build tooling
- Stable language versioning

The language should not require a large traditional standard library.

Kernel-facing interfaces and operating system services remain primarily Zinux responsibilities.

Developer tools are part of the language architecture, not optional accessories.

**Destination:** Väinölang provides a complete and maintainable development experience.

### Phase XII — Complete Zinux and Väinö OS Development Support

**Scope classification: Core direction**

Make Väinölang the primary systems programming language throughout the Zinux and Väinö OS ecosystem.

Long-term objectives:

- Kernel development
- Memory management
- Scheduling
- Process management
- Capability management
- Hardware abstraction
- Device drivers
- Storage
- Networking
- Filesystems
- Security
- System services
- Userland applications

The language must support both kernel-level and ordinary system application development.

Privileged operations remain governed by explicit capabilities and system boundaries.

Architecture portability should allow the operating system to target multiple processor families through one coherent language.

Assembly remains available where genuinely necessary.

**Destination:** Väinölang supports the complete development lifecycle of Zinux and Väinö OS.

---

## 6. Cross-Cutting Architecture

Certain capabilities do not belong to a single development phase.

They must influence the design of the entire language.

### 6.1 Security by design

Security must be considered throughout:

- Memory management
- Ownership
- Capabilities
- Hardware access
- Concurrency
- Cryptography
- Compiler behavior
- Build infrastructure

Security cannot be added as a final development phase.

### 6.2 Explicit guarantees

Every important language guarantee must have a defined scope.

The documentation must distinguish compile-time guarantees, runtime checks, hardware assumptions and implementation limitations.

### 6.3 Error handling and resource lifecycle

Error semantics affect almost every major subsystem.

The language must establish a coherent model for:

- Ordinary error propagation
- Resource preservation
- Cleanup
- Cancellation
- Panic
- Abort
- Recovery where supported

This model must be compatible with freestanding kernel development.

### 6.4 Architecture independence

The language should support common programming patterns across x86_64, AArch64 and potentially RISC-V.

Architecture-specific operations remain available when required.

### 6.5 Testing and validation

Every major feature must be validated against real systems code.

The language's guarantees must be supported by tests, not merely documentation.

---

## 7. Technical Decision Framework

No major architectural feature should be implemented solely because it appears in this roadmap.

Each significant area requires its own design process.

The design process must establish:

1. Current implementation and limitations.
2. Actual Zinux requirements.
3. Technical problem definition.
4. Alternative approaches.
5. Proposed architecture.
6. Safety implications.
7. Performance implications.
8. Compiler complexity.
9. Migration strategy.
10. Validation requirements.
11. Conditions under which the proposal should be abandoned or deferred.

Each design document must distinguish:

- Accepted decisions
- Proposed designs
- Open research questions
- Deferred functionality

A roadmap entry does not automatically authorize implementation.

---

## 8. Success Criteria

The final success of Väinölang is measured by practical engineering capabilities.

| Area | Desired outcome |
|---|---|
| Language identity | Independent and documented semantics |
| Memory safety | Practical compiler-enforced ownership guarantees |
| Arithmetic | Explicit numerical semantics |
| Address spaces | Strong separation of memory and device addresses |
| Capabilities | Integrated access and ownership model |
| DMA | Explicit hardware ownership and synchronization |
| Drivers | Consistent native resource interfaces |
| Concurrency | Defined multicore and interrupt model |
| Cryptography | Secret-aware language and capability-based key operations |
| Verification | Tested static and runtime guarantees |
| Compiler | Independent language frontend |
| Backend | Deliberately selected and maintainable code generation |
| Self-hosting | Incremental bootstrap independence |
| Build system | Väinölang-owned build infrastructure |
| Developer tools | Mature formatting, diagnostics and language tooling |
| Operating system | Complete Zinux and Väinö OS development support |

These are long-term objectives, not claims that all possible errors can be eliminated.

Progress should be measured through real implementation evidence and validated consumer use.

---

## 9. Development Constraints

The following constraints apply throughout the roadmap.

**No unnecessary complexity.**

A sophisticated language feature must justify its implementation and maintenance costs.

**No premature independence.**

Existing infrastructure remains until a better replacement is demonstrated.

**No theoretical implementation commitments.**

Research directions are not automatic implementation promises.

**No weakening of established guarantees.**

New capabilities must preserve existing ownership, permission and safety rules.

**No runtime dependency without justification.**

Freestanding operation remains a fundamental requirement.

**No operating system regression for language experimentation.**

Zinux must retain a working and validated development path.

**No rushed architectural decisions.**

Every major area receives dedicated design and review.

---

## 10. Final Vision

Väinölang is intended to become an independent systems programming language built specifically around the needs of modern operating systems.

It should combine mathematical precision, explicit memory ownership, capability-based security, direct hardware control and increasingly powerful compiler verification.

It should make complex systems programming more predictable without hiding the underlying machine.

It should allow programmers to write kernel code, device drivers and system software with strong safety guarantees while retaining control over every important hardware operation.

Its compiler should increasingly understand the systems it compiles.

Its type system should express important resource and hardware constraints.

Its memory model should account for CPUs, devices and shared resources.

Its security model should protect both ordinary memory and sensitive cryptographic material.

Its toolchain should eventually operate independently of its Zig foundation.

Its development should always remain grounded in real operating system requirements.

The language does not need to achieve every ambition on a predetermined schedule.

It needs to evolve in the right direction, with every major step justified, tested and integrated carefully.

---

## 11. Project Philosophy

Zinux drives Väinölang.

Väinölang enables Zinux.

The machine remains visible.

Safety is explicit.

Precision is fundamental.

Independence is the destination.

The project begins with Zig, develops through real operating system requirements and gradually establishes its own language architecture.

The roadmap describes the destination.

Dedicated design documents determine the implementation.

Validated development branches protect the operating system.

No phase is rushed, and no feature is more important than a coherent final architecture.

Build the operating system. Evolve the language. Own the machine.