# Mensch — Global Chord Voicing Optimization
## Technical and Product Specification for Sample Cat Sessions

---

## 1. Objective

Develop a global chord voicing optimization engine within Mensch
to generate musically coherent, expressive and freely recombinable
chord performances for Sample Cat Sessions.

The optimizer's main responsibility is to find the best
combination of concrete chord voicings across an entire
chord matrix.

It must simultaneously optimize:

1. All possible directed transitions between distinct chords
   within each harmonic cluster.

2. All possible chord-to-chord transitions between clusters
   connected through the user-defined cluster transition graph.

3. The musical quality of the individual chord voicings.

The objective is to enable the user to freely select any
chord variation within a cluster and transition to any
chord variation within a connected cluster while maintaining
musical coherence.

The optimizer must not assume a fixed harmonic progression.

The user defines the intended harmonic relationships.
The optimizer finds the best available combination of
concrete chord voicings for those relationships.

Optimization must take place before MIDI/MPE performance
generation and audio rendering.

The optimizer should also be usable independently of
Sample Cat within the general Mensch chord matrix environment.

---

## 2. Core Architectural Principles

### 2.1 Harmonic identity

Defines which chord is being played.

Examples:

- Cmaj7
- Cadd9
- Dm7
- G7

Harmonic identity is defined by the existing Chord Spec model.

### 2.2 Concrete voicing

Defines how a chord is realized using concrete MIDI notes,
according to the existing Chord Spec model.

The optimizer selects concrete voicings without changing
the intended harmonic identity.

### 2.3 Physical chord matrix

Defines the physical positions of chord pads and their
corresponding Digitakt II trig numbers.

Physical pad positions determine eventual WAV slice ordering.

### 2.4 Harmonic cluster

Defines a user-configurable collection of chord pads that
should be optimized against each other.

Every possible directed transition between distinct pads
within a cluster must be considered.

### 2.5 Cluster transition graph

Defines which clusters should be optimized against
which other clusters.

The graph is entirely user-configurable.

A cluster may transition to zero, one or multiple
other clusters.

### 2.6 Chord transition graph

Defines all concrete directed chord-to-chord transitions
derived from:

- Harmonic cluster membership
- User-configured cluster connections

The optimizer operates on this expanded graph.

### 2.7 Separation of responsibilities

The following concepts must remain independent:

- Harmonic identity
- Concrete voicing
- Physical pad position
- Harmonic cluster membership
- Cluster connections
- Performance specification

There is no separate optimization lane concept.

There is no mandatory linear cluster progression order.

Configuration is data, not optimization logic.

Sample Cat is an application of the generic Mensch
optimization engine, not a constraint on its architecture.

---

## 3. Integration with the Existing Chord Spec Model

### 3.1 Single source of truth

The existing Mensch Chord Spec model must be the single
source of truth for supported harmonic and voicing capabilities.

Before implementing the optimizer, inspect the existing:

- Chord Spec data structures
- Chord generation logic
- Supported chord types
- Supported inversions
- Supported voicing styles
- Supported octave and register settings
- Supported modifiers
- Existing validation rules
- Existing MIDI note generation functionality
- Existing chord matrix implementation

Reuse existing capabilities rather than implementing a
separate or competing chord model.

### 3.2 Supported voicing styles

The optimizer must exclusively use voicing styles that
are supported by the existing Chord Spec model.

For example, if the existing model supports:

- Close voicing
- Wide voicing
- Drop-2
- Drop-3

then these are the available voicing styles for optimization.

If shell voicings, rootless voicings or other voicing styles
are not supported by the existing Chord Spec model, the
optimizer must not generate or use them.

The same principle applies to:

- Inversions
- Note omissions
- Note doublings
- Slash chords
- Chord extensions
- Register configurations
- Other chord modifiers

These examples are not requirements to extend the existing
Chord Spec model.

Any future extension of the Chord Spec model must be
implemented and validated independently before becoming
available to the optimizer.

### 3.3 Dynamic capability discovery

Where architecturally appropriate, obtain available voicing
styles and parameter domains directly from the existing
Chord Spec model.

Avoid duplicating hardcoded lists of supported values.

When new voicing styles are added to the Chord Spec model,
they should become available to the optimizer without
requiring a separate implementation of their harmonic logic.

### 3.4 Preservation of harmonic identity

The optimizer must distinguish between:

- Harmonic identity
- Concrete voicing
- Performance specification

The optimizer may modify only supported and enabled
Chord Spec parameters that affect the concrete voicing.

It must not change the intended harmonic identity.

For example, optimizing Cmaj7 must not silently replace
it with C6, Cadd9 or Cmaj9.

Changes to harmonic identity belong to Session design,
not voicing optimization.

The optimizer must also preserve unrelated performance
parameters.

### 3.5 Configurable optimization dimensions

The user should be able to specify which supported
Chord Spec parameters the optimizer may modify.

For example:

    Optimize inversion: enabled
    Optimize octave: enabled
    Optimize voicing style: enabled

These settings are illustrative.

The actual configurable dimensions must correspond to
the existing Chord Spec implementation.

Parameters not enabled for optimization must remain
unchanged.

The user should also be able to restrict the permitted
values of individual optimization dimensions.

For example, if supported by the existing model:

- Allow only specific inversions.
- Allow only specific voicing styles.
- Restrict octave placement to a specified range.

### 3.6 Locked pads

The user should be able to lock individual chord pads.

A locked pad's concrete voicing must not be modified.

However, locked pads must continue to participate in
transition scoring.

The optimizer should optimize surrounding unlocked pads
against the fixed voicing of locked pads.

---

## 4. User-Configurable Cluster Transition Graph

### 4.1 General principle

The cluster transition graph must be entirely
user-configurable and data-driven.

The optimizer must not contain hardcoded knowledge of:

- Specific cluster identifiers
- Number of clusters
- Number of pads per cluster
- Specific cluster connections
- Harmonic progression order
- Number of incoming or outgoing connections
- Cyclic or non-cyclic progression structures
- Physical positions of clusters

The user defines the harmonic relationships.

The optimizer consumes and optimizes those relationships.

### 4.2 Cluster configuration

The user must be able to:

- Create and remove clusters.
- Assign arbitrary pads to clusters.
- Modify existing cluster membership.
- Define clusters of different sizes.
- Rename clusters.
- Configure individual cluster optimization weights.

The existing physical 2 x 8 chord matrix remains unchanged.

### 4.3 Cluster connection configuration

For every cluster, the user must be able to:

- Select any other cluster as a destination.
- Select multiple destination clusters.
- Add connections.
- Remove connections.
- Enable or disable connections.
- Modify connection weights.

Connections are directed and independently configurable.

No reverse connection is automatically implied.

The resulting graph may contain arbitrary combinations of:

- Sequential transitions
- Cyclic transitions
- Branching transitions
- Reverse transitions
- Non-consecutive transitions
- Multiple alternative harmonic paths
- Disconnected groups

A cluster may have:

- Zero incoming connections
- One incoming connection
- Multiple incoming connections
- Zero outgoing connections
- One outgoing connection
- Multiple outgoing connections

### 4.4 Initial Sample Cat configuration

For convenience, a newly initialized Sample Cat Session
should start with the following editable configuration:

    Cluster 1: [1, 2, 3, 4]
    Cluster 2: [5, 6, 7, 8]
    Cluster 3: [9, 10, 11, 12]
    Cluster 4: [13, 14, 15, 16]

Initial cluster connections:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1

This configuration is an initialization default only.

Every aspect of this configuration must be editable.

The optimizer must not distinguish between the default
configuration and a user-created configuration.

### 4.5 Illustrative custom configurations

The following examples illustrate the flexibility
of the configuration model.

They are not an exhaustive list of supported
configurations.

#### Example A: Branching cyclic progression

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1
    Cluster 3 -> Cluster 1

#### Example B: Alternative harmonic paths

    Cluster 1 -> Cluster 2
    Cluster 1 -> Cluster 3
    Cluster 2 -> Cluster 4
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1

#### Example C: Arbitrary non-sequential graph

    Cluster 1 -> Cluster 3
    Cluster 3 -> Cluster 1
    Cluster 3 -> Cluster 2
    Cluster 2 -> Cluster 4

#### Example D: Independent cyclic groups

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 1

    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 3

#### Example E: Open progression

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4

#### Example F: Fully interconnected clusters

    Every cluster transitions to every other cluster.

All valid user-defined configurations must be supported
without requiring changes to the optimizer implementation.

### 4.6 Persistence

Cluster membership, cluster connections and associated
optimization weights must be persistable as part of
the relevant Mensch Session or project configuration.

The optimizer must consume the persisted configuration
rather than reconstructing an assumed progression.

Configuration presets may optionally be provided as
convenience mechanisms.

Applying a preset produces an ordinary editable
configuration.

Presets must not introduce special optimization logic.

### 4.7 Dynamic graph construction

For every optimization run, construct the chord
transition graph from the current user configuration.

Generate:

1. All directed transitions between distinct pads
   within each configured cluster.

2. All directed transitions between source and
   destination pads for every enabled cluster
   connection.

The resulting graph is the sole source of truth
for transition optimization.

No additional inter-cluster transitions may be
implicitly generated.

All participating chord voicings must be optimized
jointly against the resulting graph.

---

## 5. Physical Chord Matrix Layout

### 5.1 Digitakt II-compatible layout

The existing Mensch chord matrix mirrors the physical
trig layout of the Elektron Digitakt II.

The matrix contains two physical rows and eight columns.

    Row 1: [01] [02] [03] [04] [05] [06] [07] [08]
    Row 2: [09] [10] [11] [12] [13] [14] [15] [16]

|       | C1 | C2 | C3 | C4 | C5 | C6 | C7 | C8 |
|-------|----|----|----|----|----|----|----|----|
| Row 1 | 01 | 02 | 03 | 04 | 05 | 06 | 07 | 08 |
| Row 2 | 09 | 10 | 11 | 12 | 13 | 14 | 15 | 16 |

The optimizer must integrate with this existing layout.

Do not introduce a separate physical chord matrix.

### 5.2 Pad addressing

Using one-based row and column coordinates:

    trig = (row - 1) * 8 + column

The inverse mapping is:

    row = floor((trig - 1) / 8) + 1
    column = ((trig - 1) mod 8) + 1

Examples:

    Trig 1:  row 1, column 1
    Trig 4:  row 1, column 4
    Trig 5:  row 1, column 5
    Trig 8:  row 1, column 8
    Trig 9:  row 2, column 1
    Trig 13: row 2, column 5
    Trig 16: row 2, column 8

Reuse the existing pad addressing implementation if available.

### 5.3 Physical versus logical organization

The following concepts must remain independent:

- Physical pad position
- Harmonic cluster membership
- Cluster transition graph

The physical pad position determines the eventual slice
position within the rendered Sample Cat WAV file.

It must not inherently determine the optimization graph.

Changing cluster membership or cluster connections must
not move physical pads or modify WAV slice ordering.

The generic optimization engine should not depend on
physical matrix dimensions.

---

## 6. Sample Cat Sessions Standard

Every Sample Cat Session WAV contains exactly 16 slices.

Each chord corresponds to:

- One Mensch chord pad
- One slice of a stereo WAV file
- One trig on the Elektron Digitakt II

Sample Cat Sessions generally contain four harmonic
functions with four variations per function.

The initial editable harmonic cluster configuration is:

| Trigs | Cluster | Harmonic function |
|-------|---------|-------------------|
| 01–04 | 1       | Function 1        |
| 05–08 | 2       | Function 2        |
| 09–12 | 3       | Function 3        |
| 13–16 | 4       | Function 4        |

Physical representation:

    Row 1:
    [01] [02] [03] [04] | [05] [06] [07] [08]
    <---- Cluster 1 ---> | <---- Cluster 2 --->

    Row 2:
    [09] [10] [11] [12] | [13] [14] [15] [16]
    <---- Cluster 3 ---> | <---- Cluster 4 --->

Each physical row contains two clusters in this
initial configuration.

Each cluster contains four chord variations.

The cluster arrangement is an editable default.

The fixed Sample Cat production requirement is the
16-slice WAV format, not a mandatory optimization graph.

---

## 7. Example Session: Horizons

Session name: Horizons

Principal harmonic progression: I–V–ii–IV

Example key: C major

| Cluster | Function | Variation 1 | Variation 2 | Variation 3 | Variation 4 |
|---------|----------|-------------|-------------|-------------|-------------|
| 1       | I        | C           | Cmaj7       | Cadd9       | C6/9        |
| 2       | V        | G           | G7          | Gsus4       | G13         |
| 3       | ii       | Dm          | Dm7         | Dm9         | Dm11        |
| 4       | IV       | F           | Fmaj7       | Fadd9       | F6/9        |

Physical chord matrix:

    Row 1:
    [C]  [Cmaj7] [Cadd9] [C6/9] | [G] [G7] [Gsus4] [G13]

    Row 2:
    [Dm] [Dm7]   [Dm9]   [Dm11] | [F] [Fmaj7] [Fadd9] [F6/9]

The chord selection above is illustrative.

All chord types must be supported by the existing
Chord Spec model before they can be used.

### 7.1 Example cyclic configuration

    I  -> V
    V  -> ii
    ii -> IV
    IV -> I

Customers can select one variation from each cluster,
yielding:

    4^4 = 256

possible four-chord combinations along this particular
harmonic path.

The optimizer must not favor only four predefined
progressions.

It should optimize compatibility across all 256
combinations through the global transition objective.

### 7.2 Example branching configuration

The Session designer may additionally configure:

    ii -> I

The complete cluster transition graph becomes:

    I  -> V
    V  -> ii
    ii -> IV
    IV -> I
    ii -> I

This supports, among others, the following paths:

    I -> V -> ii -> IV -> I

    I -> V -> ii -> I

    I -> V -> ii -> IV -> I -> V -> ii -> I

The shorter three-cluster cycle offers:

    4^3 = 64

possible three-chord combinations.

Both the four-cluster and three-cluster paths must
benefit from the same global optimization process.

The optimizer must not generate different final
voicings depending on the selected harmonic path.

Each pad has exactly one final optimized Chord Spec.

The connections above are examples, not mandatory
properties of the Horizons Session.

The Session designer remains free to modify them.

---

## 8. Harmonic Cluster Data Model

### 8.1 Cluster properties

Each cluster should support:

- Unique identifier
- Optional name
- Collection of pad references
- Optional harmonic function metadata
- Optional visualization color
- Intra-cluster optimization weight

Illustrative representation:

    cluster:
      id: cluster_1
      name: Tonic
      harmonic_function: I
      pads: [1, 2, 3, 4]
      intra_cluster_weight: 1.0

Pad order within a cluster has no effect on the
optimization graph.

All possible directed transitions between distinct
pads within the cluster are considered.

### 8.2 Arbitrary cluster membership

The user may define, for example:

    Cluster 1: [1, 5, 9, 13]
    Cluster 2: [2, 6, 10, 14]
    Cluster 3: [3, 7, 11, 15]
    Cluster 4: [4, 8, 12, 16]

Or:

    Cluster 1: [1, 6, 11, 16]
    Cluster 2: [2, 7, 12, 13]
    Cluster 3: [3, 8, 9, 14]
    Cluster 4: [4, 5, 10, 15]

Clusters may also contain different numbers of pads.

For example:

    Cluster 1: [1, 2, 3]
    Cluster 2: [4, 5, 6, 7, 8]
    Cluster 3: [9, 10, 11, 12]
    Cluster 4: [13, 14, 15, 16]

These examples illustrate possible configurations.

The optimizer must not contain special logic for
any of these arrangements.

### 8.3 Cluster validation

For the initial implementation:

- Every referenced pad must exist.
- Duplicate pad references within a cluster are invalid.
- A pad may belong to at most one cluster.
- Unassigned pads are permitted in generic Mensch usage.
- Unassigned pads remain unchanged during optimization.
- Cluster lengths need not be identical.
- A cluster must contain at least one pad.
- Cluster identifiers must be unique.
- Cluster weights must be finite and non-negative.

A cluster containing one pad contributes no intra-cluster
transition edges but can participate in inter-cluster
transitions.

The generic optimizer should not require exactly four
clusters or exactly four pads per cluster.

For Sample Cat production, all 16 pads should be assigned
to clusters unless the Session designer intentionally
excludes particular pads from optimization.

---

## 9. Cluster Connection Data Model

### 9.1 Connection properties

Each cluster connection should support:

- Unique identifier, if required by the architecture
- Source cluster identifier
- Destination cluster identifier
- Optimization weight
- Enabled or disabled status
- Optional descriptive metadata

Illustrative representation:

    connection:
      from: cluster_3
      to: cluster_1
      weight: 1.0
      enabled: true

### 9.2 Directionality

Cluster connections are directed.

Configuring:

    Cluster 1 -> Cluster 2

does not automatically configure:

    Cluster 2 -> Cluster 1

Both directions must be explicitly configured if
both are intended.

This is important because some musical transition
costs are directional, particularly harmonic
resolution costs.

### 9.3 Connection validation

Verify that:

- Source clusters exist.
- Destination clusters exist.
- Source and destination clusters are distinct.
- Duplicate directed connections are rejected.
- Connection weights are finite and non-negative.
- Disabled connections generate no chord edges.
- Cluster membership is valid.
- Cluster membership remains disjoint.

Self-connections between a cluster and itself are
unnecessary because intra-cluster transitions are
generated automatically.

### 9.4 Graph structure

The graph must support:

- Cycles
- Branches
- Multiple incoming connections
- Multiple outgoing connections
- Disconnected components
- Clusters without outgoing connections
- Clusters without incoming connections

Do not require the graph to be acyclic.

Do not require the graph to be fully connected.

Do not require every cluster to participate in
a single harmonic progression.

### 9.5 Cluster deletion

Deleting a cluster must also remove or explicitly
resolve all connections referencing that cluster.

The configuration must not retain invalid
connection references.

---

## 10. Loop Closure

Loop closure is represented through explicit
cluster connections.

For example:

    Cluster 4 -> Cluster 1

represents the closing transition of the initial
Sample Cat cyclic progression.

The initial Sample Cat configuration includes this
connection by default.

However, the optimizer must not automatically generate
additional loop closure edges based on:

- Cluster numbering
- Physical pad positions
- Cluster creation order
- Assumed harmonic progression order

The user controls loop closure by adding or removing
the corresponding cluster connection.

Multiple loops may exist within the same graph.

For example:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 1

and:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1

These two cycles can coexist within the same
cluster transition graph.

No separate mandatory loop_closure boolean is required
in the core graph model.

A user interface shortcut for creating cyclic
progressions may optionally be provided.

Within a cluster, all possible directed transitions
are always considered.

Therefore, no separate intra-cluster loop closure
setting is necessary.

---

## 11. Intra-Cluster Optimization

### 11.1 Objective

Ensure that every chord variation within a harmonic
cluster transitions coherently to every other chord
variation within that cluster.

For a cluster containing four pads:

    Cluster 1: [1, 2, 3, 4]

The optimizer must evaluate:

    1 -> 2
    1 -> 3
    1 -> 4

    2 -> 1
    2 -> 3
    2 -> 4

    3 -> 1
    3 -> 2
    3 -> 4

    4 -> 1
    4 -> 2
    4 -> 3

Total: 12 directed transitions.

Self-transitions are excluded.

### 11.2 General formula

For a cluster containing N pads:

    intra_cluster_edges = N * (N - 1)

For four clusters containing four pads each:

    4 * 4 * 3 = 48

Total: 48 directed intra-cluster transitions.

### 11.3 Independence from cluster connections

Intra-cluster optimization does not depend on the
configured inter-cluster transition graph.

Even a cluster without incoming or outgoing
connections must retain its internal all-to-all
optimization edges.

### 11.4 Musical rationale

A Sample Cat customer may:

- Alternate between two chord variations.
- Repeat a harmonic function using different colors.
- Introduce additional harmonic tension.
- Switch between simpler and richer chord variations.
- Perform spontaneous rhythmic chord sequences.

The optimizer should ensure that these transitions
remain musically coherent.

The optimizer must not restrict the customer to a
predefined sequence of variations.

There is no concept of a first or last pad within
a cluster for optimization purposes.

---

## 12. Inter-Cluster Optimization

### 12.1 Objective

Ensure that every chord within a source cluster
transitions coherently to every chord within each
configured destination cluster.

### 12.2 Edge expansion

Every enabled cluster connection must be expanded
into all possible directed transitions between the
pads of its source cluster and the pads of its
destination cluster.

For example:

    Cluster 1: [1, 2, 3, 4]
    Cluster 2: [5, 6, 7, 8]

Configured connection:

    Cluster 1 -> Cluster 2

Generated chord transitions:

    1 -> 5
    1 -> 6
    1 -> 7
    1 -> 8

    2 -> 5
    2 -> 6
    2 -> 7
    2 -> 8

    3 -> 5
    3 -> 6
    3 -> 7
    3 -> 8

    4 -> 5
    4 -> 6
    4 -> 7
    4 -> 8

Total: 16 directed chord transitions.

### 12.3 General formula

For a configured cluster connection A -> B:

    inter_cluster_edges = size(A) * size(B)

Generate the Cartesian product of the source cluster
and destination cluster.

Each resulting pair represents one directed edge.

### 12.4 Multiple outgoing connections

For example:

    Cluster 3: [9, 10, 11, 12]
    Cluster 4: [13, 14, 15, 16]
    Cluster 1: [1, 2, 3, 4]

Configured connections:

    Cluster 3 -> Cluster 4
    Cluster 3 -> Cluster 1

Generated inter-cluster edges:

    Cluster 3 -> Cluster 4: 16 edges
    Cluster 3 -> Cluster 1: 16 edges

Total: 32 directed chord transitions.

The optimizer must select one voicing for each pad
in Cluster 3 that balances compatibility with both
destination clusters.

It must not independently select different voicings
for the same pad depending on which destination
cluster is considered.

### 12.5 Multiple incoming connections

The same principle applies to multiple incoming
connections.

For example:

    Cluster 2 -> Cluster 4
    Cluster 3 -> Cluster 4

Every pad in Cluster 4 must be optimized against
the relevant incoming transitions from both
source clusters.

### 12.6 Musical rationale

The customer should be able to freely select any
variation of one harmonic function and transition
to any variation of a configured destination
harmonic function.

All such transitions should benefit from the same
global optimization process.

---

## 13. Complete Chord Transition Graph

### 13.1 Definition

Represent the optimization problem as a directed
weighted graph.

Each participating chord pad represents a node.

Each node has a collection of valid candidate voicings.

Edges represent transitions that must be considered
during optimization.

The complete graph consists of:

    All intra-cluster chord edges
    +
    All chord edges derived from enabled
    inter-cluster connections

The graph must be generated dynamically.

Do not hardcode a fixed edge count.

Do not hardcode a fixed number of cluster connections.

Do not derive connections from cluster numbering.

### 13.2 Initial Sample Cat graph

Configured cluster connections:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1

| Transition type | Directed edges |
|-----------------|----------------|
| Within Cluster 1 | 12 |
| Within Cluster 2 | 12 |
| Within Cluster 3 | 12 |
| Within Cluster 4 | 12 |
| Cluster 1 -> Cluster 2 | 16 |
| Cluster 2 -> Cluster 3 | 16 |
| Cluster 3 -> Cluster 4 | 16 |
| Cluster 4 -> Cluster 1 | 16 |
| Total | 112 |

Conceptually:

    +-------------+         +-------------+
    |  Cluster 1  | ------> |  Cluster 2  |
    |  12 edges   |   16    |  12 edges   |
    +-------------+         +-------------+
           ^                       |
           |                       |
          16                      16
           |                       |
           |                       v
    +-------------+         +-------------+
    |  Cluster 4  | <------ |  Cluster 3  |
    |  12 edges   |   16    |  12 edges   |
    +-------------+         +-------------+

The optimizer must select exactly one concrete
voicing for each participating pad while minimizing
the weighted costs across the complete graph.

### 13.3 Extended branching graph

Configured cluster connections:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1
    Cluster 3 -> Cluster 1

Edge counts:

    Intra-cluster edges: 48
    Inter-cluster edges: 80
    -----------------------
    Total:              128

### 13.4 Open sequential graph

Configured cluster connections:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4

Edge counts:

    Intra-cluster edges: 48
    Inter-cluster edges: 48
    -----------------------
    Total:               96

### 13.5 Fully interconnected graph

If all four clusters are connected to every
other cluster in both directions:

    Cluster connections: 4 * 3 = 12

    Inter-cluster edges: 12 * 16 = 192
    Intra-cluster edges:          48
    --------------------------------
    Total directed edges:        240

This corresponds to every possible directed transition
between distinct pads in a 16-pad chord matrix:

    16 * 15 = 240

### 13.6 General edge count formula

Let:

    C = collection of harmonic clusters

    T = collection of enabled directed
        cluster connections

Then:

    intra_cluster_edge_count =
        sum(size(c) * (size(c) - 1) for c in C)

    inter_cluster_edge_count =
        sum(size(a) * size(b) for (a, b) in T)

    total_edge_count =
        intra_cluster_edge_count
      + inter_cluster_edge_count

This formula assumes disjoint cluster membership
and unique directed connections between distinct
clusters.

All edge counts in this document are illustrative
consequences of particular configurations.

They are not architectural constants.

---

## 14. Transition Weighting

### 14.1 Global objective weights

The optimizer should allow different importance
weights for:

- Individual voicing quality
- Intra-cluster transitions
- Inter-cluster transitions
- Optional worst-case transition quality
- Optional diversity preservation

Illustrative starting configuration:

    individual_voicing_weight: 1.0
    intra_cluster_weight: 1.0
    inter_cluster_weight: 1.0

These values are initial hypotheses and should be
calibrated through listening tests.

### 14.2 Intra-cluster weighting

Increasing the intra-cluster weight encourages:

- Smooth transitions between chord variations.
- Consistent register within a harmonic function.
- Consistent chord density.
- Coherence when alternating chord colors.

### 14.3 Inter-cluster weighting

Increasing the inter-cluster weight encourages:

- Smooth transitions between harmonic functions.
- Better voice leading along configured connections.
- Better compatibility across alternative harmonic paths.
- Better loop closure where closing connections exist.

### 14.4 Individual cluster weights

Allow individual intra-cluster weights.

For example:

    Cluster 1: 1.0
    Cluster 2: 1.5
    Cluster 3: 1.0
    Cluster 4: 1.0

The default weight for a newly created cluster
should be 1.0.

### 14.5 Individual cluster connection weights

Allow individual weights for every configured
cluster connection.

For example:

    Cluster 1 -> Cluster 2: 1.0
    Cluster 2 -> Cluster 3: 1.0
    Cluster 3 -> Cluster 4: 2.0
    Cluster 4 -> Cluster 1: 1.0
    Cluster 3 -> Cluster 1: 1.0

This gives greater importance to transitions
from Cluster 3 to Cluster 4 while still optimizing
transitions from Cluster 3 to Cluster 1.

The default weight for a newly created connection
should be 1.0.

Every chord edge generated from a cluster connection
inherits that connection's weight.

Connection weights represent optimization importance,
not playback probabilities.

---

## 15. Weighting and Normalization

Different cluster configurations may produce
significantly different numbers of transition edges.

The optimizer should support explicit normalization
policies.

### 15.1 Per-edge weighting

Every chord transition contributes its weighted
cost directly to the global objective.

A cluster connection with more generated chord
edges consequently has a greater potential
aggregate influence.

### 15.2 Per-connection normalization

Calculate the mean transition cost for each
configured cluster connection.

For example:

    connection_cost(A, B) =
        sum(
          transition_cost(V[i], V[j])
          for i in A
          for j in B
        )
        / (size(A) * size(B))

Multiply the resulting mean by the configured
cluster connection weight.

This allows connections between clusters of
different sizes to receive comparable aggregate
importance.

### 15.3 Per-cluster normalization

Apply an analogous normalization to intra-cluster
transition costs.

For a cluster containing N pads:

    cluster_cost(C) =
        sum(
          transition_cost(V[i], V[j])
          for i in C
          for j in C
          where i != j
        )
        / (N * (N - 1))

A cluster containing only one pad contributes zero
intra-cluster transition cost.

### 15.4 Objective-group normalization

The optimizer should additionally support
normalization of the complete objective groups.

For example:

    normalized_individual_cost =
        mean(individual_voicing_costs)

    normalized_intra_cluster_cost =
        weighted_mean(intra_cluster_costs)

    normalized_inter_cluster_cost =
        weighted_mean(inter_cluster_connection_costs)

This prevents adding more cluster connections
from unintentionally changing the overall balance
between individual voicing quality, intra-cluster
coherence and inter-cluster coherence.

Empty groups and groups with zero total weight
contribute zero cost.

### 15.5 Recommended starting policy

A reasonable starting policy is:

- Normalize individual voicing costs per pad.
- Normalize intra-cluster costs per cluster.
- Normalize inter-cluster costs per connection.
- Normalize the resulting objective groups.
- Apply configurable global objective weights.

The exact normalization policy must be explicit,
configurable and documented.

It should be evaluated through musical listening tests.

---

## 16. Candidate Voicing Generation

### 16.1 Candidate definition

For each participating chord pad, generate a
collection of valid candidate voicings using
the existing Chord Spec model.

A candidate should contain:

- Reference to the original pad
- Original harmonic identity
- Candidate Chord Spec
- Concrete MIDI note numbers
- Relevant voicing metadata

### 16.2 Candidate dimensions

Candidate generation should vary only supported
and enabled Chord Spec parameters.

For example, if supported and enabled:

- Inversion
- Octave placement
- Voicing style
- Register

The optimizer must use existing chord generation
functionality to resolve candidate Chord Specs into
concrete MIDI notes.

Do not independently reconstruct chord voicing rules
within the optimization module.

### 16.3 Example candidate MIDI notes

Chord: Cmaj7

    Candidate A: [48, 52, 55, 59]
    Candidate B: [52, 55, 59, 60]
    Candidate C: [43, 48, 52, 59]
    Candidate D: [48, 55, 64, 71]

These examples illustrate possible concrete voicings.

A candidate may only be generated if its corresponding
Chord Spec is valid and supported by Mensch.

### 16.4 Candidate generation requirements

- Preserve harmonic identity.
- Preserve locked Chord Spec parameters.
- Preserve unrelated performance parameters.
- Eliminate invalid candidates.
- Eliminate equivalent candidates where appropriate.
- Preserve the original voicing as a candidate when valid.
- Support deterministic generation.
- Support configurable candidate limits.
- Preserve the ability to reconstruct the selected
  candidate as a valid Chord Spec.

An initial target of up to 50–200 candidates per chord
may be reasonable.

However, the actual candidate count depends on the
existing Chord Spec parameter space.

Do not introduce unsupported voicing dimensions
to reach a target candidate count.

### 16.5 Candidate limits

If the number of valid candidates exceeds the
configured candidate limit, use a reproducible
selection strategy.

The selection strategy should preserve useful
diversity across supported:

- Inversions
- Voicing styles
- Octave placements
- Registers

Avoid retaining only candidates that are similar
to the original voicing.

Otherwise, candidate pruning may unnecessarily
restrict the global optimization result.

### 16.6 Locked pads

For a locked pad, the original valid voicing is
the only available candidate.

---

## 17. Hard Constraints

Invalid candidates must be eliminated before optimization.

Hard constraints may include:

- Existing Chord Spec validation rules
- Allowed MIDI note range
- Allowed chord span
- Allowed inversion settings
- Allowed voicing styles
- Locked Chord Spec parameters
- Fixed bass note, if supported
- Fixed soprano note, if supported
- Instrument-specific register restrictions

Additional constraints may filter generated MIDI notes,
but must not create unsupported Chord Specs.

For example, a register constraint may reject a voicing
whose lowest note is too low.

It must not independently rewrite that voicing into a
form that cannot be represented by the existing model.

If no valid candidate remains for a pad, the optimizer
must report the problem rather than silently relaxing
constraints.

A hard constraint makes a candidate invalid.

A soft cost makes a candidate less desirable while
allowing it to participate in optimization.

---

## 18. Transition Cost Function

The transition cost should combine multiple musical
objectives rather than relying on a single distance
metric.

Conceptually:

    transition_cost(A, B) =
        w1 * voice_movement_cost(A, B)
      + w2 * common_tone_loss_cost(A, B)
      + w3 * soprano_movement_cost(A, B)
      + w4 * bass_movement_cost(A, B)
      + w5 * voice_crossing_cost(A, B)
      + w6 * spacing_change_cost(A, B)
      + w7 * register_change_cost(A, B)
      + w8 * voice_count_change_cost(A, B)
      + w9 * harmonic_resolution_cost(A, B)

Each component should be independently configurable.

Not all components need to be implemented in the
initial version.

Cost components should be normalized or calibrated
so that their numerical scales do not unintentionally
dominate the overall objective.

### 18.1 Minimum voice movement

For chords with equal voice counts and established
voice correspondences:

    voice_movement_cost(A, B) =
        sum(abs(A[i] - B[i]))

Distances are measured in semitones.

Example:

    Dm7:   [50, 53, 57, 60]
    G7:    [50, 53, 55, 59]
    Cmaj7: [52, 55, 59, 60]

    Dm7 -> G7:
    0 + 0 + 2 + 1 = 3

    G7 -> Cmaj7:
    2 + 2 + 4 + 1 = 9

    Total movement: 12 semitones

The optimizer should generally favor small movements
between corresponding voices.

However, minimum voice movement alone is not sufficient
to guarantee musically desirable voicings.

### 18.2 Common-tone preservation

Reward the preservation of identical MIDI pitches
across chord transitions.

Distinguish between:

- Identical pitch and register
- Identical pitch class in a different octave

Preserving an actual MIDI pitch should generally
receive a stronger reward.

Avoid excessive double-counting with voice movement
cost.

### 18.3 Soprano movement

Evaluate movement of the highest voice independently.

Possible objectives:

- Prefer smooth melodic movement.
- Avoid excessive leaps.
- Preserve important melodic tensions.
- Encourage appropriate melodic resolutions.

The soprano voice is especially important because
listeners often perceive it as an implicit melody.

Since the optimization graph supports arbitrary
harmonic paths, the optimizer must not assume a
single fixed soprano melody.

Longer melodic contours may require additional
path-specific objectives in a future implementation.

### 18.4 Bass movement

Evaluate movement of the lowest voice independently.

Possible objectives:

- Minimum bass movement
- Root-based bass movement
- Pedal tones
- Ascending bass movement
- Descending bass movement
- User-defined bass preferences

These objectives must operate on valid candidate
voicings.

They must not introduce bass configurations that
cannot be represented by the existing Chord Spec model.

Minimum bass movement should not automatically override
the intended harmonic function.

Directional bass preferences must be applied carefully
to graphs containing cycles or opposing transitions.

### 18.5 Voice crossing

Penalize undesirable crossing of established voice
identities.

If voices are represented only as sorted MIDI note
arrays, voice crossing cannot be meaningfully evaluated
without an explicit voice-assignment model.

This component may therefore be deferred until the
required voice identity representation is available.

### 18.6 Spacing consistency

Evaluate changes in:

- Overall chord span
- Distance between adjacent voices
- Distribution of notes across registers
- Chord density

Avoid abrupt changes unless intentionally requested
by the optimization profile.

### 18.7 Register consistency

Penalize undesirable changes in:

- Average MIDI pitch
- Lowest pitch
- Highest pitch
- Register distribution

This is especially relevant for synthesizer presets
whose timbre changes significantly across the keyboard.

### 18.8 Variable voice counts

The existing chord model may generate chords containing
different numbers of notes.

The optimizer must support transitions between such
chords.

Possible approaches:

- Minimum-cost voice assignment
- Hungarian algorithm with dummy voices
- Order-preserving dynamic programming
- Explicit voice entry and exit penalties

Dummy voices can represent notes appearing or
disappearing.

Voice entry and exit costs should be configurable.

Supporting unequal voice counts does not authorize
the optimizer to independently add or remove chord notes.

The note composition of each candidate remains
governed by the existing Chord Spec model.

Order-preserving dynamic programming is a reasonable
initial option when smooth, non-crossing voice
assignments are preferred.

### 18.9 Harmonic resolution

Optionally reward musically meaningful resolutions:

- Leading tone resolving to tonic
- Dominant seventh resolving downward
- Suspensions resolving appropriately
- Chromatic tensions resolving by semitone
- Guide-tone movement

These rules should be contextual and style-dependent
rather than universally enforced.

Harmonic resolution scoring should distinguish between:

- Intra-cluster transitions
- Inter-cluster transitions
- Actual harmonic identities
- Configured transition direction

For example, a transition between two tonic variations
should not be evaluated as though it were a
dominant-tonic cadence.

Do not assume that every configured inter-cluster
connection represents a conventional functional
harmonic resolution.

### 18.10 Directional versus symmetric costs

Some transition cost components may be symmetric.

For example:

    voice_movement_cost(A, B) =
    voice_movement_cost(B, A)

Other components may be directional.

For example:

    harmonic_resolution_cost(A, B) !=
    harmonic_resolution_cost(B, A)

The graph must preserve transition directionality.

Symmetric cost components may be cached and reused
in both directions for computational efficiency.

---

## 19. Individual Voicing Cost

In addition to transition costs, each candidate
voicing should have an individual quality cost.

Conceptually:

    voicing_cost(V) =
        w1 * register_penalty(V)
      + w2 * spacing_penalty(V)
      + w3 * muddiness_penalty(V)
      + w4 * density_penalty(V)
      + w5 * style_deviation_penalty(V)

Additional components may be introduced where supported
by the existing chord model.

For example:

- Omission penalty
- Doubling penalty
- Inversion preference

This prevents the optimizer from selecting poor
individual voicings merely because they transition
efficiently.

### 19.1 Register quality

Prefer register placements appropriate for the
target instrument and synthesizer preset.

### 19.2 Spacing quality

Prefer musically appropriate distances between
adjacent notes.

### 19.3 Muddiness penalty

Penalize excessively dense intervals in low registers.

The penalty should depend on both interval size
and register placement.

MIDI-note-based muddiness scoring is a heuristic.

Actual muddiness also depends on synthesizer timbre,
effects and performance characteristics.

### 19.4 Density quality

Prefer an appropriate distribution of notes
across the available register.

### 19.5 Style deviation

Penalize deviations from the selected optimization
profile where appropriate.

All style preferences must remain compatible with
the existing Chord Spec model.

---

## 20. Global Objective Function

Let:

    V[i] = selected candidate voicing for pad i

    E_intra = all intra-cluster chord edges

    E_inter = all chord edges derived from enabled
              cluster connections

    W[i,j] = effective weight of transition i -> j

Define:

    individual_cost =
        sum(voicing_cost(V[i]))

    intra_cluster_cost =
        sum(
          W[i,j] * transition_cost(V[i], V[j])
          for every edge in E_intra
        )

    inter_cluster_cost =
        sum(
          W[i,j] * transition_cost(V[i], V[j])
          for every edge in E_inter
        )

The principal global objective is:

    total_cost =
        alpha * individual_cost
      + beta  * intra_cluster_cost
      + gamma * inter_cluster_cost

An extended objective may include:

    total_cost =
        alpha * individual_cost
      + beta  * intra_cluster_cost
      + gamma * inter_cluster_cost
      + delta * worst_case_transition_cost
      + eta   * diversity_penalty

Where:

- alpha controls individual voicing quality.
- beta controls intra-cluster coherence.
- gamma controls inter-cluster coherence.
- delta controls worst-case transition quality.
- eta controls preservation of musical diversity.

Apply the configured normalization policy to the
corresponding cost components.

Empty objective groups contribute zero cost.

The optimizer must jointly select one valid candidate
voicing for each participating pad.

All configured cluster connections must be considered
simultaneously.

The optimizer must not solve the intra-cluster and
inter-cluster objectives independently and treat
their results as final.

The optimizer must not optimize each possible
harmonic path independently.

The final result must represent a joint compromise
between all configured musical objectives.

A chord pad must retain the same final voicing
regardless of which configured harmonic path
the customer chooses.

---

## 21. Worst-Case Transition Optimization

Optimizing only the average transition cost may
produce a result where most transitions sound good
but a few transitions sound particularly poor.

This is undesirable for Sample Cat because customers
should be able to freely recombine chord variations.

Therefore, optionally include a worst-case transition
penalty.

For example:

    worst_transition_cost =
        max(
          transition_cost(edge)
          for every participating edge
        )

An extended objective could be:

    total_cost =
        individual_cost
      + intra_cluster_cost
      + inter_cluster_cost
      + delta * worst_transition_cost

Alternative approaches include:

- Penalize transitions exceeding a configurable threshold.
- Penalize the average of the worst K transitions.
- Penalize the upper percentile of transition costs.
- Minimize the maximum inter-cluster transition cost.
- Minimize the maximum intra-cluster transition cost.
- Penalize unusually poor individual cluster connections.

The purpose is to avoid isolated poor transitions
within an otherwise well-optimized Session.

This is particularly relevant to Sample Cat's freely
recombinable chord performance concept.

Worst-case scoring must use a consistent and documented
cost scale.

When no transition edges exist, the worst-case
transition penalty is zero.

---

## 22. Diversity Preservation

The optimizer should not make chord variations
unnecessarily similar.

Smooth voice leading must not eliminate meaningful
musical differences between variations.

For example, if several pads intentionally contain
the same harmonic identity with different voicings,
the optimizer should preserve their usefulness as
distinct musical choices.

Possible mechanisms:

- Penalize identical optimized MIDI note configurations
  within a cluster when distinct voicings are intended.

- Reward meaningful differences in voicing structure.

- Preserve user-locked variation characteristics.

- Enforce a minimum degree of voicing diversity
  where appropriate.

An optional diversity penalty may be added to the
global objective.

Diversity scoring must not introduce unsupported
Chord Spec configurations.

It must not change harmonic identities.

It should not penalize intentional duplication
when duplication is explicitly desired by the user.

The goal is musical coherence without musical
homogenization.

---

## 23. Optimization Algorithm Options

The optimization problem is a discrete global
optimization problem.

Each pad has a finite collection of valid candidate
voicings.

The optimizer must select one candidate per pad.

If each of the 16 pads has 100 candidates, the
unrestricted search space contains:

    100^16 = 10^32

possible assignments.

Exhaustive search is therefore not practical for
typical candidate collections.

### Option A: Independent cluster optimization

Optimize each cluster independently using only
intra-cluster transition costs.

Advantages:

- Simple implementation
- Relatively fast execution
- Easy debugging
- Useful initialization strategy

Disadvantages:

- Ignores inter-cluster compatibility
- Does not solve the complete global objective

Independent cluster optimization must not be treated
as the final Sample Cat optimization result when
inter-cluster connections exist.

### Option B: Coordinate descent

1. Initialize one candidate voicing per pad.
2. Select a pad.
3. Evaluate all valid candidate voicings for that pad.
4. Calculate the resulting change in the global objective.
5. Replace the current voicing with the best candidate,
   keeping all other selected voicings fixed.
6. Repeat for all participating pads.
7. Continue until no meaningful improvement occurs.

Advantages:

- Relatively simple
- Computationally efficient
- Supports arbitrary directed graphs
- Directly supports the global objective
- Easy to combine with multiple random restarts
- No external solver dependency required

Disadvantages:

- Can become trapped in local minima

Recommended as the initial global optimization algorithm.

### Option C: Simulated annealing

Randomly modify selected voicings.

Accept improvements and occasionally accept worse
solutions according to a decreasing temperature schedule.

Advantages:

- Can escape local minima
- Supports complex objective functions
- Supports arbitrary directed graphs
- Suitable for offline audio production

Disadvantages:

- Requires tuning
- Does not guarantee a globally optimal solution

Recommended as a subsequent refinement.

### Option D: Beam search

Maintain a limited collection of promising partial
voicing assignments.

Advantages:

- Configurable search width
- Can produce multiple promising solutions
- More systematic than purely random search

Disadvantages:

- More complex for densely connected cyclic graphs
- Partial assignments require meaningful cost estimates

### Option E: Constraint programming / integer optimization

Represent candidate selection and transition costs as
a formal discrete optimization problem.

Possible technologies:

- CP-SAT
- Mixed-integer programming
- Constraint optimization

Advantages:

- Explicit constraint handling
- Potential optimality guarantees or bounds
- Useful as a benchmark for heuristic algorithms

Disadvantages:

- Additional solver dependencies
- Potentially expensive for large candidate collections

### Option F: Hybrid optimization

Combine multiple algorithms.

For example:

1. Initialize using existing pad voicings.
2. Apply global coordinate descent.
3. Perform multiple random restarts.
4. Retain the best resulting solution.
5. Refine using simulated annealing.
6. Apply a final coordinate descent pass.

This is a promising long-term approach for offline
Sample Cat production.

---

## 24. Recommended Initial Implementation

Use the following approach:

1. Read the current Chord Specs from all participating pads.

2. Read the configured optimization dimensions.

3. Read the user-defined harmonic cluster configuration.

4. Read the user-defined cluster connections.

5. Validate cluster membership and connections.

6. Generate all intra-cluster transition edges.

7. Expand every enabled cluster connection into
   all corresponding inter-cluster chord edges.

8. Construct the complete optimization graph.

9. Generate valid candidate Chord Specs.

10. Resolve candidates into MIDI note configurations
    using existing chord generation functionality.

11. Apply hard constraints.

12. Precompute individual voicing costs.

13. Precompute transition cost matrices for all edges.

14. Generate an initial candidate assignment.

15. Apply global coordinate descent.

16. Perform multiple random restarts.

17. Retain the best resulting solution.

18. Optionally refine using simulated annealing.

19. Generate a detailed optimization report.

20. Present the optimized Chord Specs for preview.

21. Apply the result when confirmed by the user.

Possible initialization strategies:

- Existing pad voicings
- Random valid candidates
- Independently optimized clusters
- Lowest individual-cost candidates

The original assignment should be retained as a
baseline whenever it satisfies all hard constraints.

The optimizer should not return a worse feasible
solution than the original assignment according to
the configured objective.

The algorithm must operate on arbitrary directed
graphs.

It must not assume that the graph represents a
linear sequence or a single cycle.

Heuristic optimization should be described as finding
the best solution discovered within the configured
search budget.

Do not claim mathematical global optimality unless
it has actually been established.

---

## 25. Computational Efficiency

### 25.1 Precomputed transition cost matrices

For each directed graph edge A -> B, precompute
the transition cost between every candidate of A
and every candidate of B.

For example:

    cost_matrix[A, B][candidate_a, candidate_b]

If each pad has 100 candidates, each edge requires
up to:

    100 * 100 = 10,000

candidate-pair evaluations.

Initial four-connection graph:

    112 * 10,000 = 1,120,000
    candidate-pair evaluations

Extended five-connection graph:

    128 * 10,000 = 1,280,000
    candidate-pair evaluations

Fully interconnected graph:

    240 * 10,000 = 2,400,000
    candidate-pair evaluations

These are illustrative counts before candidate
deduplication and cost caching.

Precomputed transition matrices should be generated
only for configured chord edges.

### 25.2 Symmetric cost caching

Symmetric transition cost components may be reused
across reverse edges.

Directional cost components must retain their
direction-specific values.

### 25.3 Incremental objective evaluation

During coordinate descent, changing the selected
voicing of one pad affects only:

- Its individual voicing cost
- Its incoming transition edges
- Its outgoing transition edges
- Any enabled diversity components affected by the change
- Any enabled worst-case components affected by the change

The optimizer should not unnecessarily recalculate
the entire objective after every candidate change.

### 25.4 Parallelization

Independent operations may be parallelized:

- Candidate generation
- Individual voicing cost calculation
- Transition cost matrix construction
- Independent random restarts

Parallelization should preserve reproducibility when
the same configuration and random seed are supplied.

### 25.5 Memory considerations

Transition matrices should use memory-efficient
representations where appropriate.

Avoid storing large numbers of unnecessarily complex
Elixir data structures for scalar transition costs.

Benchmark the actual implementation before introducing
more sophisticated storage mechanisms.

### 25.6 Search budget

The optimizer should support configurable:

- Maximum candidate count per pad
- Maximum iterations
- Number of random restarts
- Convergence threshold
- Optional maximum runtime
- Random seed

The user should be able to choose between relatively
fast interactive optimization and more extensive
offline production optimization.

---

## 26. Optimization Profiles

Different musical styles and synthesizer presets
should use different optimization configurations.

Profiles may influence:

- Candidate generation restrictions
- Permitted optimization dimensions
- Individual voicing cost weights
- Transition cost weights
- Intra-cluster importance
- Inter-cluster importance
- Register preferences
- Spacing preferences
- Diversity preferences
- Worst-case transition penalties

Profiles must not introduce unsupported chord features.

Profiles should be data-driven rather than hardcoded.

The following profiles are illustrative starting points.

### 26.1 Atmospheric Pad

- Prefer wider supported voicings.
- Strong common-tone preservation.
- Smooth upper-voice movement.
- Avoid muddy lower registers.
- Favor smooth transitions across clusters.

### 26.2 Rhodes / Neo Soul

- Prefer compact or moderately open supported voicings.
- Strong voice-leading optimization.
- Maintain smooth soprano movement.
- Favor appropriate register placement.
- Preserve meaningful harmonic variation.

### 26.3 French House

- Prefer punchy and compact supported voicings.
- Maintain consistent register.
- Maintain consistent chord density.
- Avoid excessive low-frequency content.
- Favor coherence when rapidly switching chord variations.

### 26.4 Expressive Strings

- Strong individual voice continuity.
- Smooth melodic movement.
- Avoid undesirable voice crossing where measurable.
- Support intentional contrary motion where appropriate.

### 26.5 Cinematic

- Allow wide register distribution.
- Permit intentional melodic leaps.
- Support dramatic changes in chord span.
- Emphasize emotional contrast.

### 26.6 Profile compatibility

All profile preferences must remain compatible with
the existing Chord Spec model.

A profile may prefer a particular voicing style only
if that style is already supported by the existing model.

Profiles must not silently change:

- Harmonic identities
- Cluster membership
- Cluster connections
- Physical pad positions
- Performance specifications

---

## 27. Cluster Configuration Presets

Provide optional convenience presets for creating
cluster arrangements and cluster connections.

Presets must generate ordinary editable configurations.

They must not introduce special optimization logic.

### 27.1 Sequential Cycle

Illustrative four-cluster preset:

    1 -> 2
    2 -> 3
    3 -> 4
    4 -> 1

This is the initial Sample Cat configuration.

### 27.2 Sequential Open

Illustrative four-cluster preset:

    1 -> 2
    2 -> 3
    3 -> 4

### 27.3 Fully Interconnected

Illustrative four-cluster preset:

    1 -> 2
    1 -> 3
    1 -> 4

    2 -> 1
    2 -> 3
    2 -> 4

    3 -> 1
    3 -> 2
    3 -> 4

    4 -> 1
    4 -> 2
    4 -> 3

### 27.4 No Inter-Cluster Connections

Only intra-cluster optimization is performed.

### 27.5 Custom

Arbitrary user-defined cluster membership and
directed cluster connections.

### 27.6 Preset behavior

Where applicable, presets should be generated dynamically
for the current number of clusters.

Applying a connection preset must not modify:

- Chord Specs
- Harmonic identities
- Cluster membership
- Physical pad positions
- WAV slice ordering

The explicit user configuration remains the source
of truth after applying a preset.

---

## 28. Example Configuration

The following YAML is illustrative.

Actual field names and data structures must be aligned
with the existing Mensch architecture.

The example deliberately uses a custom branching
configuration to demonstrate the generic graph model.

    optimization:
      algorithm: coordinate_descent

      random_seed: 42
      random_restarts: 20
      max_iterations: 100
      max_candidates_per_chord: 100

      candidate_generation:
        source: existing_chord_spec_model

        preserve_harmonic_identity: true
        preserve_performance_parameters: true
        include_original_voicing: true

        allowed_voicing_styles: model_supported

        optimize:
          inversion: true
          octave: true
          voicing_style: true

      locked_pads: []

      clusters:
        - id: 1
          name: Cluster 1
          pads: [1, 2, 3, 4]
          intra_cluster_weight: 1.0

        - id: 2
          name: Cluster 2
          pads: [5, 6, 7, 8]
          intra_cluster_weight: 1.0

        - id: 3
          name: Cluster 3
          pads: [9, 10, 11, 12]
          intra_cluster_weight: 1.0

        - id: 4
          name: Cluster 4
          pads: [13, 14, 15, 16]
          intra_cluster_weight: 1.0

      cluster_transitions:
        - from: 1
          to: 2
          weight: 1.0
          enabled: true

        - from: 2
          to: 3
          weight: 1.0
          enabled: true

        - from: 3
          to: 4
          weight: 1.0
          enabled: true

        - from: 4
          to: 1
          weight: 1.0
          enabled: true

        - from: 3
          to: 1
          weight: 1.0
          enabled: true

      objective:
        normalization:
          individual_voicing: per_pad
          intra_cluster: per_cluster
          inter_cluster: per_connection
          normalize_objective_groups: true

        individual_voicing_weight: 1.0
        intra_cluster_weight: 1.0
        inter_cluster_weight: 1.0

        worst_case_transition_weight: 0.0
        diversity_weight: 0.0

      constraints:
        min_midi_note: 48
        max_midi_note: 84
        max_chord_span: 36

      transition_weights:
        voice_movement: 10.0
        common_tone_loss: 8.0
        soprano_movement: 7.0
        bass_movement: 5.0
        voice_crossing: 0.0
        spacing_change: 4.0
        register_change: 5.0
        voice_count_change: 3.0
        harmonic_resolution: 0.0

      voicing_weights:
        register: 8.0
        spacing: 5.0
        muddiness: 8.0
        density: 4.0
        style_deviation: 5.0

The example contains five enabled cluster connections
and therefore generates 128 directed chord transitions.

The numerical optimization weights are illustrative
starting hypotheses.

They must be calibrated through listening tests.

Unsupported Chord Spec optimization dimensions must
not be silently enabled.

The configuration must not be hardcoded into the
generic optimization engine.

The physical chord matrix definition should be reused
from the existing Mensch implementation.

---

## 29. Suggested Mensch Architecture

Before introducing new modules, inspect the existing
Mensch codebase and identify functionality that can
be reused.

Do not create duplicate implementations of:

- Chord Specs
- Chord generation
- Voicing generation rules
- Inversion logic
- MIDI note calculation
- Chord validation
- Chord matrix
- Pad addressing

The following module structure is illustrative and
should be adapted to existing project conventions.

    Mensch.Optimization.Cluster
    Mensch.Optimization.ClusterConfiguration

    Mensch.Optimization.ClusterConnection
    Mensch.Optimization.ClusterTransitionGraph

    Mensch.Optimization.TransitionGraph

    Mensch.Optimization.CandidateGenerator
    Mensch.Optimization.Constraints

    Mensch.Optimization.VoiceAssignment
    Mensch.Optimization.TransitionCost
    Mensch.Optimization.VoicingCost
    Mensch.Optimization.CostMatrix
    Mensch.Optimization.Objective
    Mensch.Optimization.Profile
    Mensch.Optimization.Report

    Mensch.Optimization.Algorithms.CoordinateDescent
    Mensch.Optimization.Algorithms.SimulatedAnnealing
    Mensch.Optimization.Algorithms.BeamSearch

### 29.1 CandidateGenerator

Acts as an adapter between the existing Chord Spec
model and the optimization engine.

It should enumerate valid combinations of supported
Chord Spec parameters and delegate MIDI note generation
to the existing chord engine.

### 29.2 ClusterTransitionGraph

Represents the user-defined connections between
harmonic clusters.

### 29.3 TransitionGraph

Represents the expanded chord-to-chord optimization graph.

It generates:

- All intra-cluster edges
- All inter-cluster edges derived from enabled connections

The distinction between the two graph levels
should be explicit.

The optimizer operates on the expanded chord graph.

The user configures the higher-level cluster graph.

### 29.4 Objective

Combines individual voicing costs, transition costs,
normalization policies and optional advanced objectives.

### 29.5 Optimization algorithms

Consume:

- Valid candidate collections
- The expanded chord transition graph
- The configured objective
- The configured search budget

They must not contain Sample Cat-specific harmonic
progression logic.

### 29.6 Separation from real-time playback

Prefer pure functions for:

- Candidate generation
- Graph construction
- Cost calculation
- Objective evaluation
- Optimization

The optimizer should remain independent of real-time
playback, MIDI streaming and Phoenix LiveView.

Phoenix LiveView should provide configuration,
visualization and result presentation rather than
containing the core optimization logic.

Computationally expensive optimization runs should
not block the real-time MIDI performance engine.

---

## 30. Graph Construction Algorithm

Conceptual pseudocode:

    function build_transition_graph(
        clusters,
        cluster_transitions
    ):

        validate_configuration(
            clusters,
            cluster_transitions
        )

        edges = []

        for cluster in clusters:

            for source_pad in cluster.pads:

                for destination_pad in cluster.pads:

                    if source_pad != destination_pad:

                        edges.add(
                            from: source_pad,
                            to: destination_pad,
                            type: intra_cluster,
                            cluster: cluster.id,
                            weight: cluster.intra_cluster_weight
                        )

        for connection in cluster_transitions:

            if connection.enabled:

                source_cluster =
                    find_cluster(connection.from)

                destination_cluster =
                    find_cluster(connection.to)

                for source_pad in source_cluster.pads:

                    for destination_pad
                        in destination_cluster.pads:

                        edges.add(
                            from: source_pad,
                            to: destination_pad,
                            type: inter_cluster,
                            connection: connection.id,
                            weight: connection.weight
                        )

        return edges

The pseudocode illustrates the required behavior.

It is not intended to prescribe actual Elixir
data structures or syntax.

Graph construction should be implemented as a pure
and independently testable function.

No implicit progression edges should be generated.

---

## 31. User Interface Requirements

### 31.1 Physical chord matrix

Extend the existing Mensch chord matrix to support
visual configuration of harmonic clusters.

Preserve the existing two-row, eight-column layout.

The user interface should clearly distinguish:

- Physical pad position
- Harmonic identity
- Cluster membership
- Locked pad status
- Optimization status

Cluster membership could be indicated by color.

Illustrative initial layout:

    Row 1:
    [C1] [C1] [C1] [C1] | [C2] [C2] [C2] [C2]

    Row 2:
    [C3] [C3] [C3] [C3] | [C4] [C4] [C4] [C4]

The user should not be required to define an order
of individual pads within a cluster.

### 31.2 Cluster editing

The user should be able to:

- Create clusters.
- Delete clusters.
- Rename clusters.
- Assign pads to clusters.
- Remove pads from clusters.
- Change cluster weights.
- Apply optional cluster configuration presets.

Changing cluster membership must not silently
change the underlying Chord Specs.

### 31.3 Cluster connection editing

The user should be able to:

- Select a source cluster.
- Select one or multiple destination clusters.
- Add directed connections.
- Remove directed connections.
- Enable or disable connections.
- Configure individual connection weights.
- Apply optional connection presets.

### 31.4 Cluster transition matrix

A directed adjacency matrix may provide a compact
configuration interface.

Rows represent source clusters.

Columns represent destination clusters.

Example:

    FROM / TO    C1    C2    C3    C4
    ---------------------------------
    C1            -     X     .     .
    C2            .     -     X     .
    C3            X     .     -     X
    C4            X     .     .     -

Where:

    X = enabled cluster connection
    . = no enabled cluster connection
    - = intra-cluster transitions handled automatically

Each editable off-diagonal cell represents one
directed cluster connection.

The user should be able to toggle individual
connections and configure their weights.

The matrix dimensions must adapt dynamically to
the current number of clusters.

An adjacency matrix is a proposed UI design,
not a mandatory implementation detail.

### 31.5 Graph visualization

Optionally visualize the configured cluster transition
graph using nodes and directed arrows.

The visualization should make branching connections,
reverse connections and multiple cycles apparent.

Display:

- Number of participating pads
- Number of harmonic clusters
- Number of enabled cluster connections
- Number of generated intra-cluster edges
- Number of generated inter-cluster edges
- Total number of optimization edges

### 31.6 Optimization settings

The user should be able to:

- Select an optimization profile.
- Configure supported optimization dimensions.
- Restrict allowed parameter values.
- Lock individual pad voicings.
- Configure register constraints.
- Configure objective weights.
- Configure normalization policy.
- Configure search budget.
- Trigger global optimization.

Changing cluster membership, cluster connections
or optimization settings must not silently modify
the existing Chord Specs.

The user must explicitly trigger optimization.

### 31.7 Persistence

Persist the relevant configuration with the Session
or Mensch project.

This includes:

- Cluster membership
- Cluster connections
- Connection weights
- Cluster weights
- Optimization profile
- Optimization dimensions
- Constraints
- Locked pads
- Search configuration

---

## 32. Optimization Output

The optimization result should contain:

- Session or project identifier
- Key, if applicable
- Original Chord Spec for every participating pad
- Optimized Chord Spec for every participating pad
- Original MIDI notes
- Optimized MIDI notes
- Stable pad identifier
- Physical row and column
- Trig number
- Cluster membership
- Cluster configuration
- Configured cluster connections
- Expanded optimization graph
- Optimization profile
- Total objective cost before optimization
- Total objective cost after optimization
- Individual voicing costs
- Intra-cluster transition costs
- Inter-cluster transition costs
- Per-cluster costs
- Per-connection costs
- Average transition cost
- Worst transition cost
- Diversity metrics, if enabled
- Random seed
- Optimization configuration
- Optimizer version
- Optimization runtime
- Termination reason

The output should be serializable for reproducibility
and subsequent rendering.

The optimized Chord Specs must remain valid inputs
to existing Mensch chord and performance generation
functionality.

Optimization must not change physical pad positions
or eventual WAV slice ordering.

---

## 33. Optimization Report

The report should help the user understand whether
the optimization has improved the Session.

Illustrative report:

    Session: Horizons
    Key: C major

    Pads: 16
    Clusters: 4
    Enabled cluster connections: 5

    Intra-cluster edges: 48
    Inter-cluster edges: 80
    Total directed edges: 128

    Optimization algorithm: coordinate descent
    Random restarts: 20

    Original objective cost: ...
    Optimized objective cost: ...
    Relative improvement: ... %

    Individual voicing cost before: ...
    Individual voicing cost after: ...

    Intra-cluster cost before: ...
    Intra-cluster cost after: ...

    Inter-cluster cost before: ...
    Inter-cluster cost after: ...

    Per-connection costs:

    C1 -> C2: ...
    C2 -> C3: ...
    C3 -> C4: ...
    C4 -> C1: ...
    C3 -> C1: ...

    Worst intra-cluster transition: ...
    Worst inter-cluster transition: ...

    Changed pads: ...
    Unchanged pads: ...
    Locked pads: ...

    Runtime: ...
    Termination reason: ...

Relative improvement should only be reported when
the baseline and cost scale permit a meaningful
percentage calculation.

The report should expose trade-offs.

For example, a global optimization result may improve
inter-cluster coherence substantially while slightly
worsening intra-cluster coherence.

Such trade-offs should be visible rather than hidden
behind a single aggregate score.

The user should also be able to identify individual
transitions with unusually high costs.

For clusters with multiple outgoing connections,
the report should make differences in transition
quality visible.

For example:

    Cluster 3 -> Cluster 4
    Cluster 3 -> Cluster 1

The user should be able to inspect whether one
connection has substantially higher transition costs
than the other.

---

## 34. Preview, Apply and Revert

Optimization should initially produce a proposed result.

The user should be able to:

- Preview optimized chord pads.
- Compare original and optimized voicings.
- Audition individual clusters.
- Audition transitions within a cluster.
- Audition transitions along configured cluster connections.
- Audition randomly selected valid harmonic paths.
- Audition alternative branching paths.
- Audition the worst-scoring transitions.
- Inspect changes to Chord Spec parameters.
- Apply the optimized result.
- Reject the optimized result.
- Restore the original voicings.

The optimizer must not silently overwrite existing
Chord Specs.

Where appropriate, applying an optimization result
should integrate with existing undo or project
history functionality.

The preview should use the existing two-row,
eight-column chord matrix.

If the underlying Chord Specs or graph configuration
change after optimization, the preview result should
be marked as stale or invalidated before application.

---

## 35. Evaluation and Testing

### 35.1 Chord model compatibility

Verify that:

- Every generated candidate is a valid Chord Spec.
- Unsupported voicing styles are never generated.
- Locked Chord Spec parameters remain unchanged.
- Locked pad voicings remain unchanged.
- Harmonic identities remain unchanged.
- Performance parameters remain unchanged.
- Existing MIDI note generation produces expected notes.
- Future supported voicing styles can be discovered
  without duplicating their harmonic implementation.

### 35.2 Physical matrix compatibility

Verify that:

- The existing 2 x 8 matrix layout is preserved.
- Trigs 1–8 correspond to physical row 1.
- Trigs 9–16 correspond to physical row 2.
- Pad coordinates map correctly to trig numbers.
- Cluster assignment does not change pad positions.
- Optimization does not change WAV slice ordering.

### 35.3 Cluster configuration

Test:

- Initial four clusters of four pads
- Arbitrary custom clusters
- Clusters spanning both physical rows
- Different cluster sizes
- Different numbers of clusters
- Single-pad clusters
- Unassigned pads
- Invalid pad references
- Duplicate pad assignments
- Cluster deletion

Changing cluster configuration must change the
optimization graph without changing physical
pad positions.

### 35.4 Cluster graph validation

Verify support for:

- Arbitrary directed cluster connections
- Multiple outgoing connections
- Multiple incoming connections
- Cyclic graphs
- Multiple overlapping cycles
- Branching graphs
- Disconnected graphs
- Clusters without outgoing connections
- Clusters without incoming connections
- Disabled connections
- Different connection weights
- Different cluster sizes

Verify rejection of:

- Invalid cluster identifiers
- Duplicate directed connections
- Self-connections
- Invalid connection weights

### 35.5 Chord graph construction

Verify that:

- Every distinct pad pair within a cluster produces
  both directed transition edges.

- No intra-cluster self-transition edges are generated.

- Every enabled cluster connection generates the
  Cartesian product of its source and destination pads.

- Reverse cluster connections are not automatically
  generated.

- Disabled connections generate no chord edges.

- Cluster numbering does not determine cluster
  connections.

- Physical pad positions do not determine cluster
  connections.

- No implicit loop closure edges are generated.

- Explicit closing connections are respected.

- Every generated inter-cluster chord edge inherits
  its configured connection weight.

- Changing pad order within a cluster does not
  change the optimization graph.

### 35.6 Example edge-count tests

Initial Sequential Cycle:

    Cluster connections: 4
    Intra-cluster edges: 48
    Inter-cluster edges: 64
    Total edges: 112

Extended branching graph:

    Cluster connections: 5
    Intra-cluster edges: 48
    Inter-cluster edges: 80
    Total edges: 128

Sequential Open:

    Cluster connections: 3
    Intra-cluster edges: 48
    Inter-cluster edges: 48
    Total edges: 96

Fully Interconnected:

    Cluster connections: 12
    Intra-cluster edges: 48
    Inter-cluster edges: 192
    Total edges: 240

No inter-cluster connections:

    Cluster connections: 0
    Intra-cluster edges: 48
    Inter-cluster edges: 0
    Total edges: 48

These are test fixtures, not architectural constants.

Additional tests must cover arbitrary cluster sizes
and arbitrary valid cluster graphs.

### 35.7 Global optimization correctness

Verify that:

- Every participating pad receives exactly one
  final optimized Chord Spec.

- All enabled cluster connections contribute
  to the same global objective.

- A cluster with multiple outgoing connections
  is optimized jointly against all configured
  destination clusters.

- A cluster with multiple incoming connections
  is optimized jointly against all configured
  source clusters.

- The optimizer does not generate different
  final voicings for different harmonic paths.

- Adding a cluster connection changes the
  optimization graph appropriately.

- Removing a cluster connection removes only
  the corresponding inter-cluster edges.

- Changing connection weights changes the
  objective accordingly.

- Existing Chord Spec validation remains authoritative.

- Harmonic identities remain unchanged.

- Physical pad positions remain unchanged.

- WAV slice ordering remains unchanged.

### 35.8 Normalization correctness

Verify that:

- Per-edge weighting behaves as documented.
- Per-cluster normalization behaves as documented.
- Per-connection normalization behaves as documented.
- Global objective-group normalization behaves
  as documented.
- Empty edge groups contribute zero cost.
- Groups with zero total weight contribute zero cost.
- Different cluster sizes are handled correctly.
- Adding connections does not unintentionally alter
  objective-group balance under normalized weighting.

### 35.9 Algorithm correctness

Verify that:

- Incremental objective evaluation agrees with full
  objective evaluation.

- Precomputed transition costs agree with directly
  calculated transition costs.

- Coordinate descent does not increase the configured
  objective during accepted updates.

- The best result across random restarts is retained.

- Identical inputs and random seeds produce reproducible
  results.

- Small synthetic problems can be compared against
  exhaustive search to evaluate solution quality.

- Locked pads remain fixed throughout optimization.

- The original feasible assignment remains available
  as a baseline.

### 35.10 Mathematical evaluation

Compare:

- Original voicings
- Intra-cluster-only optimization
- Inter-cluster-only optimization
- Combined global optimization
- Combined optimization with random restarts
- Combined optimization with simulated annealing

Measure:

- Average voice movement
- Maximum voice movement
- Common-tone preservation
- Average intra-cluster transition cost
- Average inter-cluster transition cost
- Worst intra-cluster transition cost
- Worst inter-cluster transition cost
- Per-connection transition cost
- Individual voicing quality
- Diversity
- Optimization runtime
- Objective improvement

### 35.11 Musical evaluation

Render representative Sessions on the target synthesizer.

Evaluate:

- Musical coherence
- Expressiveness
- Perceived harmonic richness
- Soprano movement
- Bass movement
- Register consistency
- Coherence within harmonic clusters
- Compatibility along configured cluster connections
- Diversity between chord variations
- Suitability for the target musical style

Audition:

- Chord transitions within individual clusters
- Transitions along every configured connection
- Complete cyclic harmonic paths
- Alternative branching harmonic paths
- Reverse transitions, where configured
- Worst-scoring chord transitions

For the initial Sample Cat four-cluster cyclic
configuration, there are 256 possible four-chord
combinations when selecting one chord from each cluster.

For arbitrary branching graphs, the number of possible
harmonic paths and chord combinations depends on the
configured graph and chosen playback length.

Do not assume that every Session has exactly
256 possible harmonic progressions.

Mathematical improvement does not necessarily imply
perceptual or musical improvement.

Listening tests are essential.

---

## 36. Suggested Implementation Phases

### Phase 1 — Foundation

- Inspect the existing Chord Spec model.
- Inspect the existing 2 x 8 chord matrix.
- Implement candidate generation using existing capabilities.
- Implement configurable optimization dimensions.
- Implement harmonic cluster configuration.
- Implement arbitrary directed cluster connections.
- Implement cluster and connection validation.
- Implement all-to-all intra-cluster graph construction.
- Implement all-to-all inter-cluster graph construction.
- Implement basic voice movement scoring.
- Support unequal voice counts.
- Implement global coordinate descent.
- Implement basic optimization reporting.

### Phase 2 — Musical refinement

- Add common-tone scoring.
- Add soprano movement scoring.
- Add bass movement scoring.
- Add register and spacing scoring.
- Add individual voicing quality costs.
- Add multiple random restarts.
- Introduce optimization profiles.
- Add configurable cluster weights.
- Add configurable connection weights.
- Add configurable objective weights.
- Add normalization policies.

### Phase 3 — User experience

- Visual cluster assignment within the existing matrix.
- Cluster connection editing.
- Optional adjacency matrix interface.
- Optional cluster graph visualization.
- Cluster and connection configuration presets.
- Pad locking.
- Optimization settings.
- Before/after voicing comparison.
- Audition functionality.
- Apply and revert functionality.
- Configuration persistence.

### Phase 4 — Advanced optimization

- Simulated annealing.
- Worst-case transition optimization.
- Harmonic resolution scoring.
- Diversity optimization.
- Advanced voice assignment.
- Alternative optimization algorithms.
- Improved candidate pruning.
- Performance benchmarking.
- Extensive musical calibration.

Implementation phases may be adjusted after inspecting
the existing Mensch architecture.

---

## 37. Production Pipeline

    Existing Mensch Chord Specs
                |
                v
    Existing 2 x 8 chord matrix
                |
                v
    User-defined harmonic clusters
                |
                v
    User-defined cluster transition graph
                |
                v
    All-to-all intra-cluster chord edges
                +
    All-to-all chord edges for every
    enabled cluster connection
                |
                v
    Complete directed chord transition graph
                |
                v
    Valid Chord Spec candidate generation
                |
                v
    Existing chord-to-MIDI generation
                |
                v
    Hard constraint filtering
                |
                v
    Global voicing optimization
                |
                v
    Optimized Chord Specs
                |
                v
    Preview and musical evaluation
                |
                v
    Apply optimization result
                |
                v
    Mensch MIDI/MPE performance generation
                |
                v
    Osmose stereo audio rendering
                |
                v
    16-slice stereo WAV assembly
    in physical trig order 1–16
                |
                v
    Optional native Digitakt II preset generation
                |
                v
    Sample Cat Session

The WAV assembly process must follow physical trig
order, not cluster membership or cluster connection order.

The optimizer operates before performance generation
and audio rendering.

Native Digitakt II preset generation is a separate
production concern and is not required for the
voicing optimizer itself.

---

## 38. Product Philosophy

Sample Cat Sessions should not be collections of
unrelated chord samples.

Each Session should behave like a coherent harmonic
instrument that offers freedom for spontaneous
recombination.

The customer should not need to understand which
specific inversion or voicing produces the smoothest
transition.

The harmonic intelligence should already be embedded
in the rendered performances.

The three product pillars are:

1. Harmonic intelligence
2. Expressive performances
3. Immediate playability

The optimizer should maximize musical value per
sample and per megabyte of sampler RAM.

Every slice should earn its place by providing a
meaningful musical variation.

The optimizer should enhance the existing Mensch
harmonic architecture rather than introduce a
competing chord model.

The physical chord matrix should mirror the Digitakt II,
while the logical optimization architecture should
remain flexible and independent of hardware layout.

The Session designer defines the harmonic material
and intended harmonic relationships.

The optimizer finds a musically effective combination
of concrete chord voicings.

The customer receives an immediately playable collection
of expressive and mutually compatible chord performances.

Sample Cat:

Not simply sampled synthesizer sounds,
but sampled synthesizer performances.

---

## 39. Non-Negotiable Architectural Requirements

1. The existing Chord Spec model remains authoritative
   for all supported chord and voicing capabilities.

2. The optimizer must never generate unsupported
   Chord Spec configurations.

3. Harmonic identities and unrelated performance
   specifications must be preserved.

4. The existing physical 2 x 8 chord matrix must
   be preserved.

5. Harmonic cluster membership must be user-configurable.

6. Cluster connections must be user-configurable.

7. A cluster must support multiple incoming and
   outgoing connections.

8. Every distinct chord pair within a cluster must
   participate in intra-cluster optimization.

9. Every enabled cluster connection must expand into
   all possible directed source-to-destination chord
   transitions.

10. No additional inter-cluster transitions may be
    implicitly generated.

11. Loop closure must be represented by explicit
    cluster connections.

12. All participating chord voicings must be optimized
    jointly against the complete resulting graph.

13. Each participating pad must receive exactly one
    final optimized Chord Spec.

14. Configuration is data, not optimization logic.

15. Default configurations are editable initialization
    values.

16. Example configurations are illustrative, not
    restrictive.

17. Presets are optional convenience mechanisms.

18. Cluster membership is independent of physical
    pad positions.

19. Cluster connections are independent of cluster
    numbering.

20. Adding or removing cluster connections must not
    require changes to the optimizer implementation.

21. No Sample Cat-specific harmonic progression logic
    should exist within the generic Mensch optimizer.

22. Physical pad positions and WAV slice ordering
    must remain unchanged.

---

## 40. Executive Summary

The Mensch chord voicing optimizer is a generic,
data-driven global optimization engine.

The user defines:

- Chord identities
- Harmonic clusters
- Directed cluster connections
- Supported optimization dimensions
- Musical preferences
- Optimization weights
- Constraints

The optimizer:

- Generates valid candidate Chord Specs.
- Builds the complete chord transition graph.
- Evaluates individual voicing quality.
- Evaluates every intra-cluster transition.
- Evaluates every configured inter-cluster transition.
- Jointly selects the best discovered combination
  of concrete chord voicings.
- Returns optimized Chord Specs for preview and application.

The initial Sample Cat configuration is:

    16 chord pads
     4 harmonic clusters
     4 variations per cluster
     4 directed cluster connections

    48 intra-cluster chord transitions
    64 inter-cluster chord transitions
    ----------------------------------
    112 directed chord transitions

An extended user-defined configuration may contain:

    Cluster 1 -> Cluster 2
    Cluster 2 -> Cluster 3
    Cluster 3 -> Cluster 4
    Cluster 4 -> Cluster 1
    Cluster 3 -> Cluster 1

    48 intra-cluster chord transitions
    80 inter-cluster chord transitions
    ----------------------------------
    128 directed chord transitions

A fully interconnected configuration may contain:

    240 directed chord transitions

These are merely examples.

Neither cluster membership, cluster connections nor
the resulting edge count is cast in stone.

The optimization architecture must remain independent
of these specific configurations.

Its purpose is to make the entire collection of chord
variations work together as one coherent, expressive
and freely playable harmonic instrument.

The user defines the harmonic relationships.

The optimizer finds the voicings.

Sample Cat delivers the performances.