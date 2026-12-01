unit DRagLint.FieldRepo.CaptionRule;

{ drag-lint 1.62 -- the OQ3 caption rule (owner ruling: the repository caption wins EXCEPT when it equals the field
  name and another source has a better one). A PURE unit (no I/O), used by Describe (FR3-CLI), import-fb and read-dfm
  apply (ORM3-FILL). Owned by lane ORM3-FILL; lane LOOKUP-SPEC wrote this scaffold (commit 1, contract
  docs\superpowers\specs\2026-12-01-contracts-162.md section 10.2). Not owner-may-reshape: FR3-CLI codes against it;
  a signature change is a REQUEST. }

interface

type
  /// <summary>Which source ChooseCaption took the caption from.</summary>
  TCaptionOrigin = (coNone, coRepository, coOther);

/// <summary>True when a caption tells a user nothing beyond the field name: empty, or equal to the field name
/// ignoring case.</summary>
/// <param name="pFieldName">The field (column) name.</param>
/// <param name="pCaption">The caption; compared TRIMMED and CASE-INSENSITIVE.</param>
/// <returns>True for '', blanks, or the field name in any case.</returns>
/// <remarks>Pure; thread-safe. ORM3-FILL may widen it (underscores vs spaces, a table prefix) with tests.</remarks>
function IsDefaultCaption(const pFieldName, pCaption: string): Boolean;

/// <summary>OQ3: the repository caption wins, EXCEPT when it is a default caption and pOther is not -- then pOther
/// wins.</summary>
/// <param name="pFieldName">The field (column) name.</param>
/// <param name="pRepoCaption">The repository's caption.</param>
/// <param name="pOther">The other source's caption (DFM DisplayLabel, TField.DisplayLabel, FIB$ caption).</param>
/// <param name="pOrigin">Which source the result came from.</param>
/// <returns>The caption to use. Scaffold: pRepoCaption with coRepository.</returns>
/// <remarks>Never asks. Pure; thread-safe.</remarks>
function ChooseCaption(const pFieldName, pRepoCaption, pOther: string; out pOrigin: TCaptionOrigin): string;

implementation

uses
  System.SysUtils;

function IsDefaultCaption(const pFieldName, pCaption: string): Boolean;
begin
  Result:= (Trim(pCaption) = '') or SameText(Trim(pCaption), Trim(pFieldName));
end;

function ChooseCaption(const pFieldName, pRepoCaption, pOther: string; out pOrigin: TCaptionOrigin): string;  // dl:ok unused-parameter@64d5 -- REVIEWED 2026-11-30 v162 scaffold (LOOKUP-SPEC commit 1): stub body; the owning lane's implementation uses the parameter
begin
  pOrigin:= coRepository;
  Result:= pRepoCaption;
end;

end.
