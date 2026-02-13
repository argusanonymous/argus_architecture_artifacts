# ARGUS

This document contains extra documentation in order to provide a clear and practical understanding of the architecture.

Unfortunately, due to very strict restrictions from our NDA agreement with our industry partner, this repository is not allowed to contain code artifacts, low-level implementation details and formal API specifications. Still, it explains design intent, contracts, and implementation strategies without disclosing proprietary source code or internal implementation details.

## Architectural intent

ARGUS is a modular, distributed smart-environment platform that combines low-latency IoT monitoring and actuation with higher-cost AI capabilities such as computer vision, proactive recommendation, and agentic reasoning. The central architectural objective is to preserve responsiveness and reliability for real-time device control while still enabling computationally intensive intelligence workflows.

ARGUS therefore avoids a monolithic “central brain”. Instead, it adopts microservices and asynchronous event-driven communication so that slow or expensive tasks (for example, large-model reasoning or multi-stage inference) cannot block fast control paths. A second foundational principle is privacy-by-design: raw high-bandwidth sensor data—especially video—is processed at the edge whenever possible, and only structured metadata is propagated more broadly.

## Requirements and architecture drivers

ARGUS is shaped by functional and non-functional requirements that should be treated as acceptance criteria during implementation and evolution.

From a functional perspective, ARGUS must integrate heterogeneous devices and protocols through a unified internal representation. It must support multimodal perception, including scalar sensors and video-derived events. It must offer proactive automation via prediction and recommendation, and it must support agentic reasoning so residents can express higher-level goals in natural language and have the system plan and execute multi-step actions. It must also provide dynamic orchestration across multiple nodes, as well as strong administration and observability so that distributed behavior can be configured, monitored, and audited.

From a non-functional perspective, ARGUS must maintain low latency for the “baseline utility” of the smart environment, even when intelligence services are under load. It must enforce privacy boundaries, scale horizontally as devices and nodes are added, and remain resilient under partial failures (vendor clouds, nodes, and networks). It must remain usable for non-technical residents through conversational interaction, and it must be deployable in multiple topologies, including edge, on-premises, cloud, and hybrid deployments.

## High-level overview of the system

### Architectural style

ARGUS uses a microservices architecture with a strong preference for asynchronous, event-driven integration. A lightweight pub/sub message broker serves as the primary coordination substrate for device events, system telemetry, recommendations, and control commands. Services communicate through stable contracts and publish facts rather than tightly coupling to one another’s internal behavior.

This approach is specifically designed to isolate latency. A slow service may lag behind temporarily, but it should not degrade the responsiveness of the real-time control loop. As a result, any workload that can be slow—continuous learning, large-model reasoning, long-running inference—should be structured as asynchronous processing that yields results through events rather than blocking synchronous calls.

### System context

ARGUS sits between three major external actors. Residents and administrators interact through conversational interfaces and management dashboards. Vendor IoT clouds are integrated when devices require cloud-mediated control. High-bandwidth local sensors such as IP cameras typically connect directly to edge nodes via streaming protocols, enabling local processing while reducing bandwidth and privacy exposure.

A critical boundary is that raw video should not traverse the general-purpose event bus. Instead, edge perception services consume video streams locally and publish only structured metadata events for system-wide consumption.

### Layered view

ARGUS is often easiest to understand as four cooperating layers.

The data infrastructure layer provides the messaging backbone and persistence primitives. The core services layer includes the integration and control-plane components that normalize device ecosystems, expose stable APIs, and coordinate service placement. The intelligence layer contains perception, recommendation, and agentic reasoning services. The presentation layer contains human-facing applications for residents and administrators.

Although described as layers, these components are deployed as cooperating services and may be distributed across edge and cloud nodes depending on the chosen topology.

### Fast loop and slow loop

ARGUS effectively operates two coupled loops.

The fast loop covers telemetry ingestion, real-time state synchronization, validation, and actuation. This loop must remain responsive under load and should degrade gracefully by disabling non-essential processing before compromising safety-critical control.

The slow loop includes perception, learning, and multi-step reasoning. These workflows can be computationally expensive and may be scheduled, throttled, or migrated across nodes. Their outputs should re-enter the system as events (metadata, recommendations, plans) rather than direct synchronous dependencies.

## Shared contracts and design conventions

ARGUS depends on explicit contracts to keep services replaceable, independently deployable, and robust under partial failure.

### Event bus conventions

Events represent facts that have occurred. They should be small, structured, versioned, and stamped with timestamps. Each event should include a correlation identifier that supports end-to-end tracing across asynchronous boundaries. Because pub/sub systems often provide at-least-once delivery, consumers should be designed to be idempotent, with clear strategies for deduplication where appropriate.

Topic and schema ownership should be explicit. Producers are responsible for maintaining schema compatibility, and consumers should treat events as append-only facts rather than mutable state.

### Commands and authorization

Commands represent requests to perform actions. Commands should be validated against the current device capability registry and policy constraints before execution. Where safety or privacy risk exists, commands should be gated by explicit policies such as confirmation requirements, time-of-day restrictions, and rollback strategies.

Where practical, the system should record enough metadata to answer “who requested this action, what was requested, and why it was accepted”.

### Agent tool boundaries

Agentic components must not “guess” system state. They should rely on deterministic tools that expose device capabilities, current device state, recent perception metadata, historical event logs, and relevant policies or documentation. This boundary reduces hallucination risk and improves auditability.

## Subsystems and responsibilities

### Data infrastructure and persistence

The data infrastructure subsystem provides the communication backbone and the persistence stores used throughout ARGUS. A pub/sub broker acts as the primary integration layer. Persistence is intentionally uses different storage solutions, with different stores chosen to match different access patterns: a document store for semi-structured histories and profiles, an in-memory store for real-time state and registries, an object store for model artifacts and snapshots, and a relational store for structured control-plane metadata.

Implementation guidance should prioritize a single canonical representation of “device state” in the real-time store, backed by well-defined retention and governance policies for historical records. Schema evolution should be managed with explicit versioning so services do not require lock-step redeployment.

### IoT cloud adapter

The IoT cloud adapter translates heterogeneous device ecosystems into a unified internal model. It absorbs vendor-specific conventions, payload formats, authentication mechanisms, and rate limits, exposing a consistent set of events and command semantics to the rest of ARGUS.

A robust adapter is designed as translation plus reliability management. It should implement retries with backoff, circuit breakers to avoid cascades when vendor endpoints fail, and clear rate limiting consistent with vendor policies. It should also maintain a capability model describing which actions are supported per device and which attributes are mutable, enabling upstream validation and user-facing constraint checks.

### Recommendation engine

The recommendation subsystem provides proactive automation by learning patterns of behavior and predicting future actuator states from recent context. It consumes normalized events, transforms them into features suitable for supervised learning, updates models incrementally to track drifting habits, and publishes recommendations as events.

Implementation should treat the service as stateless except for model state. Model artifacts and snapshots should be stored in durable object storage, and training/inference metadata should be retained for audit and debugging. Recommendations should be constrained by policy gates, user preferences, and safety requirements; where uncertainty or risk exists, the preferred strategy is to present suggestions for approval rather than auto-actuate.

If throughput becomes a concern, scale should be achieved through partitioning (for example, by environment) and parallelizing feature extraction and window construction. It is generally better to shard workload than to build a single “global” learner that becomes a bottleneck.

### Edge computer vision subsystem

The computer vision subsystem processes raw video streams locally at the edge and emits structured metadata events rather than raw frames. It connects directly to cameras via streaming protocols and uses latency-preserving strategies such as sampling the latest frame rather than accumulating backlog. Models run behind an inference server abstraction that supports multiple concurrent models and controlled reconfiguration, including dynamic model swapping.

Operationally, this subsystem should be treated as edge-critical infrastructure. Backpressure must be explicit; queues should be bounded; and the default behavior should be to drop frames under load rather than accumulate latency. Raw video retention should be minimized, and privacy boundaries should be documented clearly, including what metadata is permissible to publish and how long it is retained.

### AI agents for reasoning and planning

The agentic reasoning subsystem enables residents to express higher-level goals and have the system produce auditable, multi-step plans. Rather than relying on opaque conversational behavior, agent workflows should be explicit and traceable, typically as directed graphs of steps with tool calls that retrieve facts from the system.

A practical memory model separates episodic logs (events and prior actions), semantic references (policies and documentation used for grounding), and procedural knowledge (successful plan trajectories that may be reused). Resource governance is essential: agents should operate under quotas, timeouts, and caching strategies, and should prefer smaller specialized models when tasks do not require heavy reasoning.

Safety and auditability should be first-class concerns. Agents should only act through defined tools, and risky actions should be gated by policy checks and, when appropriate, user confirmation.

### Multimodal chatbot interface

The chatbot subsystem is the primary resident interface for both reactive commands and proactive recommendations. It supports text and voice inputs, performs intent resolution against the live device capability registry, validates candidate actions, and routes approved commands to the adapter. It also receives and presents recommendation events and safety notifications, enabling approval or dismissal.

A key anti-hallucination principle is that conversational understanding must be constrained by the real device registry and supported actions. The system should continuously synchronize device state and capabilities so that intent resolution and action selection operate only over valid, present devices and their supported attributes.

### Management and observability

The management subsystem provides administration, configuration, and observability for the distributed platform. In event-driven systems, causality is non-trivial; therefore, ARGUS emphasizes telemetry collection, correlation identifiers, and trace reconstruction across asynchronous boundaries.

A useful pattern is to provide a stable storage abstraction service that exposes persistence operations via contract-first APIs, helping keep data access consistent as stores evolve. Observability should be implemented as a product capability, not an afterthought. The system should support answering questions such as: which events triggered a recommendation, why a placement decision was made, and how long an end-to-end flow took across edge and cloud nodes.

### Orchestration and resource management

The orchestration subsystem acts as the control plane that keeps ARGUS adaptive and resilient. It performs node registration, service lifecycle management, workload placement, and runtime reconfiguration, including degrading non-essential services to protect the fast loop under resource pressure.

A monitor–analyze–plan–execute control cycle is a practical structure for orchestration. Monitoring agents running alongside workloads collect resource and health telemetry; a decision manager evaluates conditions and chooses actions; execution applies migrations, scaling, or reconfiguration. The orchestrator should be designed with clear failure behavior, including last-known-good configurations on edge nodes and robust retry/circuit-breaker mechanisms.

## How subsystems interact in practice

Device telemetry flows from vendor clouds or local interfaces into the adapter, is normalized, and is published to the event bus. Real-time state synchronization updates the device registry used by both the chatbot and downstream intelligence services. The recommendation engine consumes this stream and publishes suggestion events. The chatbot then presents those recommendations or triggers policy-based actions.

In parallel, cameras stream to edge perception services that emit only metadata events. Those metadata events are consumed by agents, safety logic, or notification services without sharing raw video. When a user expresses a high-level goal, agents retrieve facts through tools, produce a plan, and route commands through the same validated command path used for direct user actions. Management and observability services subscribe to telemetry and reconstruct end-to-end flows using correlation identifiers so operators can inspect performance and diagnose failures.

## Deployment strategies across edge and cloud

ARGUS is intended to run in edge-heavy, hybrid, or cloud-leaning deployments. Privacy and latency requirements typically push camera processing to the edge, while compute-heavy reasoning or learning may run centrally in a private cloud or on-premises cluster. The orchestration subsystem exists to make placement dynamic: workloads can be migrated or scaled as node conditions and demand change.

A practical starting point is a hybrid topology: edge nodes run perception and real-time state synchronization, while centralized infrastructure runs orchestration and heavier reasoning. As the system matures, placement decisions should be driven by measurement, not intuition, with explicit performance budgets for the fast loop.

## Implementation guidance and recommendations

### Performance and latency isolation

Preserve responsiveness by keeping messages small and avoiding large payloads on the event bus. Use bounded queues everywhere. In perception services, prefer dropping frames to accumulating delay. In agent workflows, enforce timeouts for tool calls and avoid synchronous coupling to the fast loop. Cache frequently accessed state, but treat caches as performance optimizations rather than sources of truth.

### Resilience and failure handling

Vendor clouds may be unavailable and should be treated as unreliable dependencies. The adapter should degrade gracefully, queue commands with expiration, and provide clear feedback to upstream services. Edge nodes should handle temporary disconnection from the orchestrator by maintaining last-known-good behavior. Where persistence is unavailable, automations should fail safe, with manual control remaining available where possible.

### Security and privacy

Raw video should remain local by default, and any published metadata should be minimized to what is required for system behavior. Access control should follow least privilege, with separate service identities and managed secrets. Transport security should be applied consistently across external and internal interfaces. Data retention and access policies should be explicit, documented, and testable.

### Observability and auditability

Use consistent correlation identifiers across events, HTTP calls, and persistence operations. Standardize structured logging fields and metrics dimensions. Record the context needed to explain decisions, including features and policy gates for recommendations and tool outputs for agent decisions. Build operational “break glass” controls that allow administrators to disable automations, quarantine malfunctioning services, and enforce safe device states.

