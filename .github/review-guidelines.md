# Review guidelines for *Architecture that compiles*

These are the maintainers' notes for reviewing a pull request here. The
repository is the source of a print-first book, typeset with Typst: a
narrative argument about service design, with Bynk as its worked answer. It is
not the online Bynk Book, and not a tutorial. Most pull requests change
chapters, snippets or the notes, so a change is judged as writing and as
evidence.

Skip what CI already enforces: the PDF builds at the pinned Typst, every
snippet project passes `bynk check` with the outcome `snippets/EXPECTATIONS.tsv`
gives it, `bynk fmt --check` (with `snippets/FORMAT-BASELINE` as a ratchet),
and the emit gate's `tsc --strict` (with `snippets/EMIT-BASELINE`). Read the
diff for what those gates can't see.

## The readers

The primary reader is an experienced TypeScript or backend developer who has
felt the gap between a service's intended architecture and its code, and who
need not have decided to adopt Bynk. Secondary readers are architects and
language designers. The book should persuade the first without losing the
second's trust. Say which reader a finding affects.

## What matters most

- **The working principles** (README, "Working principles"). Each chapter
  begins with the engineering problem and introduces Bynk as a response; code
  is evidence, not a disguised reference manual; compiler refusals appear
  where they reveal the design; costs and counterarguments sit alongside the
  benefits; one evolving system, not disconnected demonstrations; exact syntax
  stays in the online Book. Flag a passage that slips into a feature tour or a
  manual.
- **The chapter's argument.** Chapters follow the shape in
  `notes/chapter-template.md`: the question, the opening pressure, the
  conventional response, where information is lost, Bynk's response, the
  evidence, the cost and counterargument, and the closing turn. Flag a
  chapter whose cost section is thin or whose counterargument is a straw man.
- **Accuracy and fairness.** A claim about Bynk must hold at the pinned
  release (`BYNK_VERSION`, printed from `bynk-version` in `metadata.typ`), and
  quoted diagnostic codes must be exact. A claim about TypeScript, another
  language or a framework must be one an expert in it would accept. Flag
  sweeping claims ("never", "always", "no other language") that need
  qualifying, and anything that reads as marketing.
- **One system.** The examples are one `commerce` system; its names, shapes
  and the chapter that introduces each are in `notes/system-bible.md`. Flag a
  name, type or behaviour that contradicts the bible or an earlier chapter, or
  something used before it is introduced.
- **Listings are printed from the snippets.** Chapters typeset files under
  `snippets/` verbatim, and several slice them by hard-coded line ranges
  (`source-lines(path, start, end)`). A change to a snippet that shifts its
  lines must re-derive every range that slices it in the same pull request: a
  shifted range prints the wrong lines while the build still passes. Check
  this whenever a snippet changes.

## Prose and typesetting

- British English (`en-GB`), and sentence case for book, part, chapter and
  section titles.
- Dashes in prose are unspaced em dashes (`---` in the source); ranges use an
  unspaced en dash. Quoted compiler output keeps the compiler's own spacing.
- Chapter files describe meaning, not page geometry. A new visual component
  belongs in `template.typ`, and only when real content needs it.
- Explain a term where it first appears. Vary sentence length; a run of very
  short sentences reads as a lecture.
- `notes/` is editorial planning, not manuscript prose: hold it to accuracy,
  not to the book's style.

## Snippets and the pin

- A new listing presented as a complete program is a snippet project, with
  its expected outcome in `snippets/EXPECTATIONS.tsv` when it isn't a clean
  pass. A quoted refusal names the exact code the compiler gives.
- `BYNK_VERSION` and `bynk-version` in `metadata.typ` move together, through
  the canary's pull request, once the manuscript still describes the release.
  A hand-edited pin needs a reason, and the prose that names the old release
  moves with it.

## Severity here

- **Blocking:** a false claim about Bynk or another language, a quoted
  diagnostic or listing that doesn't match the snippet it comes from, a
  shifted `source-lines` range, or a contradiction of the system bible that a
  reader would trip on.
- **Should fix:** an overclaim, an unfair comparison, a missing cost or
  counterargument, a term used before it is explained, a passage that reads as
  a reference manual or as marketing, or a pin moved without its prose.
- **Nit:** wording, rhythm, typography and small style points. Keep these few.
