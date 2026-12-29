unit DRagLint.Refactor.DmSplitApply;

{ drag-lint 2.2 -- lane D08 (data modules track B): the APPLY engine of `datamodule split`, slice 1 = ONE part of the
  plan per run (PLAN-220-DATAMODULES section 2 "Apply", A2 / A6, owner defaults Q4-Q6).

  DmSplitApplyEdits re-makes the D04 plan from the index (DmSplitInputOf + DmSplitPlan), re-checks it against the
  files on disk and turns part N into one edit set; it writes nothing. The edit set is
    created  <NewUnit>.pas + <NewUnit>.dfm beside the module's unit: the part's components (D06 ExtractObject /
             InsertObjectText, every byte of the blocks kept), its field and method declarations (verbatim lines, the
             original visibility sections) and the bodies of its handlers and routines (the class name in the header
             changed; a name of a component or routine that stays becomes <Orig>.<name>);
    changed  the module's unit (declarations and bodies removed) and .dfm (the blocks taken out); every other unit
             and .dfm of the project that names a moved member through the module (`Orig.qryX` -> `New.qryX`, the
             new unit added to that uses clause; a binary .dfm is edited as text and written back binary); the .dpr
             (a uses entry with the IDE's form comment New: TDataModule, and `Application.CreateForm(TNew, New)` right after EACH of the original's,
             Q4: a start-up branch that creates the module again gets it too) and the .dproj (DCCReference with Form / FormType / DesignClass).
  Moved datasets keep pointing at the original module's connection (`Connection = Orig.conMain`, Q6), so the
  original must be created first -- the .dpr line order guarantees it.

  DmSplitApplyPreview renders the edit set as refactor-preview/1 (created files `created: true`, a binary .dfm
  `binary-dfm`); DmSplitApplyGated hands the same bytes to Refactor.CompileGate.ApplyGated (baseline build, all or
  nothing, after-build, byte- and mtime-exact rollback that deletes the created files). Preview = apply, byte for
  byte: both read the one edit set.

  Refusals (TDmSplitRefusal: code, subject, line, detail); any refusal = no edit set, nothing written:
    module-not-found, no-such-part, name-taken, project-file, not-auto-created (the module is not in the .dpr's
    auto-create list, so nothing would create the new one), the D04 plan's own refusals (not-a-datamodule,
    inherited-module, single-part, shared-handler, cross-part-code) re-made at apply time, stale-plan (a file the
    edits read differs from the index -- reindex -- or the caller's plan hash is not the plan of this index),
    dynamic-reference (a `with` naming the module, a cast to its class, FindComponent('<moved>'), a moved member
    reached through a variable of the module's class, a `with` or a second class-name use in moved code -- the plan
    cannot see what they reach), cross-part-code (code that stays names a moved member, or moved code calls a
    routine that stays and is not public), grouped-declaration (a moved declaration shares its line with another
    one), nested-component (a moved component's block sits in a block that stays), core-links-part (a component
    that stays names a moved one in the .dfm), local-shadow (moved code declares a local named like a component
    that stays), unit-private-reference (moved code names an implementation-section declaration of the module's
    unit), utf16-file (a file the split would read or change is UTF-16), and the D06 writer's own codes (inherited-object, binary-roundtrip, name-taken, ...).

  Limits of slice 1: conditional compilation is read as written (both branches); FindComponent with a computed
  name is not seen; a consumer keeps the original unit in its uses clause even when nothing of it is left. }

interface

uses
  DRagLint.Refactor.DmSplit, DRagLint.Refactor.CompileGate, DRagLint.Refactor.Preview;

const
  /// <summary>Refusal: the index knows no data module of that name.</summary>
  DMSPLIT_REFUSE_NOT_FOUND = 'module-not-found';
  /// <summary>Refusal: the plan has no part with that number.</summary>
  DMSPLIT_REFUSE_NO_SUCH_PART = 'no-such-part';
  /// <summary>Refusal: a file the edits read is not what the index read, or the caller's plan hash is not this plan.</summary>
  DMSPLIT_REFUSE_STALE_PLAN = 'stale-plan';
  /// <summary>Refusal: code reaches the module in a way the plan cannot follow (with, cast, FindComponent, variable).</summary>
  DMSPLIT_REFUSE_DYNAMIC_REFERENCE = 'dynamic-reference';
  /// <summary>Refusal: the new module, class or unit name exists already (a symbol or a file).</summary>
  DMSPLIT_REFUSE_NAME_TAKEN = 'name-taken';
  /// <summary>Refusal: the .dpr / .dproj is missing or has no place for the new unit.</summary>
  DMSPLIT_REFUSE_PROJECT_FILE = 'project-file';
  /// <summary>Refusal: the module is not auto-created in the .dpr, so nothing would create the new module.</summary>
  DMSPLIT_REFUSE_NOT_AUTO_CREATED = 'not-auto-created';
  /// <summary>Refusal: a moved declaration shares its line with a declaration that stays.</summary>
  DMSPLIT_REFUSE_GROUPED_DECL = 'grouped-declaration';
  /// <summary>Refusal: a moved component's .dfm block sits inside a block that stays.</summary>
  DMSPLIT_REFUSE_NESTED_COMPONENT = 'nested-component';
  /// <summary>Refusal: a component that stays names a moved component in the module's .dfm.</summary>
  DMSPLIT_REFUSE_CORE_LINKS_PART = 'core-links-part';
  /// <summary>Refusal: moved code declares a local or parameter named like a component or routine that stays.</summary>
  DMSPLIT_REFUSE_LOCAL_SHADOW = 'local-shadow';
  /// <summary>Refusal: moved code names a declaration of the module unit's implementation section.</summary>
  DMSPLIT_REFUSE_UNIT_PRIVATE = 'unit-private-reference';
  /// <summary>A file the split would read or change is UTF-16.</summary>
  DMSPLIT_REFUSE_UTF16 = 'utf16-file';

type
  /// <summary>What to split: one part of the plan of one module of one project index.</summary>
  TDmSplitApplyRequest = record
    /// <summary>The project's index (read-only).</summary>
    Db: string;
    /// <summary>The project's .dproj; its .dpr is the file of the same name beside it.</summary>
    Project: string;
    /// <summary>The module's root name (DmFat), as `datamodule split --plan` names it.</summary>
    Module: string;
    /// <summary>The part to move, 1-based, as the plan numbers it.</summary>
    Part: Integer;
    /// <summary>The plan's Jaccard threshold (DMSPLIT_DEFAULT_THRESHOLD).</summary>
    Threshold: Double;
    /// <summary>The new module's name; '' = the plan's &lt;Module&gt;Part&lt;N&gt; (Q5). Its class is T + the name.</summary>
    NewName: string;
    /// <summary>The hash DmSplitPlanHash gave for the plan the user reviewed; '' = not checked.</summary>
    PlanHash: string;
  end;

  /// <summary>The edits of one part: files changed, files created, or the refusals.</summary>
  /// <remarks>A value record made by DmSplitApplyEdits; Files and NewFiles are the exact bytes the preview shows and
  /// the gate writes. Empty Files / NewFiles when Refusals is not empty.</remarks>
  TDmSplitEditSet = record
    /// <summary>The plan re-made at apply time.</summary>
    Plan: TDmSplitPlan;
    /// <summary>The part moved (Index 0 when the request names none).</summary>
    Part: TDmSplitPart;
    /// <summary>The new module's root name, class and unit.</summary>
    NewModule: string;
    NewClass: string;
    NewUnit: string;
    /// <summary>Files the split changes (absolute paths, full new bytes).</summary>
    Files: TArray<TGateFile>;
    /// <summary>Files the split creates: the new .pas and .dfm.</summary>
    NewFiles: TArray<TGateFile>;
    /// <summary>Why nothing can be written; empty = the edit set may be applied.</summary>
    Refusals: TArray<TDmSplitRefusal>;
    /// <summary>True when there is no refusal.</summary>
    /// <returns>Length(Refusals) = 0.</returns>
    function Ok: Boolean;
    /// <summary>The refusals, one per line: `code: subject (line n) -- detail`.</summary>
    /// <returns>'' when Ok.</returns>
    function RefusalText: string;
  end;

/// <summary>A short, stable hash of a plan (its ToText): the caller shows it with the plan and passes it back with the
/// apply, so a plan that changed since it was reviewed refuses stale-plan.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>16 lower-case hex digits of the SHA-256 of the plan's text.</returns>
function DmSplitPlanHash(const pPlan: TDmSplitPlan): string;

/// <summary>The edit set of one part of a module's split plan (reads the index and the files, writes nothing).</summary>
/// <param name="pRequest">Module, part, index, project; see TDmSplitApplyRequest.</param>
/// <returns>The edit set, or its refusals (see the unit header for every code).</returns>
/// <remarks>An index that cannot be opened or queried raises from TChartsIndex (not caught here). Deterministic for the
/// same index and files. Text files keep their bytes outside the edits (one character
/// per byte); a binary .dfm goes through the RTL text form and back (D06 CreateAny / FileBytes).</remarks>
function DmSplitApplyEdits(const pRequest: TDmSplitApplyRequest): TDmSplitEditSet;

/// <summary>The edit set as a refactor-preview/1 document (writes nothing).</summary>
/// <param name="pEdits">From DmSplitApplyEdits.</param>
/// <param name="pApplyCmd">The command line that applies it (PreviewApplyCmd); shown to the user.</param>
/// <returns>The preview: created files first, then the changed ones; refused (files [], exit 2) when pEdits is not Ok.</returns>
function DmSplitApplyPreview(const pEdits: TDmSplitEditSet; const pApplyCmd: string): TRefactorPreview;

/// <summary>Writes the edit set through the compile gate.</summary>
/// <param name="pEdits">From DmSplitApplyEdits.</param>
/// <param name="pGate">Project, platform, log folder, AlsoProjects, backups of the run; Files / NewFiles are replaced
/// by the edit set's, an empty Verb / Header gets the split's.</param>
/// <returns>ApplyGated's outcome; when pEdits is not Ok: not applied, Refusal = the first refusal's code, Detail =
/// RefusalText, nothing built or written.</returns>
/// <remarks>All or nothing: a build that fails after the write rolls every changed file back byte- and mtime-exact
/// and deletes the created files.</remarks>
function DmSplitApplyGated(const pEdits: TDmSplitEditSet; const pGate: TGateRequest): TGateOutcome;

implementation

uses
  System.SysUtils,
  DRagLint.Core.Encoding, { TSourceFile }
  System.Classes, System.IOUtils, System.Hash, System.Math, System.DateUtils, System.StrUtils, System.RegularExpressions, DRagLint.Core.DelphiName,
  System.Generics.Collections, System.Generics.Defaults,
  DRagLint.Charts.Index, DRagLint.Charts.DataModule, DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.RedundantCast, DRagLint.Refactor.ExtractInterface.Units;

const
  CRLF = #13#10;
  PART_HASH_LEN = 16;
  DESIGN_CLASS = 'TDataModule';
  VERB_NAME = 'datamodule split --apply';
  ROOT_INDEX = 0;
  NO_LINE = 0;
  UTF16_DETAIL = 'the file is UTF-16; the split reads ANSI and UTF-8 files: save it as UTF-8 first';
  { the character TMaskedSource puts in place of a string literal's characters }
  MASK_STRING = #1;

type
  { a TDfmDocument whose text may be edited at byte offsets (TDfmwBuffer.Edit is strict protected) }
  TSplitDfm = class(TDfmDocument)
  private
    function TextNow: string;
  public
    procedure Replace(pPos, pLen: Integer; const pText: string);
  end;

  { one text edit at a 1-based offset of a one-char-per-byte string }
  TOffsetEdit = record
    Pos: Integer;
    Len: Integer;
    Text: string;
  end;

  { a member of the module class, from the index }
  TClassMember = record
    Kind: string;
    Name: string;
    StartLine: Integer;
    EndLine: Integer;
    ImplStart: Integer;
    ImplEnd: Integer;
    Visibility: string;
  end;

  { the work of one DmSplitApplyEdits call }
  TSplitBuilder = class  // dl:ok high-response@515b -- REVIEWED 2026-12-21 one builder per apply run, its steps are its methods (plan, names, members, stale, units, dfms, unit, dfm, project); splitting it would only pass its state around; REVIEWED 2026-12-21 leaf builder: it depends on the units it drives and nothing depends on it, by design
  strict private
    FReq: TDmSplitApplyRequest;
    FIndex: TChartsIndex;
    FOut: TDmSplitEditSet;
    FOrigVar, FOrigClass, FOrigUnit, FUnitPath, FDfmPath: string;
    FUnitFileId: Integer;
    FMoved, FStayComps, FStayRoutines, FPublicStay, FUnitPrivate, FUnitPublic: TDictionary<string, Boolean>;
    FMembers: TArray<TClassMember>;
    FClassStart, FClassEnd: Integer;
    FHashes: TDictionary<string, string>;
    FPaths: TArray<string>;  // every file of the index, as it spells the path, sorted
    FMtimes: TDictionary<string, Int64>;
    FTexts: TDictionary<string, string>;   // path -> new text (one char per byte); original = disk
    FOrder: TList<string>;
    FBinary: TDictionary<string, Boolean>;
    FNewUnitPath, FNewDfmPath: string;
    procedure Refuse(const pCode, pSubject: string; pLine: Integer; const pDetail: string);
    function Refused: Boolean;
    function SameAsIndexed(const pPath: string; const pBytes: TBytes): Boolean;
    procedure SetText(const pPath, pText: string);
    function NamesModuleInUtf16(const pPath: string): Boolean;
    function CurrentText(const pPath: string): string;
    function LoadPlan: Boolean;
    procedure LoadNames;
    procedure LoadMembers;
    procedure CheckStale;
    procedure CheckNames;
    procedure ScanProjectUnits;
    procedure ScanProjectDfms;
    procedure SplitUnit;
    procedure SplitDfm;
    procedure RegisterInProject;
    function MovedCode(const pText: string; pFrom, pTo: Integer; out pNeedsOrig: Boolean): string;
  public
    constructor Create(const pReq: TDmSplitApplyRequest);
    destructor Destroy; override;
    function Run: TDmSplitEditSet;
  end;

{ ---- small helpers ---- }

function BytesText(const pBytes: TBytes): string;
begin
  SetLength(Result, Length(pBytes));
  for var I: Integer:= 0 to High(pBytes) do
    Result[I + 1]:= Char(pBytes[I]);
end;

function TextBytes(const pText: string): TBytes;
begin
  SetLength(Result, Length(pText));
  for var I: Integer:= 1 to Length(pText) do
    Result[I - 1]:= Lo(Ord(pText[I]));
end;

function Sha256Hex(const pBytes: TBytes): string;
begin
  var H: THashSHA2:= THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  H.Update(pBytes);
  Result:= LowerCase(H.HashAsString);
end;

function EolOf(const pText: string): string;
begin
  Result:= if pText.Contains(CRLF) then CRLF else #10;
end;

function SetOf(const pNames: TArray<string>): TDictionary<string, Boolean>;
begin
  Result:= TDictionary<string, Boolean>.Create;
  for var N: string in pNames do
    Result.AddOrSetValue(UpperCase(N), True);
end;

function Has(pSet: TDictionary<string, Boolean>; const pName: string): Boolean;
begin
  Result:= pSet.ContainsKey(UpperCase(pName));
end;

{ pText with the edits applied (1-based offsets, no overlaps) }
function ApplyEdits(const pText: string; pEdits: TList<TOffsetEdit>): string;
begin
  pEdits.Sort(TComparer<TOffsetEdit>.Construct(
    function(const pLeft, pRight: TOffsetEdit): Integer
    begin
      Result:= pRight.Pos - pLeft.Pos;
    end));
  Result:= pText;
  for var E: TOffsetEdit in pEdits do
    Result:= Copy(Result, 1, E.Pos - 1) + E.Text + Copy(Result, E.Pos + E.Len, MaxInt);
end;

function OffsetEdit(pPos, pLen: Integer; const pText: string): TOffsetEdit;
begin
  Result.Pos:= pPos;
  Result.Len:= pLen;
  Result.Text:= pText;
end;

{ the previous non-blank character of the masked text before pPos (1-based), #0 at the start }
function PrevChar(const pMasked: string; pPos: Integer): Char;
begin
  var I: Integer:= pPos - 1;
  while (I >= 1) and CharInSet(pMasked[I], [' ', #9, #13, #10]) do Dec(I);
  Result:= if I >= 1 then pMasked[I] else #0;
end;

function NextChar(const pMasked: string; pPos: Integer): Char;
begin
  var I: Integer:= pPos;
  while (I <= Length(pMasked)) and CharInSet(pMasked[I], [' ', #9, #13, #10]) do Inc(I);
  Result:= if I <= Length(pMasked) then pMasked[I] else #0;
end;

{ the identifier that ends right before the '.' preceding pPos ('' when none) }
function QualifierBefore(const pMasked: string; pPos: Integer): string;
begin
  Result:= '';
  var I: Integer:= pPos - 1;
  while (I >= 1) and CharInSet(pMasked[I], [' ', #9, #13, #10]) do Dec(I);
  if (I < 1) or (pMasked[I] <> '.') then Exit;
  Dec(I);
  while (I >= 1) and CharInSet(pMasked[I], [' ', #9, #13, #10]) do Dec(I);
  var Stop: Integer:= I;
  while (I >= 1) and IsNameChar(pMasked[I]) do Dec(I);
  Result:= Copy(pMasked, I + 1, Stop - I);
end;

function LineOfText(const pText: string; pPos: Integer): Integer;
begin
  Result:= 1;
  for var I: Integer:= 1 to Min(pPos - 1, Length(pText)) do
    if pText[I] = #10 then Inc(Result);
end;


{ the first line of the // comment lines right above pLine (pLine when none): they move with it }
function CommentTop(const pLines: TArray<string>; pLine: Integer): Integer;
begin
  Result:= pLine;
  while (Result > 1) and StartsStr('//', Trim(pLines[Result - 2])) do Dec(Result);
end;

{ ---- TSplitDfm ---- }

function TSplitDfm.TextNow: string;
begin
  Result:= BytesText(Bytes);
end;

procedure TSplitDfm.Replace(pPos, pLen: Integer; const pText: string);
begin
  Edit(pPos, pLen, pText);
end;

{ ---- TDmSplitEditSet ---- }

function TDmSplitEditSet.Ok: Boolean;
begin
  Result:= Length(Refusals) = 0;
end;

function TDmSplitEditSet.RefusalText: string;
begin
  var L: TArray<string>;
  SetLength(L, Length(Refusals));
  for var I: Integer:= 0 to High(Refusals) do
    L[I]:= Refusals[I].Code + ': ' + Refusals[I].Subject + (if Refusals[I].Line > 0 then ' (line ' + IntToStr(Refusals[I].Line) +
      ')' else '') + (if Refusals[I].Detail <> '' then ' -- ' + Refusals[I].Detail else '');
  Result:= string.Join(#10, L);
end;

{ ---- TSplitBuilder ---- }

constructor TSplitBuilder.Create(const pReq: TDmSplitApplyRequest);
begin
  inherited Create;
  FReq:= pReq;
  FHashes:= TDictionary<string, string>.Create;
  FMtimes:= TDictionary<string, Int64>.Create;
  FTexts:= TDictionary<string, string>.Create;
  FOrder:= TList<string>.Create;
  FBinary:= TDictionary<string, Boolean>.Create;
end;

destructor TSplitBuilder.Destroy;
begin
  FMoved.Free;
  FStayComps.Free;
  FStayRoutines.Free;
  FPublicStay.Free;
  FUnitPrivate.Free;
  FUnitPublic.Free;
  FBinary.Free;
  FOrder.Free;
  FTexts.Free;
  FHashes.Free;
  FMtimes.Free;
  FIndex.Free;
  inherited;
end;

procedure TSplitBuilder.Refuse(const pCode, pSubject: string; pLine: Integer; const pDetail: string);
begin
  var R: TDmSplitRefusal:= Default(TDmSplitRefusal);
  R.Code:= pCode;
  R.Subject:= pSubject;
  R.Line:= pLine;
  R.Detail:= pDetail;
  FOut.Refusals:= FOut.Refusals + [R];
end;

function TSplitBuilder.Refused: Boolean;
begin
  Result:= Length(FOut.Refusals) > 0;
end;

{ True when pBytes are the file the index read: its sha256, or -- for a binary .dfm, whose files.sha256 is not the hash
  of its bytes (index gap logged 2026-12-21 D08) -- its modification time. A file the index does not know is True. }
{ a binary .dfm: a resource ($FF) or a bare filer stream (TPF0) }
function IsBinaryDfm(const pBytes: TBytes): Boolean;
const
  RES_MARK = $FF;
  FILER_SIG = 'TPF';
begin
  if Length(pBytes) = 0 then Exit(False);
  Result:= (pBytes[0] = RES_MARK) or ((Length(pBytes) > Length(FILER_SIG)) and
    (TEncoding.ASCII.GetString(pBytes, 0, Length(FILER_SIG)) = FILER_SIG));
end;

{ the split works on the bytes of a file, one character per byte: that reads ANSI and UTF-8, not UTF-16 }
function IsUtf16(const pBytes: TBytes): Boolean;
begin
  var Bom: Integer;
  var Enc: TEncoding:= TSourceFile.EncodingOf(pBytes, Bom);
  Result:= (Enc = TEncoding.Unicode) or (Enc = TEncoding.BigEndianUnicode);
end;

function TSplitBuilder.NamesModuleInUtf16(const pPath: string): Boolean;
begin
  var Raw: TBytes:= TSourceFile.ReadAllBytes(pPath);
  Result:= IsUtf16(Raw) and TNameRegEx.IsMatch(TSourceFile.DecodeText(Raw), '\b(' + FOrigVar + '|' + FOrigClass + ')\b', [roIgnoreCase]);
end;

function TSplitBuilder.SameAsIndexed(const pPath: string; const pBytes: TBytes): Boolean;
begin
  var H: string;
  if not FHashes.TryGetValue(LowerCase(pPath), H) then Exit(True);
  { a unit's row is hashed over its ANSI view (TIndexer), a form's over its bytes; they differ behind a character above 7-bit }
  if (H = Sha256Hex(pBytes)) or SameText(H, THashSHA2.GetHashString(TEncoding.ANSI.GetString(pBytes))) then Exit(True);
  Result:= IsBinaryDfm(pBytes) and (FMtimes[LowerCase(pPath)] = DateTimeToUnix(TFile.GetLastWriteTimeUtc(pPath), True));
end;

{ a file's bytes, one character per byte }
function ReadText(const pPath: string): string;
begin
  Result:= BytesText(TSourceFile.ReadAllBytes(pPath));
end;

function TSplitBuilder.CurrentText(const pPath: string): string;
begin
  if not FTexts.TryGetValue(LowerCase(pPath), Result) then Result:= ReadText(pPath);
end;

procedure TSplitBuilder.SetText(const pPath, pText: string);
begin
  var Key: string:= LowerCase(pPath);
  if not FTexts.ContainsKey(Key) then FOrder.Add(pPath);
  FTexts.AddOrSetValue(Key, pText);
end;

{ the plan of this index, the part, the names of the run }
function TSplitBuilder.LoadPlan: Boolean;
begin
  Result:= False;
  var Model: TDataModuleModel:= TDataModuleModel.Create(FIndex);
  try
    var Report: TDataModuleReport:= Model.Find(FReq.Module);
    if not Assigned(Report) then
    begin
      Refuse(DMSPLIT_REFUSE_NOT_FOUND, FReq.Module, NO_LINE, 'the index has no data module of that name');
      Exit;
    end;
    try
      FOut.Plan:= DmSplitPlan(DmSplitInputOf(FIndex, Report), FReq.Threshold);
      FUnitFileId:= Report.UnitFileId;
      FUnitPath:= Report.UnitPath;
      FDfmPath:= Report.Dfm.Path;
    finally
      Report.Free;
    end;
  finally
    Model.Free;
  end;
  for var R: TDmSplitRefusal in FOut.Plan.Refusals do
    FOut.Refusals:= FOut.Refusals + [R];
  if Refused then Exit;
  if (FReq.Part < 1) or (FReq.Part > Length(FOut.Plan.Parts)) then
  begin
    Refuse(DMSPLIT_REFUSE_NO_SUCH_PART, FReq.Module, NO_LINE, Format('part %d of %d', [FReq.Part, Length(FOut.Plan.Parts)]));
    Exit;
  end;
  if (FReq.PlanHash <> '') and not SameText(FReq.PlanHash, DmSplitPlanHash(FOut.Plan)) then
  begin
    Refuse(DMSPLIT_REFUSE_STALE_PLAN, FReq.Module, NO_LINE, 'the plan of this index is ' + DmSplitPlanHash(FOut.Plan) +
      ', the reviewed one ' + FReq.PlanHash);
    Exit;
  end;
  FOut.Part:= FOut.Plan.Parts[FReq.Part - 1];
  FOrigVar:= FOut.Plan.Module;
  FOrigClass:= FOut.Plan.ModuleClass;
  FOrigUnit:= TPath.GetFileNameWithoutExtension(FUnitPath);
  FOut.NewModule:= if FReq.NewName <> '' then FReq.NewName else FOut.Part.Name;
  FOut.NewClass:= 'T' + FOut.NewModule;
  var At: Integer:= Pos(UpperCase(FOrigVar), UpperCase(FOrigUnit));
  FOut.NewUnit:= if At > 0 then Copy(FOrigUnit, 1, At - 1) + FOut.NewModule + Copy(FOrigUnit, At + Length(FOrigVar), MaxInt)
    else 'u' + FOut.NewModule;
  FNewUnitPath:= TPath.Combine(ExtractFilePath(FUnitPath), FOut.NewUnit + '.pas');
  FNewDfmPath:= ChangeFileExt(FNewUnitPath, '.dfm');
  Result:= True;
end;

{ moved / staying name sets }
procedure TSplitBuilder.LoadNames;
begin
  FMoved:= SetOf(FOut.Part.Components + FOut.Part.Handlers + FOut.Part.Routines);
  var Stay: TArray<string>:= FOut.Plan.Core;
  for var P: TDmSplitPart in FOut.Plan.Parts do
    if P.Index <> FOut.Part.Index then Stay:= Stay + P.Components;
  FStayComps:= SetOf(Stay);
  FStayRoutines:= TDictionary<string, Boolean>.Create;
  FPublicStay:= TDictionary<string, Boolean>.Create;
  FUnitPrivate:= TDictionary<string, Boolean>.Create;
  FUnitPublic:= TDictionary<string, Boolean>.Create;
end;

{ the module class's members (fields, methods) with lines and visibility; the unit's top-level names }
procedure TSplitBuilder.LoadMembers;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT id, start_line AS a, end_line AS b FROM symbols WHERE file_id = ' +
    IntToStr(FUnitFileId) + ' AND kind = ''class'' AND UPPER(name) = ''' + TChartsIndex.SqlText(UpperCase(FOrigClass)) + '''');
  var ClassId: Integer:= 0;
  try
    for var R: TIndexRow in Rows do
    begin
      ClassId:= R.I('id');
      FClassStart:= R.I('a');
      FClassEnd:= R.I('b');
    end;
  finally
    Rows.Free;
  end;
  if ClassId = 0 then
  begin
    Refuse(DMSPLIT_REFUSE_NOT_FOUND, FOrigClass, NO_LINE, 'the index has no declaration of the class in ' + FUnitPath);
    Exit;
  end;
  Rows:= FIndex.Query('SELECT kind AS k, name AS n, start_line AS a, end_line AS b, COALESCE(impl_start_line, 0) AS c, ' +
    'COALESCE(impl_end_line, 0) AS d FROM symbols WHERE parent_id = ' + IntToStr(ClassId) +
    ' AND kind IN (''field'', ''method'', ''property'', ''constructor'', ''destructor'') ORDER BY start_line');
  try
    for var R: TIndexRow in Rows do
    begin
      var M: TClassMember:= Default(TClassMember);
      M.Kind:= R.S('k');
      M.Name:= R.S('n');
      M.StartLine:= R.I('a');
      M.EndLine:= R.I('b');
      M.ImplStart:= R.I('c');
      M.ImplEnd:= R.I('d');
      FMembers:= FMembers + [M];
    end;
  finally
    Rows.Free;
  end;
  { visibility of each member: the last visibility word above it in the class ('' = the default, published) }
  var Src: TMaskedSource:= TMaskedSource.CreateFromText(ReadText(FUnitPath));
  try
    var Vis: string:= '';
    var K: Integer:= 0;
    var RxVis: TNameRegEx:= TNameRegEx.Create('^((strict\s+)?(private|protected|public|published))\b', [roIgnoreCase]);
    for var Line: Integer:= FClassStart + 1 to FClassEnd do
    begin
      if Line > High(Src.Starts) then Break;
      var T: string:= Trim(Copy(Src.Masked, Src.Starts[Line], Src.LineEnd(Line) - Src.Starts[Line]));
      var M: TMatch:= RxVis.Match(T);
      if M.Success then Vis:= LowerCase(M.Groups[1].Value);
      while (K <= High(FMembers)) and (FMembers[K].StartLine <= Line) do
      begin
        if FMembers[K].StartLine = Line then FMembers[K].Visibility:= Vis;
        Inc(K);
      end;
    end;
  finally
    Src.Free;
  end;
  for var M: TClassMember in FMembers do
    if (M.Kind <> 'field') and not Has(FMoved, M.Name) then
    begin
      FStayRoutines.AddOrSetValue(UpperCase(M.Name), True);
      if MatchText(M.Visibility, ['', 'public', 'published']) then FPublicStay.AddOrSetValue(UpperCase(M.Name), True);
    end;
  { top-level declarations of the unit: the implementation's are out of reach of the new unit }
  Rows:= FIndex.Query('SELECT s.name AS n, s.section AS sec FROM symbols s JOIN symbols u ON u.id = s.parent_id ' +
    'WHERE s.file_id = ' + IntToStr(FUnitFileId) + ' AND u.kind = ''unit''');
  try
    for var R: TIndexRow in Rows do
      if SameText(R.S('sec'), 'implementation') then FUnitPrivate.AddOrSetValue(UpperCase(R.S('n')), True)
      else FUnitPublic.AddOrSetValue(UpperCase(R.S('n')), True);
  finally
    Rows.Free;
  end;
end;

{ every project file the index read: path -> sha256 }
procedure TSplitBuilder.CheckStale;
begin
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT path AS p, sha256 AS h, mtime_unix AS m FROM files ORDER BY path');
  try
    for var R: TIndexRow in Rows do
    begin
      FHashes.AddOrSetValue(LowerCase(R.S('p')), LowerCase(R.S('h')));
      FPaths:= FPaths + [R.S('p')];
      FMtimes.AddOrSetValue(LowerCase(R.S('p')), R.I('m'));
    end;
  finally
    Rows.Free;
  end;
  for var P: string in [FUnitPath, FDfmPath] do
  begin
    if not TFile.Exists(P) then Refuse(DMSPLIT_REFUSE_STALE_PLAN, P, NO_LINE, 'the file is gone since the index was made')
    else if IsUtf16(TSourceFile.ReadAllBytes(P)) then Refuse(DMSPLIT_REFUSE_UTF16, P, NO_LINE, UTF16_DETAIL)
    else if not SameAsIndexed(P, TSourceFile.ReadAllBytes(P)) then
      Refuse(DMSPLIT_REFUSE_STALE_PLAN, P, NO_LINE, 'the file changed since the index was made: reindex, then plan again');
  end;
end;

procedure TSplitBuilder.CheckNames;
begin
  var Fault: string:= DelphiNameFault(FOut.NewModule);
  if Fault <> '' then
  begin
    Refuse(DMSPLIT_REFUSE_NAME_TAKEN, FOut.NewModule, NO_LINE, Fault);
    Exit;
  end;
  for var P: string in [FNewUnitPath, FNewDfmPath] do
    if TFile.Exists(P) then Refuse(DMSPLIT_REFUSE_NAME_TAKEN, P, NO_LINE, 'the file exists');
  var Rows: TObjectList<TIndexRow>:= FIndex.Query('SELECT DISTINCT name AS n FROM symbols WHERE kind IN (''unit'', ' +
    '''class'', ''var'', ''type'', ''record'', ''interface'') AND UPPER(name) IN (' +
    TChartsIndex.SqlInList([UpperCase(FOut.NewModule), UpperCase(FOut.NewClass), UpperCase(FOut.NewUnit)]) + ')');
  try
    for var R: TIndexRow in Rows do
      Refuse(DMSPLIT_REFUSE_NAME_TAKEN, R.S('n'), NO_LINE, 'the project declares it already; pick another name');
  finally
    Rows.Free;
  end;
end;

{ every other unit of the project: refusals for what the plan cannot see; Orig.member -> New.member + uses }
procedure TSplitBuilder.ScanProjectUnits;
begin
  var RxWith: TNameRegEx:= TNameRegEx.Create('\bwith\b(.*?)\bdo\b', [roIgnoreCase, roSingleLine]);
  var RxNamesOrig: TNameRegEx:= TNameRegEx.Create('\b(' + FOrigVar + '|' + FOrigClass + ')\b', [roIgnoreCase]);
  var RxCast: TNameRegEx:= TNameRegEx.Create('\b' + FOrigClass + '\s*\(|\bas\s+' + FOrigClass + '\b', [roIgnoreCase]);
  var RxFind: TNameRegEx:= TNameRegEx.Create('\bFindComponent\s*\(\s*', [roIgnoreCase]);
  var RxLit: TNameRegEx:= TNameRegEx.Create('^''([^'']*)''');
  var RxDot: TNameRegEx:= TNameRegEx.Create('\b(\w+)\s*\.\s*(\w+)\b');
  var RxMember: TNameRegEx:= TNameRegEx.Create('\b' + FOrigVar + '\s*\.\s*(\w+)\b', [roIgnoreCase]);
  var RxUses: TNameRegEx:= TNameRegEx.Create('\buses\b([^;]*);', [roIgnoreCase]);
  var RxEntry: TNameRegEx:= TNameRegEx.Create('(?<![\w.])' + FOrigUnit + '\b(\s+in\s+' + MASK_STRING + '+)?', [roIgnoreCase]);
  for var Path: string in FPaths do
  begin
    { 2.13: the text of an include file belongs to each unit that takes it in; it is not rewritten }
    if SameText(ExtractFileExt(Path), '.inc') and TFile.Exists(Path) then
    begin
      var Code: string:= BlankedCode(ReadText(Path));
      var Hit: TMatch:= RxNamesOrig.Match(Code);
      if Hit.Success then
        Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, Path, Copy(Code, 1, Hit.Index).CountChar(#10) + 1, 'an include file names ' + Hit.Value +
          ': the split does not rewrite it');
      Continue;
    end;
    if not MatchText(ExtractFileExt(Path), ['.pas', '.dpr']) or SameText(Path, FUnitPath) or not TFile.Exists(Path) then Continue;
    if NamesModuleInUtf16(Path) then
    begin
      Refuse(DMSPLIT_REFUSE_UTF16, Path, NO_LINE, UTF16_DETAIL);
      Continue;
    end;
    var Text: string:= ReadText(Path);
    if Pos(UpperCase(FOrigVar), UpperCase(Text)) + Pos(UpperCase(FOrigClass), UpperCase(Text)) +
      Pos('FINDCOMPONENT', UpperCase(Text)) = 0 then Continue;
    var Src: TMaskedSource:= TMaskedSource.CreateFromText(Text);
    var Edits: TList<TOffsetEdit>:= TList<TOffsetEdit>.Create;
    try
      var M: string:= Src.Masked;
      var Stale: Boolean:= not SameAsIndexed(Path, TextBytes(Text));
      { with <module> / with <module>.x / with TOrig(...) }
      for var W: TMatch in RxWith.Matches(M) do
        if RxNamesOrig.IsMatch(W.Groups[1].Value) then
          Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, Path, Src.LineOf(W.Index), 'a with statement names ' + FOrigVar +
            ': the members it reaches are not seen');
      { casts and typed variables }
      var Typed: Boolean:= TNameRegEx.IsMatch(M, ':\s*' + FOrigClass + '\b', [roIgnoreCase]);
      for var C: TMatch in RxCast.Matches(M) do
        if not SameText(ExtractFileExt(Path), '.dpr') then
          Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, Path, Src.LineOf(C.Index), 'a cast to ' + FOrigClass + ': what it reaches is not seen');
      { FindComponent('<moved>') }
      for var F: TMatch in RxFind.Matches(M) do
      begin
        var Lit: TMatch:= RxLit.Match(Copy(Text, F.Index + F.Length, MaxInt));
        if Lit.Success and Has(FMoved, Lit.Groups[1].Value) then
          Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, Path, Src.LineOf(F.Index), 'FindComponent(''' + Lit.Groups[1].Value +
            ''') names a moved component by string');
      end;
      { x.<moved> through something that is not the module variable, in a unit that has variables of its class }
      if Typed then
        for var D: TMatch in RxDot.Matches(M) do
          if Has(FMoved, D.Groups[2].Value) and not SameText(D.Groups[1].Value, FOrigVar) then
            Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, Path, Src.LineOf(D.Index), D.Groups[1].Value + '.' + D.Groups[2].Value +
              ' may reach ' + FOrigClass + ' through a variable');
      { Orig.member -> New.member }
      var First: Integer:= 0;
      for var R: TMatch in RxMember.Matches(M) do
      begin
        if not Has(FMoved, R.Groups[1].Value) then Continue;
        var Q: string:= QualifierBefore(M, R.Index);
        if (PrevChar(M, R.Index) = '.') and not SameText(Q, FOrigUnit) then Continue;
        Edits.Add(OffsetEdit(R.Index, Length(FOrigVar), FOut.NewModule));
        if First = 0 then First:= R.Index;
      end;
      if Edits.Count = 0 then Continue;
      if Stale then
      begin
        Refuse(DMSPLIT_REFUSE_STALE_PLAN, Path, NO_LINE, 'the file changed since the index was made: reindex, then plan again');
        Continue;
      end;
      { the new unit beside the original one in the uses clause that lists it, else in the section of the first edit }
      var Placed: Boolean:= False;
      for var U: TMatch in RxUses.Matches(M) do
      begin
        var E: TMatch:= RxEntry.Match(U.Value);
        if not E.Success then Continue;
        Edits.Add(OffsetEdit(U.Index + E.Index - 1 + E.Length, 0, ', ' + FOut.NewUnit));
        Placed:= True;
        Break;
      end;
      var NewText: string:= ApplyEdits(Text, Edits);
      if not Placed then
      begin
        var Added: string;
        if AddToSectionUses(NewText, EolOf(Text), Src.LineOf(First), FOut.NewUnit, Added) then NewText:= Added
        else Refuse(DMSPLIT_REFUSE_PROJECT_FILE, Path, Src.LineOf(First), 'no uses clause takes ' + FOut.NewUnit);
      end;
      SetText(Path, NewText);
    finally
      Edits.Free;
      Src.Free;
    end;
  end;
end;

{ the .dfm beside every other unit (text or binary): DataSet = Orig.qryX -> New.qryX }
procedure TSplitBuilder.ScanProjectDfms;
begin
  for var Pas: string in FPaths do
  begin
    if not SameText(ExtractFileExt(Pas), '.pas') or SameText(Pas, FUnitPath) then Continue;
    var Path: string:= ChangeFileExt(Pas, '.dfm');
    if not TFile.Exists(Path) then Continue;
    if NamesModuleInUtf16(Path) then
    begin
      Refuse(DMSPLIT_REFUSE_UTF16, Path, NO_LINE, UTF16_DETAIL);
      Continue;
    end;
    var Raw: TBytes:= TSourceFile.ReadAllBytes(Path);
    var Doc: TSplitDfm;
    try
      Doc:= TSplitDfm.CreateAny(Raw, Path);
    except
      on E: EDfmWriteRefusal do
      begin
        if UpperCase(BytesText(Raw)).Contains(UpperCase(FOrigVar)) then Refuse(E.Code, Path, NO_LINE, E.Message);
        Continue;
      end;
      on E: EDfmWriteError do
        Continue; // a .dfm the writer cannot read is no binding of the module; the compile gate builds the form
    end;
    try
      var Text: string:= Doc.TextNow;
      var Src: TMaskedSource:= TMaskedSource.CreateFromText(Text);
      try
        var Count: Integer:= 0;
        for var R: TMatch in TNameRegEx.Matches(Src.Masked, '(?<![\w.])' + FOrigVar + '\s*\.\s*(\w+)\b', [roIgnoreCase]) do
          if Has(FMoved, R.Groups[1].Value) then
          begin
            Doc.Replace(R.Index - 1, Length(FOrigVar), FOut.NewModule);
            Inc(Count);
          end;
        if Count = 0 then Continue;
      finally
        Src.Free;
      end;
      if not SameAsIndexed(Path, Raw) then
      begin
        Refuse(DMSPLIT_REFUSE_STALE_PLAN, Path, NO_LINE, 'the file changed since the index was made: reindex, then plan again');
        Continue;
      end;
      SetText(Path, BytesText(Doc.FileBytes));
    finally
      Doc.Free;
    end;
  end;
end;

{ one moved body: the class name of its header, staying names prefixed with the module variable; refusals for what
  the new unit cannot reach. pFrom / pTo are 1-based offsets in pText (whole lines). }
function TSplitBuilder.MovedCode(const pText: string; pFrom, pTo: Integer; out pNeedsOrig: Boolean): string;
begin
  pNeedsOrig:= False;
  var Body: string:= Copy(pText, pFrom, pTo - pFrom);
  var Line0: Integer:= LineOfText(pText, pFrom) - 1;
  var Src: TMaskedSource:= TMaskedSource.CreateFromText(Body);
  var Edits: TList<TOffsetEdit>:= TList<TOffsetEdit>.Create;
  try
    var M: string:= Src.Masked;
    var BeginAt: TMatch:= TNameRegEx.Match(M, '\bbegin\b', [roIgnoreCase]);
    var HeaderEnd: Integer:= if BeginAt.Success then BeginAt.Index else Length(M);
    var SeenClass: Boolean:= False;
    var RxAfter: TNameRegEx:= TNameRegEx.Create('^\s*\.\s*(\w+)');
    for var W: TMatch in TNameRegEx.Matches(M, '\b[A-Za-z_]\w*\b') do
    begin
      var Name: string:= W.Value;
      var Line: Integer:= Line0 + Src.LineOf(W.Index);
      if SameText(Name, 'with') then
      begin
        Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, FUnitPath, Line, 'a with statement in moved code: the names it reaches are not seen');
        Continue;
      end;
      if SameText(Name, FOrigClass) then
      begin
        if not SeenClass and (NextChar(M, W.Index + W.Length) = '.') then
        begin
          SeenClass:= True;
          Edits.Add(OffsetEdit(W.Index, W.Length, FOut.NewClass));
        end
        else Refuse(DMSPLIT_REFUSE_DYNAMIC_REFERENCE, FUnitPath, Line, FOrigClass + ' named in moved code (a cast or a variable)');
        Continue;
      end;
      if SameText(Name, FOrigVar) then
      begin
        { Orig.<moved> -> New.<moved>; Orig.<staying> needs the original unit }
        var After: TMatch:= RxAfter.Match(Copy(M, W.Index + W.Length, MaxInt));
        if After.Success and Has(FMoved, After.Groups[1].Value) then Edits.Add(OffsetEdit(W.Index, W.Length, FOut.NewModule))
        else pNeedsOrig:= True;
        Continue;
      end;
      if PrevChar(M, W.Index) = '.' then Continue;
      if Has(FUnitPrivate, Name) and not Has(FStayComps, Name) and not Has(FStayRoutines, Name) and not Has(FMoved, Name) then
      begin
        Refuse(DMSPLIT_REFUSE_UNIT_PRIVATE, FUnitPath, Line, Name + ' is declared in the implementation of ' + FOrigUnit);
        Continue;
      end;
      if Has(FUnitPublic, Name) then pNeedsOrig:= True;
      if not Has(FStayComps, Name) and not Has(FStayRoutines, Name) then Continue;
      if (W.Index < HeaderEnd) and CharInSet(NextChar(M, W.Index + W.Length), [':', ',']) then
      begin
        Refuse(DMSPLIT_REFUSE_LOCAL_SHADOW, FUnitPath, Line, Name + ' is declared here and is a member of ' + FOrigVar + ' that stays');
        Continue;
      end;
      if Has(FStayRoutines, Name) and not Has(FPublicStay, Name) then
      begin
        Refuse(DMSPLIT_REFUSE_CROSS_PART_CODE, FUnitPath, Line, 'moved code calls ' + Name + ', which stays and is not public');
        Continue;
      end;
      Edits.Add(OffsetEdit(W.Index, 0, FOrigVar + '.'));
      pNeedsOrig:= True;
    end;
    Result:= ApplyEdits(Body, Edits);
  finally
    Edits.Free;
    Src.Free;
  end;
end;

{ the module's unit: moved declarations and bodies out; the new unit's text }
procedure TSplitBuilder.SplitUnit;  // dl:ok cyclomatic-complexity@d692 -- REVIEWED 2026-12-27 INT29: now 40, two more refusals of the same kind, the reason stands; REVIEWED 2026-12-21 one pass over the moved members (declaration lines, visibility sections, bodies, comments) and one over the staying code; each slice-1 refusal sits beside the edit it guards
var
  Gone: TArray<Boolean>;
begin
  var Text: string:= ReadText(FUnitPath);
  var Eol: string:= EolOf(Text);
  var Src: TMaskedSource:= TMaskedSource.CreateFromText(Text);
  try
    var LineCount: Integer:= High(Src.Starts);
    SetLength(Gone, LineCount + 2);
    var Lines: TArray<string>:= Text.Split([#10]);
    var Decls: TArray<string>:= nil;
    var Bodies: string:= '';
    var NeedsOrig: Boolean:= False;
    var LastVis: string:= '';
    var RxAlone: TNameRegEx:= TNameRegEx.Create('^\w+\s*:\s*[\w.]+\s*;$');

    for var Mem: TClassMember in FMembers do
    begin
      if not Has(FMoved, Mem.Name) then Continue;
      { the declaration's lines hold it alone }
      for var Other: TClassMember in FMembers do
        if not SameText(Other.Name, Mem.Name) and InRange(Other.StartLine, Mem.StartLine, Mem.EndLine) then
          Refuse(DMSPLIT_REFUSE_GROUPED_DECL, FUnitPath, Mem.StartLine, Mem.Name + ' shares its line with ' + Other.Name);
      if (Mem.Kind = 'field') and not RxAlone.IsMatch(Trim(Copy(Src.Masked, Src.Starts[Mem.StartLine],
        Src.LineEnd(Mem.StartLine) - Src.Starts[Mem.StartLine]))) then
        Refuse(DMSPLIT_REFUSE_GROUPED_DECL, FUnitPath, Mem.StartLine, Mem.Name + ' is not declared on a line of its own');
      var Top: Integer:= CommentTop(Lines, Mem.StartLine);
      if Mem.Visibility <> LastVis then
      begin
        Decls:= Decls + ['  ' + (if Mem.Visibility = '' then 'published' else Mem.Visibility)];
        LastVis:= Mem.Visibility;
      end;
      for var L: Integer:= Top to Mem.EndLine do
      begin
        Decls:= Decls + [Lines[L - 1].TrimRight([#13])];
        Gone[L]:= True;
      end;
      if Mem.ImplStart > 0 then
      begin
        var BTop: Integer:= CommentTop(Lines, Mem.ImplStart);
        var BodyFrom: Integer:= Src.Starts[BTop];
        var BodyTo: Integer:= if Mem.ImplEnd < LineCount then Src.Starts[Mem.ImplEnd + 1] else Length(Text) + 1;
        var Needs: Boolean;
        Bodies:= Bodies + MovedCode(Text, BodyFrom, BodyTo, Needs) + Eol;  // dl:ok concat-in-loop@d6b3 -- REVIEWED 2026-12-21 one append per moved member of one data module (tens at most), not a hot loop
        NeedsOrig:= NeedsOrig or Needs;
        for var L: Integer:= BTop to Mem.ImplEnd do Gone[L]:= True;
        if (Mem.ImplEnd < LineCount) and (Trim(Lines[Mem.ImplEnd]) = '') then Gone[Mem.ImplEnd + 1]:= True;
      end;
    end;
    if Refused then Exit;

    { code that stays must not name a moved member }
    for var W: TMatch in TNameRegEx.Matches(Src.Masked, '\b[A-Za-z_]\w*\b') do
    begin
      var Line: Integer:= Src.LineOf(W.Index);
      if not InRange(Line, 0, High(Gone)) or Gone[Line] or InRange(Line, FClassStart, FClassEnd) or not Has(FMoved, W.Value) then
        Continue;
      if PrevChar(Src.Masked, W.Index) = '.' then
      begin
        var Q: string:= QualifierBefore(Src.Masked, W.Index);
        if not SameText(Q, FOrigVar) and not SameText(Q, 'Self') then Continue;
      end;
      Refuse(DMSPLIT_REFUSE_CROSS_PART_CODE, FUnitPath, Line, 'code that stays names ' + W.Value + ', which moves to ' + FOut.NewModule);
    end;
    if Refused then Exit;

    { the original, without the moved lines }
    var Kept: TStringBuilder:= TStringBuilder.Create;
    try
      for var L: Integer:= 1 to Length(Lines) do
        if (L > LineCount) or not Gone[L] then
        begin
          Kept.Append(Lines[L - 1]);
          if L < Length(Lines) then Kept.Append(#10);
        end;
      SetText(FUnitPath, Kept.ToString);
    finally
      Kept.Free;
    end;

    { the new unit }
    var IntfAt: TMatch:= TNameRegEx.Match(Src.Masked, '\binterface\b', [roIgnoreCase]);
    var ImplAt: TMatch:= TNameRegEx.Match(Src.Masked, '\bimplementation\b', [roIgnoreCase]);
    var IntfUses: string:= '';
    var U: TMatch:= TNameRegEx.Match(Copy(Src.Masked, IntfAt.Index, ImplAt.Index - IntfAt.Index), '\buses\b([^;]*);', [roIgnoreCase]);
    if U.Success then IntfUses:= Copy(Text, IntfAt.Index + U.Groups[1].Index - 1, U.Groups[1].Length);
    var ImplUses: string:= '';
    var Tail: string:= Copy(Src.Masked, ImplAt.Index, MaxInt);
    var FirstDecl: TMatch:= TNameRegEx.Match(Tail, '\b(procedure|function|constructor|destructor|class|var|const|type|begin|initialization|end)\b', [roIgnoreCase]);
    var IU: TMatch:= TNameRegEx.Match(Copy(Tail, 1, if FirstDecl.Success then FirstDecl.Index else MaxInt), '\buses\b([^;]*);', [roIgnoreCase]);
    if IU.Success then ImplUses:= Trim(Copy(Text, ImplAt.Index + IU.Groups[1].Index - 1, IU.Groups[1].Length));
    if NeedsOrig then ImplUses:= if ImplUses = '' then FOrigUnit else FOrigUnit + ', ' + ImplUses;
    var Ancestor: TMatch:= TNameRegEx.Match(Src.Masked, '\b' + FOrigClass + '\s*=\s*class\s*\(([^)]*)\)', [roIgnoreCase]);
    var Anc: string:= if Ancestor.Success then Trim(Copy(Text, Ancestor.Groups[1].Index, Ancestor.Groups[1].Length)) else DESIGN_CLASS;
    var Group: TMatch:= TNameRegEx.Match(Text, '\{%CLASSGROUP[^}]*\}', [roIgnoreCase]);

    var N: TStringBuilder:= TStringBuilder.Create;
    try
      N.Append('unit ' + FOut.NewUnit + ';' + Eol + Eol);
      N.Append('{ Split from ' + FOrigUnit + ' (' + FOrigVar + ') by drag-lint datamodule split, part ' + IntToStr(FOut.Part.Index) +
        '. Its connection stays in ' + FOrigVar + ', which is created first. }' + Eol + Eol);
      N.Append('interface' + Eol + Eol);
      if IntfUses <> '' then N.Append('uses' + IntfUses + ';' + Eol + Eol);
      N.Append('type' + Eol + '  ' + FOut.NewClass + ' = class(' + Anc + ')' + Eol);
      var First: Boolean:= True;
      for var D: string in Decls do
      begin
        { the default section opens the class: no keyword for it }
        if not (First and (D = '  published')) then N.Append(D + Eol);
        First:= False;
      end;
      N.Append('  end;' + Eol + Eol + 'var' + Eol + '  ' + FOut.NewModule + ': ' + FOut.NewClass + ';' + Eol + Eol);
      N.Append('implementation' + Eol + Eol);
      if Group.Success then N.Append(Group.Value + Eol + Eol);
      if ImplUses <> '' then N.Append('uses' + Eol + '  ' + ImplUses + ';' + Eol + Eol);
      N.Append('{$R *.dfm}' + Eol + Eol);
      N.Append(Bodies.Replace(#13#10, #10).Replace(#10, Eol));
      N.Append('end.' + Eol);
      FOut.NewFiles:= FOut.NewFiles + [Default(TGateFile)];
      FOut.NewFiles[High(FOut.NewFiles)].Path:= FNewUnitPath;
      { moved text keeps its bytes, so the new unit needs the mark of the old one: without it the compiler reads the literals as ANSI }
      var Mark: string:= BytesText(TEncoding.UTF8.GetPreamble);
      FOut.NewFiles[High(FOut.NewFiles)].Bytes:= TextBytes((if Text.StartsWith(Mark) then Mark else '') + N.ToString);
    finally
      N.Free;
    end;
  finally
    Src.Free;
  end;
end;

{ the module's .dfm: the part's blocks out, into the new .dfm, staying names prefixed }
procedure TSplitBuilder.SplitDfm;
begin
  var Raw: TBytes:= TSourceFile.ReadAllBytes(FDfmPath);
  var Doc: TSplitDfm:= nil;
  var NewDoc: TDfmDocument:= nil;
  try
    try
      Doc:= TSplitDfm.CreateAny(Raw, FDfmPath);
      var Objs: TArray<TDfmwObject>:= Doc.Objects;
      var Text: string:= Doc.TextNow;
      var Subs: TArray<TDfmwSubtree>:= nil;
      var Taken: TArray<Integer>:= nil; // [start, finish) byte ranges given away
      for var I: Integer:= 1 to High(Objs) do
      begin
        if not Has(FMoved, Objs[I].Name) then Continue;
        var P: Integer:= Objs[I].Parent;
        if P = ROOT_INDEX then
        begin
          Subs:= Subs + [Doc.ExtractObject(I)];
          Taken:= Taken + [Objs[I].Start, Objs[I].Finish];
        end
        else if not Has(FMoved, Objs[P].Name) then
          Refuse(DMSPLIT_REFUSE_NESTED_COMPONENT, FDfmPath, LineOfText(Text, Objs[I].Start + 1), Objs[I].Name + ' sits in ' +
            Objs[P].Name + ', which stays');
      end;
      { a block that stays must not name a moved one }
      var Src: TMaskedSource:= TMaskedSource.CreateFromText(Text);
      try
        for var W: TMatch in TNameRegEx.Matches(Src.Masked, '(?<=[=(,])\s*([A-Za-z_]\w*)\b(?!\s*\.)') do
        begin
          var At: Integer:= W.Groups[1].Index - 1;
          var Inside: Boolean:= False;
          var K: Integer:= 0;
          while K < High(Taken) do
          begin
            if (At >= Taken[K]) and (At < Taken[K + 1]) then Inside:= True;
            Inc(K, 2);
          end;
          if not Inside and Has(FMoved, W.Groups[1].Value) then
            Refuse(DMSPLIT_REFUSE_CORE_LINKS_PART, FDfmPath, Src.LineOf(W.Index), 'a block that stays names ' + W.Groups[1].Value);
        end;
      finally
        Src.Free;
      end;
      if Refused then Exit;
      { the new form: root, the root's size, the blocks with staying names prefixed }
      var Eol: string:= EolOf(Text);
      var Bom: string:= if (Length(Subs) > 0) and Subs[0].Utf8 then BytesText(TEncoding.UTF8.GetPreamble) else '';
      var Root: string:= Bom + 'object ' + FOut.NewModule + ': ' + FOut.NewClass + Eol;
      for var Prop: string in ['Height', 'Width'] do
      begin
        var V: string;
        if Doc.TryProp(ROOT_INDEX, Prop, V) then Root:= Root + '  ' + Prop + ' = ' + V + Eol;
      end;
      Root:= Root + 'end' + Eol;
      NewDoc:= TDfmDocument.Create(TextBytes(Root), FNewDfmPath);
      var Placed: TArray<string>:= nil;
      var RxLink: TNameRegEx:= TNameRegEx.Create('(?<=[=(,])\s*([A-Za-z_]\w*)\b(?!\s*\.)');
      for var S: TDfmwSubtree in Subs do
      begin
        var Sub: TDfmwSubtree:= S;
        var SM: TMaskedSource:= TMaskedSource.CreateFromText(Sub.Text);
        var Edits: TList<TOffsetEdit>:= TList<TOffsetEdit>.Create;
        try
          for var W: TMatch in RxLink.Matches(SM.Masked) do
          begin
            var Name: string:= W.Groups[1].Value;
            if Has(FStayComps, Name) then Edits.Add(OffsetEdit(W.Groups[1].Index, 0, FOrigVar + '.'))
            else if Has(FStayRoutines, Name) then
              Refuse(DMSPLIT_REFUSE_SHARED_HANDLER, FDfmPath, NO_LINE, Sub.Name + ' binds ' + Name + ', a routine that stays');
          end;
          Sub.Text:= ApplyEdits(Sub.Text, Edits);
        finally
          Edits.Free;
          SM.Free;
        end;
        NewDoc.InsertObjectText(ROOT_INDEX, Sub, Placed);
        Placed:= Placed + [Sub.Name];
      end;
      if Refused then Exit;
      SetText(FDfmPath, BytesText(Doc.FileBytes));
      if Doc.IsBinary then FBinary.AddOrSetValue(LowerCase(FDfmPath), True);
      var NewBytes: TBytes:= NewDoc.Output;
      if Doc.IsBinary then NewBytes:= DfmTextToBinary(NewBytes);
      FOut.NewFiles:= FOut.NewFiles + [Default(TGateFile)];
      FOut.NewFiles[High(FOut.NewFiles)].Path:= FNewDfmPath;
      FOut.NewFiles[High(FOut.NewFiles)].Bytes:= NewBytes;
    except
      on E: EDfmWriteRefusal do Refuse(E.Code, FDfmPath, NO_LINE, E.Message);
      on E: EDfmWriteError do Refuse(DMSPLIT_REFUSE_PROJECT_FILE, FDfmPath, NO_LINE, E.Message);
    end;
  finally
    NewDoc.Free;
    Doc.Free;
  end;
end;

{ .dpr uses + auto-create, .dproj reference }
procedure TSplitBuilder.RegisterInProject;begin
  var Dpr: string:= ChangeFileExt(FReq.Project, '.dpr');
  if not TFile.Exists(FReq.Project) or not TFile.Exists(Dpr) then
  begin
    Refuse(DMSPLIT_REFUSE_PROJECT_FILE, FReq.Project, NO_LINE, 'the .dproj and its .dpr must both exist');
    Exit;
  end;
  for var P: string in [Dpr, FReq.Project] do
    if IsUtf16(TSourceFile.ReadAllBytes(P)) then
    begin
      Refuse(DMSPLIT_REFUSE_UTF16, P, NO_LINE, UTF16_DETAIL);
      Exit;
    end;
  var Text: string:= CurrentText(Dpr);
  var Eol: string:= EolOf(Text);
  var Src: TMaskedSource:= TMaskedSource.CreateFromText(Text);
  try
    if not TNameRegEx.IsMatch(Src.Masked, '\bCreateForm\s*\(\s*\w+\s*,\s*' + FOrigVar + '\s*\)', [roIgnoreCase]) then
    begin
      Refuse(DMSPLIT_REFUSE_NOT_AUTO_CREATED, Dpr, NO_LINE, FOrigVar + ' is not in the auto-create list');
      Exit;
    end;
  finally
    Src.Free;
  end;
  var Rel: string:= ExtractRelativePath(IncludeTrailingPathDelimiter(ExtractFilePath(Dpr)), FNewUnitPath);
  var WithUses, WithCreate, Why: string;
  if not AddToDprUses(Text, FOut.NewUnit, Rel, Eol, WithUses, FOut.NewModule + ': ' + DESIGN_CLASS) then
  begin
    Refuse(DMSPLIT_REFUSE_PROJECT_FILE, Dpr, NO_LINE, 'no uses clause to extend');
    Exit;
  end;
  if not AddDprCreateForm(WithUses, FOut.NewClass, FOut.NewModule, FOrigVar, Eol, WithCreate, Why) then
  begin
    Refuse(DMSPLIT_REFUSE_PROJECT_FILE, Dpr, NO_LINE, Why);
    Exit;
  end;
  SetText(Dpr, WithCreate);
  var Proj: string:= CurrentText(FReq.Project);
  var RelProj: string:= ExtractRelativePath(IncludeTrailingPathDelimiter(ExtractFilePath(FReq.Project)), FNewUnitPath);
  var NewProj: string;
  if not AddDprojReference(Proj, RelProj, EolOf(Proj), NewProj, FOut.NewModule, DESIGN_CLASS) then
  begin
    Refuse(DMSPLIT_REFUSE_PROJECT_FILE, FReq.Project, NO_LINE, 'no DCCReference and no </Project> to add one before');
    Exit;
  end;
  SetText(FReq.Project, NewProj);
end;

function TSplitBuilder.Run: TDmSplitEditSet;
begin
  FOut:= Default(TDmSplitEditSet);
  FIndex:= TChartsIndex.Create(FReq.Db);
  if LoadPlan then
  begin
    LoadNames;
    LoadMembers;
    if not Refused then CheckStale;
    if not Refused then CheckNames;
    if not Refused then ScanProjectUnits;
    if not Refused then ScanProjectDfms;
    if not Refused then SplitUnit;
    if not Refused then SplitDfm;
    if not Refused then RegisterInProject;
  end;
  if Refused then
  begin
    FOut.Files:= nil;
    FOut.NewFiles:= nil;
    Exit(FOut);
  end;
  for var P: string in FOrder do
  begin
    var F: TGateFile:= Default(TGateFile);
    F.Path:= P;
    F.Bytes:= TextBytes(FTexts[LowerCase(P)]);
    FOut.Files:= FOut.Files + [F];
  end;
  Result:= FOut;
end;

{ ---- the contract ---- }

function DmSplitPlanHash(const pPlan: TDmSplitPlan): string;
begin
  Result:= Copy(Sha256Hex(TEncoding.UTF8.GetBytes(pPlan.ToText)), 1, PART_HASH_LEN);
end;

function DmSplitApplyEdits(const pRequest: TDmSplitApplyRequest): TDmSplitEditSet;
begin
  var B: TSplitBuilder:= TSplitBuilder.Create(pRequest);
  try
    Result:= B.Run;
  finally
    B.Free;
  end;
end;

function DmSplitApplyPreview(const pEdits: TDmSplitEditSet; const pApplyCmd: string): TRefactorPreview;
begin
  Result:= TRefactorPreview.Make('datamodule split', pEdits.Plan.Module + ' part ' + IntToStr(pEdits.Part.Index), pApplyCmd);
  if not pEdits.Ok then
  begin
    Result.Refuse(pEdits.Refusals[0].Code, pEdits.RefusalText);
    Exit;
  end;
  for var F: TGateFile in pEdits.NewFiles do PreviewAddCreate(Result, F.Path, F.Bytes);
  for var F: TGateFile in pEdits.Files do PreviewAddRewrite(Result, F.Path, F.Bytes);
end;

function DmSplitApplyGated(const pEdits: TDmSplitEditSet; const pGate: TGateRequest): TGateOutcome;
begin
  if not pEdits.Ok then
  begin
    Result:= Default(TGateOutcome);
    Result.Refusal:= pEdits.Refusals[0].Code;
    Result.Detail:= pEdits.RefusalText;
    Exit;
  end;
  var R: TGateRequest:= pGate;
  R.Files:= pEdits.Files;
  R.NewFiles:= pEdits.NewFiles;
  if R.Verb = '' then R.Verb:= VERB_NAME;
  if R.Header = '' then R.Header:= '[' + VERB_NAME + '] ' + pEdits.Plan.Module + ' part ' + IntToStr(pEdits.Part.Index) +
    ' -> ' + pEdits.NewModule;
  Result:= ApplyGated(R);
end;

end.
