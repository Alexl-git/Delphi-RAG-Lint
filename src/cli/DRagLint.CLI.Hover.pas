unit DRagLint.CLI.Hover;

// ---------------------------------------------------------------------------
// The hover verb (md / plain / json) and the hidden WCAG contrast self-test.
// Moved verbatim out of DRagLint.CLI (lane v1511 SPLIT, T07).
// ---------------------------------------------------------------------------

interface

uses
  DRagLint.CLI.Common;

/// <summary>drag-lint hover --qname Foo.Bar [--line N] [--db path] [--format md|plain|json]: the hover card of one symbol.</summary>
/// <param name="AArgs">--qname (required), --line (picks one overload by its declaration or implementation
/// line), --db, --format.</param>
/// <returns>0 when rendered; 1 when the qname is unknown or --line matches none of its declarations; 2 on a
/// usage error or a missing --db.</returns>
/// <remarks>
/// <para>GitHub #27: an overloaded qname without --line shows its first declaration and prints a stderr NOTE
/// naming the overload count and their lines. Pinned by DLTester DLT.T4as5.V166Gh27.</para>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.CLI.Common.ExplicitDbsExist, DRagLint.CLI.Common.OpenReadOnlyStore, DRagLint.CLI.Common.ReportNotFoundFor, DRagLint.CLI.Common.StaleDbRefusesRun, DRagLint.CLI.ConsumerDbs.ManifestNoteDbs, DRagLint.CLI.ConsumerDbs.ResolveConsumerDbs, DRagLint.CLI.Hover.PickHoverOverload, DRagLint.Core.Interfaces.ISymbolStore.DbPath, DRagLint.Core.Interfaces.ISymbolStore.FindSymbolsByQualifiedName, DRagLint.Core.Interfaces.ISymbolStore.GetSymbolDoc (+15 more)</para>
/// <para>Returns: 2; 1; 0</para>
/// <para>Complexity: 36 (cyclomatic, outer body), 159 lines (full implementation)</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.CLI.Common.ExplicitDbsExist"/>
/// <seealso cref="DRagLint.CLI.Common.OpenReadOnlyStore"/>
/// <seealso cref="DRagLint.CLI.Common.ReportNotFoundFor"/>
/// <seealso cref="DRagLint.CLI.Common.StaleDbRefusesRun"/>
/// <seealso cref="DRagLint.CLI.ConsumerDbs.ManifestNoteDbs"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoHover(const AArgs: TArgs): Integer;

/// <summary>Hidden self-test verb of the WCAG contrast unit: prints known-answer ratios (BLACK_ON_WHITE, SAME, DARKFAIL, FIXED) for the test script to assert; no --db, no fixture.</summary>
/// <returns>Always 0 (the script judges the printed values).</returns>
/// <remarks>
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RunCommand (DRagLint.CLI.pas)</para>
/// <para>Calls: DRagLint.Hover.Contrast.ContrastRatio, DRagLint.Hover.Contrast.EnsureReadable, System.SysUtils.Format/2, Writeln</para>
/// <para>Returns: 0</para>
/// <seealso cref="DRagLint.Hover.Contrast.ContrastRatio"/>
/// <seealso cref="DRagLint.Hover.Contrast.EnsureReadable"/>
/// <seealso cref="System.SysUtils.Format"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
function DoContrastSelfTest: Integer;

implementation

uses
  DRagLint.Core.Model, DRagLint.CLI.ConsumerDbs, Winapi.Windows, System.SysUtils, System.IOUtils,
  System.NetEncoding, System.DateUtils, System.Generics.Collections, FireDAC.Stan.Async, FireDAC.DApt,
  DRagLint.Core.Interfaces, Vcl.Graphics, DRagLint.Hover.Renderer, DRagLint.Hover.Contrast,
  DRagLint.Query.HoverModel, System.Diagnostics, System.RegularExpressions, DRagLint.Core.NameRegEx, DRagLint.Doc.Facts,
  DRagLint.Doc.FromBase;

// --- hover ------------------------------------------------------------------

// v0.16: drag-lint hover --qname <Foo.Bar> [--db <path>] [--format md|plain|json]
// Looks up the first symbol matching the qualified name, retrieves its doc
// comment from symbol_docs, and renders it in the requested format.

// RenderHover* functions are now in DRagLint.Hover.Renderer (shared with LSP).
// These local wrappers forward to the shared unit so existing callers
// (DoHover below) continue to compile without change.

function RenderHoverPlain(const ASym: TSymbol; const ADoc: TParsedDoc): string;
begin
  Result:= DRagLint.Hover.Renderer.RenderHoverPlain(ASym, ADoc);
end;

function RenderHoverMarkdown(const ASym: TSymbol; const ADoc: TParsedDoc): string;
begin
  Result:= DRagLint.Hover.Renderer.RenderHoverMarkdown(ASym, ADoc);
end;

function RenderHoverJson(const ASym: TSymbol; const ADoc: TParsedDoc): string;
begin
  Result:= DRagLint.Hover.Renderer.RenderHoverJson(ASym, ADoc);
end;

{ GitHub #27: an overloaded qname used to show its first overload with nothing said about the others.
  --line N keeps the declaration whose declaration or implementation line is N (False, with the
  declaration lines named, when none is); otherwise, with several left, Syms[0] is shown and a stderr NOTE
  names the count and the lines (stderr, so --format json stays one object). }
function PickHoverOverload(const AArgs: TArgs; var ASyms: TArray<TSymbol>): Boolean;
begin
  Result:= True;
  var Lines: string:= '';
  for var S: TSymbol in ASyms do
    Lines:= Lines + (if Lines = '' then '' else ', ') + IntToStr(S.StartLine);
  if AArgs.RefLine > 0 then
  begin
    var Kept: TArray<TSymbol>:= nil;
    for var S: TSymbol in ASyms do
      if (S.StartLine = AArgs.RefLine) or (S.ImplStartLine = AArgs.RefLine) then Kept:= Kept + [S];
    if Length(Kept) = 0 then
    begin
      ReportNotFoundFor(SameText(AArgs.Format, 'json'), System.SysUtils.Format(
        'hover: %s has no declaration or implementation on line %d; declared on line(s) %s',
        [AArgs.QName, AArgs.RefLine, Lines]));
      Exit(False);
    end;
    ASyms:= Kept;
  end;
  if Length(ASyms) > 1 then
    Writeln(ErrOutput, System.SysUtils.Format('NOTE: %s has %d overloads (declared on lines %s); showing line %d -- '
      + 'pick one with --line <declaration or implementation line>', [AArgs.QName, Length(ASyms), Lines, ASyms[0].StartLine]));
end; // function

function DoHover(const AArgs: TArgs): Integer;
var
  Store: ISymbolStore   ;
  Syms : TArray<TSymbol>;
  Doc  : TParsedDoc     ;
  Fmt  : string         ;
  Dbs  : TArray<string> ;
  Db   : string         ;
  UsedDb: string        ;
begin
  if not ExplicitDbsExist(AArgs, 'hover') then Exit(2);
  if AArgs.QName = '' then
  begin
    Writeln('Usage: drag-lint hover --qname <Foo.Bar> [--db <path>] ' + '[--format md|plain|json]');
    Exit(2);
  end;

  // v0.94.1 BUGFIX: hover must search ALL --db paths, not just one. The IDE (and
  // manifest resolution) pass several --db values -- e.g. a project index, a SQL
  // index, and a platform library index. The old code used AArgs.DbPath, which
  // the parser THEN set to the LAST --db, so hovering a symbol that lives in an
  // EARLIER db returned "No symbol matched" and the IDE silently fell back to the
  // plain string popup. Now: iterate every resolved db and use the FIRST one that
  // contains the qname (mirrors how query find-callers walks multiple dbs).
  // (ParseArgs now sets DbPath to the FIRST --db -- owner ruling 2026-08-25 --
  // which would have masked this particular symptom for the common ordering.
  // Walking every db is still the right answer: the qname may live in any of
  // them, and "not in the primary" is not "nowhere".)
  Dbs:= ResolveConsumerDbs(AArgs);
  if Length(Dbs) = 0 then
  begin
    Writeln('ERROR: no drag-lint index found. Pass --db <file.sqlite> or build the index first.');
    Exit(2);
  end;

  Store := nil;
  UsedDb:= '';
  SetLength(Syms, 0);
  for Db in Dbs do
  begin
    if not TFile.Exists(Db) then Continue;
    var RoOk: Boolean;
    { Read-only: a re-published property's type is stored by index (the
      prop-types stage), so hover never needs to write. }
    Store:= OpenReadOnlyStore(Db, RoOk);
    if not RoOk then
    begin
      if StaleDbRefusesRun(AArgs, 'hover', Db) then Exit(2);
      Continue; { manifest-resolved: stale DB reported, scan the rest }
    end;
    Syms:= Store.FindSymbolsByQualifiedName(AArgs.QName);
    if Length(Syms) > 0 then
    begin
      UsedDb:= Db;
      Break;
    end;
    Store:= nil; { release before trying the next db }
  end;
  if (Length(Syms) = 0) or (Store = nil) then
  begin
    ReportNotFoundFor(SameText(AArgs.Format, 'json'), System.SysUtils.Format('No symbol matched qname: %s', [AArgs.QName]));
    Exit(1);
  end;
  if not PickHoverOverload(AArgs, Syms) then Exit(1);

  Doc:= HoverDoc(Store, Syms[0].Id);
  { v0.43: no doc comment is no longer fatal -- the renderer still shows the
    qualified name + an IDE-style Parameters block parsed from the signature,
    which is exactly what the LSP hover does. }

  { v(hover bundle): the assembly -- mine the Result:=/Exit() returns with their
    source lines, resolve the unit file, build the model, attach the Phase-2
    facts -- MOVED to DRagLint.Query.HoverModel so the LSP's `draglint/hoverBundle`
    answers from the same code. It used to live here, which is why the IDE had
    to SPAWN this exe to get a model at all. }
  Fmt:= LowerCase(AArgs.Format);
  if Fmt = '' then Fmt:= 'plain';

  { Wave 149 LX (UP 149): the other --db stores are extra stores for the facts, so the card's
    'Used in:' names a use that lives only in another project's DB, as `document --db A --db B`
    writes it. Only for the formats that render facts; a platform library (library-*.sqlite) is
    never an extra (its name fan-out is the 2026-08-13 junk-facts channel, paid per hover). }
  var HovExtra: TArray<ISymbolStore>:= nil;
  if (Fmt = 'json') or (Fmt = 'md') then
    for var ExDb: string in Dbs do
    begin
      if SameText(ExDb, UsedDb) or (not TFile.Exists(ExDb)) or LowerCase(ExtractFileName(ExDb)).StartsWith('library-') then Continue;
      var ExOk: Boolean;
      var ExSt: ISymbolStore:= OpenReadOnlyStore(ExDb, ExOk);
      if ExOk and (ExSt <> nil) then HovExtra:= HovExtra + [ExSt];
    end;
  { 1.67 COND-DOC: every other index of the session -- libraries included, and the manifest's
    project DBs a --project run left out of the ANSWER -- is searched for another build of the
    hovered unit; each build's notes then show under its project label (owner design). }
  var NoteStores: TArray<ISymbolStore>:= nil;
  if (Fmt = 'json') or (Fmt = 'md') then
    for var NoteDb: string in Dbs + ManifestNoteDbs(AArgs) do
    begin
      if SameText(ExpandFileName(NoteDb), ExpandFileName(UsedDb)) or not TFile.Exists(NoteDb) then Continue;
      var Have: ISymbolStore:= nil;
      for var Ex: ISymbolStore in HovExtra + NoteStores do
        if SameText(ExpandFileName(Ex.DbPath), ExpandFileName(NoteDb)) then Have:= Ex;
      if Have <> nil then
      begin
        NoteStores:= NoteStores + [Have];
        Continue;
      end;
      var NoteOk: Boolean;
      var NoteSt: ISymbolStore:= OpenReadOnlyStore(NoteDb, NoteOk);
      if NoteOk and (NoteSt <> nil) then NoteStores:= NoteStores + [NoteSt];
    end;
  var AsmWatch: TStopwatch:= TStopwatch.StartNew;
  var Asm_ : THoverAssembly:= AssembleHover(Store, Syms[0], (Fmt = 'json') or (Fmt = 'md'), HovExtra, [], NoteStores);
  var AsmMs: Int64:= AsmWatch.ElapsedMilliseconds;
  var Rhs  : TArray<string>:= Asm_.ReturnRhs;
  var Model: THoverModel   := Asm_.Model    ;

  // v(ADP2 T9 + hover facts fix): thread the SAME Phase-2 analysis facts
  // `document` renders into BOTH the hover markdown AND the structured json --
  // via TDocFactsBuilder.Build (the identical facts assembly `document` uses)
  // and TDocRegions.FormatPhase2FactLines (the SHARED formatter every surface
  // calls), so hover-json / hover-md / the managed doc block can never show
  // different facts for the same symbol (the doc/hover consistency lock).
  // Previously ONLY the md path built these, so `hover --format json` -- which
  // is exactly what the IDE's colored popup consumes -- omitted facts entirely
  // (the user's "we were supposed to show more info; where is it?"). Computed
  // only for the two formats that render facts (plain skips the covered-by BFS).
  if (Fmt = 'json') or (Fmt = 'md') then
  begin
    if Fmt = 'json' then Write(DRagLint.Hover.Renderer.RenderHoverJson(Model, Asm_.FactLines))
    else
    begin
      { 150 LX2: the md card names the callers, as the doc block does (json stays the popup's model). }
      var MdFacts: TArray<string>:= Asm_.FactLines;
      { 1.67 COND-DOC: the divergence line stays first; the own build's callers follow it. }
      if (Asm_.CalledFromLine <> '') and (Model.ConditionalDivergence <> '') then
        Insert(Asm_.CalledFromLine, MdFacts, 1)
      else if Asm_.CalledFromLine <> '' then
        MdFacts:= [Asm_.CalledFromLine] + MdFacts;
      Write(DRagLint.Hover.Renderer.RenderHoverMarkdown(Syms[0], Doc, Rhs, MdFacts, Asm_.DeclaredType));
    end;
  end
  else
  begin
    Write(DRagLint.Hover.Renderer.RenderHoverPlain(Syms[0], Doc, Asm_.DeclaredType));
    for var ImplLine in Asm_.ImplLines do Writeln(ImplLine); { C22: plain skips FactLines, so the answering-methods line is printed here }
  end;
  { v152 HOVERCAP: DRAGLINT_PROFILE prints where the hover's time went -- the whole assembly, the check-init
    'Set by:' solve inside it, and the facts breakdown (its 'used-in directions' line printed only under
    lint doc-drift before, which hover never runs). stderr, so --format json stays one object.
    v152 HOVERCACHE: printed after the card, with 'total' = assembly + render, the span the hover cap covers. }
  if GetEnvironmentVariable('DRAGLINT_PROFILE') <> '' then
  begin
    { a symbol with no check-init writer list has an empty SetByJson: no match, and Groups[1] of a failed match raises }
    var SetByMatch: TMatch:= TRegEx.Match(Asm_.Model.SetByJson, '"ms":(\d+)');
    var SetByMs: string:= if SetByMatch.Success then SetByMatch.Groups[1].Value else '';
    Writeln(ErrOutput, System.SysUtils.Format('  HOVER PROFILE assemble %d ms | set-by (check-init) %s ms | total %d ms',
      [AsmMs, if SetByMs = '' then '--' else SetByMs, AsmWatch.ElapsedMilliseconds]));
    Writeln(ErrOutput, DocFactsBuildProfile);
  end;
  Result:= 0;
end; // function

// v0.95 Task 1: hidden self-test verb for the WCAG contrast unit (no --db,
// no fixture -- just known-answer ratios so the .ps1 can assert without an index).
function DoContrastSelfTest: Integer;
begin
  // Known-answer lines: NAME=<ratio to 2dp> and READABLE=<hex of EnsureReadable>.
  Writeln(Format('BLACK_ON_WHITE=%.2f', [ContrastRatio(clBlack, clWhite)]));      // 21.00  // dl:ok locale-sensitive-conversion@8c2d -- REVIEWED 2026-11-22 SLZ-S02: locale-sensitive-conversion human-facing console text; the user locale decimal separator is acceptable for display
  Writeln(Format('SAME=%.2f',           [ContrastRatio(clRed, clRed)]));          // 1.00  // dl:ok locale-sensitive-conversion@b698 -- REVIEWED 2026-11-22 SLZ-S02: locale-sensitive-conversion human-facing console text; the user locale decimal separator is acceptable for display
  // #0B57D0 keyword-blue on a dark (#1E1E1E) bg fails 4.5; EnsureReadable fixes it.
  Writeln(Format('DARKFAIL=%.2f',       [ContrastRatio($00D0570B, $001E1E1E)]));  // < 4.5  // dl:ok locale-sensitive-conversion@df4e -- REVIEWED 2026-11-22 SLZ-S02: locale-sensitive-conversion human-facing console text; the user locale decimal separator is acceptable for display; magic-literal $001E1E1E/$00D0570B used once here, its meaning is stated by the expression it sits in; a named constant is kept for repeated literals only (Q10 a)
  Writeln(Format('FIXED=%.2f',  // dl:ok locale-sensitive-conversion@5825 -- REVIEWED 2026-11-22 SLZ-S02: locale-sensitive-conversion human-facing console text; the user locale decimal separator is acceptable for display
    [ContrastRatio(EnsureReadable($00D0570B, $001E1E1E, 4.5), $001E1E1E)]));       // >= 4.5  // dl:ok magic-literal@3c50 -- REVIEWED 2026-11-22 SLZ-S02: magic-literal $001E1E1E/$00D0570B/4.5 used once here, its meaning is stated by the expression it sits in; a named constant is kept for repeated literals only (Q10 a)
  Result:= 0;
end;

end.
