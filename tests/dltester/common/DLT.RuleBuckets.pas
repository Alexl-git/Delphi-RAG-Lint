unit DLT.RuleBuckets;

/// <summary>The closed list of rule categories.</summary>
/// <remarks>Read by DLT.T5cs1.RulesCliTest (categories the exe reports) and DLT.T5cs2.RuleCatalog (the linked catalog).</remarks>

interface

const
  { A CLOSED vocabulary on purpose: a rule arriving with an invented category is
    exactly what this assertion is for, so the list is extended deliberately and
    annotated, never widened to make a red test green.
    2026-08-12: +'review-markers', for review-marker-stale / review-marker-unused.
    2026-10-27: +'policy', 'modernize' (clippy-parity wave).
    They are meta-rules ABOUT the suppression mechanism rather than about the code
    under analysis -- emitted by the central dl:ok filter, not by any checker --
    which is a genuinely different kind of thing from every other bucket here.
    Filing them under 'other' would have passed this test while hiding that. }
  CanonicalBuckets: array[0..23] of string = (
    'bug-patterns','resource-lifetime','security','platform',
    'complexity','structure','naming','dead-code',
    'data-flow','firedac','project-wide','metrics','other','refactoring',
    'documentation', { ADF milestone: missing-doc + doc-drift live in this bucket }
    'review-markers',
    'policy', 'modernize', { clippy-parity wave 2026-10-27: disallowed-* and index-loop-to-for-in }
    'compat', { 2026-10-28 two-way modernize: the downgrade rules (COMPAT_CATEGORY), 1.38.1 }
    'concurrency', 'dependency-injection', 'field-repo', 'ui' { buckets added by the 1.6x rule waves; verified against rules --json 2026-12-03 },
    'visual' { Form Check (2.10): what a user sees on a form; dfm-text-cut and its neighbours });

implementation

end.
