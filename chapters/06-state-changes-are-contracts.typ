#import "../template.typ": code-listing, compiler-message, lead-in

#let source-lines(path, start, end) = {
  read(path).split("\n").slice(start, end).join("\n")
}

= State changes are contracts <state-changes-are-contracts>

The basket in Chapter 5 owns its state. Its key selects one logical instance,
its handlers are the only public route to its fields, and its writes commit
together. Those properties tell us where a change happens.

They do not tell us whether the change makes sense.

An order can own a `status` whose type contains `Draft`, `Placed`, and `Paid`.
Every one of those values is valid. Assigning `Placed` to an order that is
already `Paid` therefore passes an ordinary type check. So does removing the
last line from an order that has already been placed. Each field still contains
a member of its declared type; the contradiction exists between fields or
between moments.

This is the difficulty of stateful rules. Some facts concern one value. A
quantity must be positive. Some concern one snapshot. A placed order must
contain at least one line. Others concern a change over time. Once paid, an
order must not become unpaid.

The first kind fits a type. Some of the second kind fit a type too, once the
type is shaped to carry them. What remains of the second, and all of the third,
needs contracts over state.

== A state type is not a state machine <ix-06-a-state-type-is-not-a-state-machine>

#lead-in[
A TypeScript implementation can make the current status and expected outcomes
explicit:
]

#code-listing(
  [An exhaustive operation coexists with a type-correct escape hatch],
  read("../snippets/chapter-06/conventional.ts"),
  lang: "typescript",
)

`pay` handles every status. The exhaustive `switch` makes it difficult to add a
new status without revisiting payment. Its `UpdateResult` also separates an
expected rejection from a successful update.

Then `restoreStatus` accepts any `OrderStatus`. It may have been added for an
administrator, an import, or recovery from an earlier defect. Nothing in its
types prevents a paid order being restored to `Placed`. Nor does
`OrderState` prevent `{ status: "Paid", paymentRef: null }`.

We could remove the generic operation and make every constructor private. We
could encode `OrderState` as a discriminated union in which the `Paid` variant
always carries a non-null payment reference. Both are strong improvements.
The union can make the invalid snapshot unrepresentable.#footnote[
  “Make illegal states unrepresentable” is Yaron Minsky's phrase for the
  stronger tool this chapter recommends where it applies (“Effective ML
  Revisited”). Invariants checked on every commit are closer to Bertrand Meyer's
  class invariants in design by contract.
]

The Bynk order below takes that step for its payment reference. A union
still does not remember the previous snapshot. `Paid` and `Placed` can each
be valid values while the move from the first to the second is forbidden. That
rule lives in the operations, a reducer, a state-machine library, a database
constraint with history, or a convention around who may construct the next
value.

#quote(block: true)[
  A valid state does not imply a valid transition.
]

Calling a record with a status field a state machine is therefore premature. A
machine has a set of states, a starting state, and rules for the steps between
them.

== Make the lifecycle finite <ix-06-make-the-lifecycle-finite>

#lead-in[
The Bynk order begins by naming its finite vocabulary:
]

#code-listing(
  [The lifecycle, failures, and observable snapshot have distinct types],
  source-lines(
    "../snippets/chapter-06/declared/src/commerce/orders.bynk",
    0,
    26,
  ),
  lang: "bynk",
)

#lead-in[
`OrderStatus` is a sum. It says that the current lifecycle state is exactly one
of `Draft`, `Placed`, or `Paid`, and only the `Paid` variant carries a payment
reference. A paid order without one cannot be constructed, so no contract is
needed to forbid it. The agent gives the sum an explicit initial value, keeps
the order's lines in a map, and places two contracts beside its stored fields:
]

#code-listing(
  [The agent declares a snapshot invariant and a step invariant],
  source-lines(
    "../snippets/chapter-06/declared/src/commerce/orders.bynk",
    0,
    1,
  ) + "\n\n" + source-lines(
    "../snippets/chapter-06/declared/src/commerce/orders.bynk",
    27,
    38,
  ),
  lang: "bynk",
)

The starting state is `Draft`, so a fresh order has a real lifecycle state
rather than an invented null. There is no separate payment field waiting as
`None` for the day the order is paid: the reference arrives with the `Paid`
state that needs it.

The two predicates answer different questions.

`placed_has_lines` is an `invariant`. It looks at one proposed committed state.
Unless the order is still a draft, its map of lines must not be empty. That is a
relationship between two stored fields, a `Cell` and a collection, and no
choice of type for either field expresses it on its own.

`paid_is_terminal` is a `transition`. It sees `old`, the last committed state,
and `new`, the state about to be committed. If the old status was `Paid`, the
new status must also be `Paid`. In logical terms, `implies` means that the right
side is required whenever the left side is true; for an order that was not
paid, the predicate says nothing. It constrains the step, not either snapshot in
isolation.

Both predicates are pure, local to the agent, and boolean. They cannot consult
a capability or another agent. A contract that changed while being checked, or
depended on a remote answer, would not be a stable claim about this owner's
state.

== Handlers still make the decisions <ix-06-handlers-still-make-the-decisions>

#lead-in[
Contracts do not replace transition logic. The order's ordinary handlers still
decide what each request means in every current state:
]

#code-listing(
  [Exhaustive handlers accept or reject the expected business requests],
  source-lines(
    "../snippets/chapter-06/declared/src/commerce/orders.bynk",
    39,
    74,
  ),
  lang: "bynk",
)

`addLine` accepts only a draft. `place` accepts only a draft that has lines.
`pay` accepts only a placed order, and moves it to `Paid` with its reference in
one assignment. Every other case returns an `OrderError`.

These rejections are part of normal operation. A repeated payment request is
not evidence that the program has broken its own rules; `AlreadyPaid` is an
outcome a caller can inspect. Adding a fourth status would make both matches
non-exhaustive, forcing the author to decide what placement and payment mean in
that new state.

The contracts serve a different purpose. They protect the owner against every
handler, including one added later that forgets the established protocol. The
matches make the intended paths explicit. The invariant and transition keep a
new path from silently violating the promises made by the agent.

This division matters. If insufficient stock, an already-paid order, or an
expired offer were expressed as invariant violations, ordinary business
conditions would become internal faults. Expected refusals belong in `Result`.
An invariant violation means the implementation attempted to commit a state it
had promised could never exist.

== Two ways to be wrong <ix-06-two-ways-to-be-wrong>

#lead-in[
The compiler accepts the following maintenance handlers because their
assignments are well typed. For one of them it adds a warning:
]

#code-listing(
  [Each maintenance operation breaks a different state contract],
  source-lines(
    "../snippets/chapter-06/declared/src/commerce/orders.bynk",
    75,
    87,
  ),
  lang: "bynk",
)

Suppose a placed order is paid successfully. `reopenForReview` then proposes a
state with status `Placed` and the order's existing lines. The snapshot is
internally consistent: a placed order with lines satisfies `placed_has_lines`.
The step is illegal because the old status was `Paid`. `paid_is_terminal`
catches what the snapshot invariant cannot.

`removeLine` does the opposite. It leaves the status alone, so the
terminal-state transition is satisfied. But removing the only line of a placed
order proposes a snapshot in which a placed order has no lines, so
`placed_has_lines` fails.

#lead-in[
At runtime the two attempts report the contract that refused the commit:
]

#compiler-message[
InvariantViolation: Order.paid_is_terminal \
InvariantViolation: Order.placed_has_lines
]

Neither offending state is persisted. The paid order remains paid with its
payment reference intact, and the placed order keeps its line.

The two handlers do not get the same treatment before they run. For
`reopenForReview` the compiler warns at the assignment:

#compiler-message[
[bynk.transition.may_violate] Warning:
`reopenForReview()` can move `status` from `Paid` to `Placed`, which
`paid_is_terminal` refuses at commit
]

The warning points at the assignment, at the transition it can break, and at
the handler (`pay`) that puts the order into the state the transition protects.
It is a warning, and the note beneath it says as much: at run time the call
still faults with `InvariantViolation`, and the commit-time check is unchanged.
The compiler found this one because the break is visible in the source: a
transition with a literal `Paid` on the old side, and an assignment that leaves
`Paid` for another status. `removeLine` draws no warning. Whether removing a
line breaks `placed_has_lines` depends on the status and on how many lines
remain at the moment of the commit, and the compiler does not reason about
that.

A third kind of mistake has no handler here because it cannot be written. A
privacy cleanup that cleared the payment reference of a paid order would need
a reference to clear without leaving `Paid`, and this `OrderStatus` has none:
leaving `Paid` is the step the transition refuses. Putting the reference inside
the state that needs it removed that class of later mistake, and the contract
that would otherwise have had to guard against it.

These examples are intentionally obvious. Real violations tend to arrive
through less conspicuous changes: a cleanup that removes too much, a
recovery path that restores an old status, a second handler that updates only
one of two related fields, or a new variant whose meaning was not incorporated
into an existing rule. The value of the contract is that the later author does
not need to remember every earlier handler in order to preserve the owner's
declared promises.

== The commit is the checking point <ix-06-the-commit-is-the-checking-point>

Invariants and transitions are checked against the state a handler proposes to
commit, not after each assignment.

That timing allows a handler to replace the lines of a placed order by removing
the old line and then adding its replacement. Between those writes, its working
state would fail `placed_has_lines`. No other handler can observe that
intermediate value, and it is never offered as a committed snapshot. When the
handler returns, the complete proposed state satisfies the invariant and is
written atomically.

If a predicate fails, the state write is abandoned before persistence. As in
Chapter 5, that does not rewind unrelated effects the handler has already
performed. A message sent or another agent call completed earlier in the
handler still stands. The contract protects the local commit, not the whole
world.

A transition also needs a real previous commit. On an agent's first commit
there is no `old` snapshot, so step predicates are skipped. Snapshot invariants
still apply to that first state. This makes the starting-state declaration and
snapshot contracts responsible for genesis; transitions govern the history
that follows.

The runtime check is a deliberate trade. Bynk does not prove, from the source
alone, that a handler must violate an invariant. It does recognise the plainest
transition breaks and warns about them, but the invalid maintenance handlers
still compile. Enforcement happens wherever the commit runs, in production as
well as tests.

== The guarantee is weaker here, and worth admitting <ix-06-the-guarantee-is-weaker-here-and-worth-admitting>

This book's recurring claim is that Bynk moves architectural facts into the
program, where the compiler can refuse a contradiction before the code runs. The
state contract is the one place where that claim must be qualified.

An invariant or transition is not tested when the program is compiled. It is
tested when a handler tries to commit, wherever that commit happens to run. The
compiler may warn where it can see a handler leave a state that a transition
protects, as the previous section showed, but a warning is not a refusal. A
violation is not a compile error a reviewer meets in a diff; it is a runtime
fault in production. A caller that asks for the call's outcome as a value can
match on `Faulted`, but that says only that the handler faulted, not which rule
it broke, and nothing makes the caller ask. That is close to the situation
Chapter 3 objected to. There, a domain failure hidden in a thrown exception was
a promise the contract did not make. Here, an invariant breach surfaces as an
internal fault that the type system did not force any caller to anticipate.

The discomfort is real, and smoothing it over would be dishonest. So why does
the book still count this as progress?

Because the alternative in a conventional service is not a compile-time proof.
It is the same rule living in a reducer, a database trigger, a review comment,
or nobody's memory, upheld only by the discipline of whoever writes the next
handler. Placing it on the agent that owns the state changes three things even
without a static proof. The rule is written once, beside the state it governs,
instead of being repeated at every mutation site. It is enforced against every
handler, including the one added next year by someone who never read the
others. And when it fails, the report names the specific contract that refused
the commit, at the owner where the state lives, rather than appearing as corrupt
data discovered three systems downstream.

That is a weaker guarantee than an unrepresentable state or an exhaustive match,
and a stronger one than a convention. Where a rule can be encoded so that a bad
state cannot be constructed at all---the discriminated identities of Chapter 2,
the closed sums of Chapter 3---that remains the better tool, because it fails at
compile time and needs no runtime check. The invariant is for the rules that
genuinely resist that treatment: relationships between fields, and relationships
between one commit and the next. For those, a checked contract on the owner is
the most the current language can honestly offer, and more than most systems
keep anywhere at all.

The warning is a first step in that direction. Whether a future version could
prove more of these statically, and refuse rather than warn, is an open
question the language has not yet answered.

== When a transition names no step <ix-06-when-a-transition-names-no-step>

#lead-in[
The difference between a snapshot and a step also appears in the declaration
rules. Consider a `transition` that mentions only the current field name:
]

#code-listing(
  [This predicate describes one state, despite being labelled a transition],
  read("../snippets/chapter-06/misclassified/src/commerce/orders.bynk"),
  lang: "bynk",
)

#lead-in[
The predicate may be true, but it says nothing about a move. It mentions
neither `old` nor `new`, so Bynk rejects the classification:
]

#compiler-message[
[bynk.transition.no_step_reference] Error:
transition `has_known_status` references neither `old` nor `new`,
so it constrains a single state, not a step
]

The repair is to declare it as an `invariant`, or to express a genuine relation
between the previous and proposed states. The refusal prevents `transition`
from becoming a decorative synonym that obscures what kind of claim the author
intended.

Other declaration rules preserve the same character. A predicate must produce
`Bool`, must be pure, and must remain inside one agent. Names are unique because
the failing name appears in the runtime report. These checks do not establish
that the rule is wise, but they keep its subject and enforcement model
unambiguous.

== Contracts do not design the machine <ix-06-contracts-do-not-design-the-machine>

An invariant can be too weak. `status == status` is universally true and
protects nothing. A transition can prohibit one bad move while overlooking
five others. `paid_is_terminal` does not by itself say that `Draft` may move
only to `Placed`, or that payment must immediately follow placement. The
handlers still carry those choices.

Contracts can also be too strong. If an administrator genuinely needs a
controlled reopening process, declaring paid as terminal forbids the feature
at the state boundary. The team must either reject the feature, revise the
contract and its consequences, or model a richer state such as
`PaymentUnderReview`. The friction is useful only when the declaration reflects
a decision the system should preserve.

Nor can an agent-local predicate establish a global truth. “Every captured
payment has exactly one matching settlement” spans owners and often external
systems. Querying another agent during a commit check would introduce failure,
latency, and circularity into the local atomic boundary. Such a rule needs a
protocol, reconciliation, or monitoring rather than an invariant pretending
the distributed world is one snapshot.

The predicate language is therefore deliberately constrained. It is suited to
stable, local relationships over stored values and to relations between two
local commits. Broader temporal claims may need tests over histories, and
cross-owner claims need distributed coordination. Later chapters will return
to both.

== Reducers, unions, and state-machine libraries <ix-06-reducers-unions-and-state-machine-libraries>

A discriminated union can encode snapshot consistency more strongly than
the opening record. A reducer can accept only events and centralise legal
steps. A class can hide constructors and mutation. State-machine libraries can
generate transition tables and visualisations. Database checks and transactions
can enforce important properties at the final persistence boundary.

A disciplined combination of those techniques can be excellent. In some
systems a database constraint is the strongest possible home for a rule because
many applications write the same data. In others, making invalid states
unrepresentable in a union removes the need for a runtime invariant entirely.

What holds the reducer version together is that every change goes through the
reducer. A direct assignment to the record compiles just as well, and so does a
second reducer that forgets the rule.

Bynk provides a common source-level place for the rules that remain: the agent
that owns the state. Exhaustive matches, snapshot invariants, step invariants,
and the atomic commit boundary share one model. The cost is runtime checking,
restricted predicates, and a fault that never tells its caller which rule was
broken. An invariant breach is observable as an internal failure, not a typed
domain result.

The choice of mechanism is still the author's. Use a type when one value can carry the truth. Use a `Result` when a caller is expected
to encounter and handle a refusal. Use an invariant when every committed
snapshot must satisfy a local property. Use a transition when the legality lies
in the move from one snapshot to the next.

With those choices, the order can say where its state lives, what states mean,
which expected requests it rejects, and which histories it refuses to persist.

One question remains outside the machine.

The operation `pay` may be legal from `Placed`, and `reopenForReview` may be
illegal from `Paid`. Neither statement identifies who is permitted to request
the operation in the first place. The next boundary is not state but the caller
whose authority gives a call its meaning.
