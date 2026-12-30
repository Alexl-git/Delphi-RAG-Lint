unit DRagLint.Refactor.RenameUnit;

{ drag-lint 2.13, lane RENUNIT314: rename of a whole unit. The plan is made from the TEXT of every file that a project compiles (its closure), not from
  index rows: a uses entry, a path or a directive is what it says. The index answers two questions only: which projects own the unit, and what a name
  before a dot is when something else has the name of the unit. The write goes through the compile gate, as the rename of a symbol does. }

interface

uses
  System.SysUtils,
  DRagLint.Core.Interfaces,
  DRagLint.FieldRepo.DfmWrite,
  DRagLint.Refactor.CompileGate,
  DRagLint.Refactor.Preview,
  DRagLint.Refactor.RenameProof;

const
  /// <summary>Refusal kind: a file, or a unit in one of the projects, has the new name already.</summary>
  CRefuseUnitExists = 'unit-exists';
  /// <summary>Refusal kind: the new name would mean something else at a place, or something else would mean the renamed unit.</summary>
  CRefuseUnitNameClash = 'name-clash';
  /// <summary>Refusal kind: a file that has to change is read-only.</summary>
  CRefuseReadOnly = 'read-only';
  /// <summary>Refusal kind: a place is in a branch of a conditional that no project of the run compiles.</summary>
  CRefuseInactiveBranch = 'inactive-branch';
  /// <summary>Refusal kind: a name before a dot can be the unit or something else of the same name.</summary>
  CRefuseQualifier = 'qualifier-uncertain';
  /// <summary>Refusal kind: a compiler directive names the unit in an expression.</summary>
  CRefuseDirective = 'in-directive';
  /// <summary>Refusal kind: there is no such unit in the project, or it is no unit (a program, a package).</summary>
  CRefuseNoUnit = 'no-unit';
  /// <summary>Refusal kind: a file cannot be read, or its text does not give its bytes back.</summary>
  CRefuseUnreadable = 'unreadable';

type
  /// <summary>What a place of the unit's name is.</summary>
  TUnitPlaceKind = (
    /// <summary>The heading of the unit.</summary>
    upHeading,
    /// <summary>An entry of a uses or contains clause.</summary>
    upUses,
    /// <summary>The path behind `in` of such an entry.</summary>
    upPath,
    /// <summary>The name before a dot in code.</summary>
    upQualified,
    /// <summary>A file name in a resource or include directive.</summary>
    upDirective,
    /// <summary>A path in a project file.</summary>
    upProjectFile,
    /// <summary>The target of a unit alias in a project file.</summary>
    upAlias,
    /// <summary>A cref of a documentation comment, or a dl:unit review.</summary>
    upComment);

  /// <summary>One place that changes.</summary>
  TUnitPlace = record
    /// <summary>The file, under its present name.</summary>
    FilePath: string;
    /// <summary>1-based line.</summary>
    Line: Integer;
    /// <summary>1-based column.</summary>
    Col: Integer;
    /// <summary>1-based position in the text of the file.</summary>
    Offset: Integer;
    /// <summary>The text there.</summary>
    OldText: string;
    /// <summary>The text that replaces it.</summary>
    NewText: string;
    /// <summary>What the place is.</summary>
    Kind: TUnitPlaceKind;
  end;

  /// <summary>One file that gets another name.</summary>
  TUnitMove = record
    /// <summary>Its present path.</summary>
    OldPath: string;
    /// <summary>Its new path, in the same folder.</summary>
    NewPath: string;
  end;

  /// <summary>What to rename.</summary>
  TUnitRenameRequest = record
    /// <summary>The folder of the engine (manifest lookup).</summary>
    ExeDir: string;
    /// <summary>The platform; '' = the platform of each project, as the check build takes it.</summary>
    Platform: string;
    /// <summary>The index of the primary project; '' = none.</summary>
    PrimaryDb: string;
    /// <summary>The .dproj of the primary project.</summary>
    PrimaryProject: string;
    /// <summary>The name of the unit; '' when UnitFile is given.</summary>
    UnitName: string;
    /// <summary>Its file; '' when UnitName is given.</summary>
    UnitFile: string;
    /// <summary>The new name, with its unit scope.</summary>
    NewName: string;
    /// <summary>Projects without an index that change too.</summary>
    AlsoProjects: TArray<string>;
    /// <summary>The platform library indexes; read-only.</summary>
    Libraries: TArray<ISymbolStore>;
    /// <summary>Brings the index of a project up to date; nil = a preview, which reindexes nothing.</summary>
    Reindex: TFunc<string, string, Boolean>;
  end;

  /// <summary>The whole change, or why there is none.</summary>
  TUnitRenamePlan = record
  private
    function NewPathOf(const pPath: string): string;
  public
    /// <summary>The name of the unit, as its heading spells it.</summary>
    OldName: string;
    /// <summary>The new name.</summary>
    NewName: string;
    /// <summary>The file of the unit.</summary>
    UnitFile: string;
    /// <summary>Every place that changes, by file and position.</summary>
    Places: TArray<TUnitPlace>;
    /// <summary>The unit's own files, the .pas first.</summary>
    Moves: TArray<TUnitMove>;
    /// <summary>Why nothing may be written; empty = proved.</summary>
    Refusals: TArray<TRenameRefusal>;
    /// <summary>What a reader should know; no obstacle.</summary>
    Notes: TArray<string>;
    /// <summary>The .dproj files that change and are built, the primary first.</summary>
    Projects: TArray<string>;
    /// <summary>Projects that compile the unit and are NOT changed.</summary>
    OtherProjects: TArray<string>;
    /// <summary>Whether only upper and lower case of the name change.</summary>
    /// <returns>True for `Utils` to `UTILS`.</returns>
    function IsRecasing: Boolean;
    /// <summary>The old and new bytes of every file of the change.</summary>
    /// <returns>One output per file; WasFile is set for a file that gets another name.</returns>
    /// <exception cref="EEncodingError">The new text cannot be written in the encoding of a file.</exception>
    function Outputs: TArray<TDfmwOutput>;
  end;

  /// <summary>What ApplyUnitRename did.</summary>
  TUnitRenameDone = record
    /// <summary>The answer of the compile gate.</summary>
    Gate: TGateOutcome;
    /// <summary>The paths of the change as they are now.</summary>
    Files: TArray<string>;
  end;

/// <summary>Finds every place of a unit's name in the projects that compile it. Writes nothing.</summary>
/// <param name="pRequest">What to rename.</param>
/// <returns>The plan. With a refusal in it nothing may be written.</returns>
/// <remarks>Reindexes a stale owner when the request has a Reindex. Not thread-safe (the unit's caches are per call, the preprocessor's are not).</remarks>
function PlanUnitRename(const pRequest: TUnitRenameRequest): TUnitRenamePlan;

/// <summary>Writes a proved plan through the compile gate: all files or none.</summary>
/// <param name="pPlan">A plan without refusals.</param>
/// <param name="pOptions">Project, platform, rsvars and time limit of the builds; AlsoProjects is taken from the plan.</param>
/// <returns>Applied, or the refusal. One undo record (undo-change) holds the whole change; it is written before the files and dropped when they are not.</returns>
function ApplyUnitRename(const pPlan: TUnitRenamePlan; const pOptions: TRenameGateOptions): TUnitRenameDone;

/// <summary>The plan as the shared preview of the refactorings.</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pApplyCmd">The command that writes it.</param>
/// <returns>Refused when the plan has a refusal; else one entry per file.</returns>
function UnitRenamePreview(const pPlan: TUnitRenamePlan; const pApplyCmd: string): TRefactorPreview;

/// <summary>The plan as text.</summary>
/// <param name="pPlan">The plan.</param>
/// <returns>Files, places, refusals and notes, one per line.</returns>
function UnitRenameText(const pPlan: TUnitRenamePlan): string;

/// <summary>The plan as JSON (schema rename-unit/1).</summary>
/// <param name="pPlan">The plan.</param>
/// <param name="pApplied">Whether it was written.</param>
/// <param name="pError">Why it was not written after all; '' = nothing to say.</param>
/// <returns>One document.</returns>
function UnitRenameJson(const pPlan: TUnitRenamePlan; pApplied: Boolean = False; const pError: string = ''): string;

implementation

uses
  System.Classes,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  FireDAC.Comp.Client,
  DRagLint.Core.DelphiName,
  DRagLint.Core.Encoding,
  DRagLint.Core.JsonFile,
  DRagLint.Core.Model,
  DRagLint.Core.NameRegEx,
  DRagLint.Core.SourcePages,
  DRagLint.Index.Manifest,
  DRagLint.Index.ProjectGroup,
  DRagLint.Preprocess,
  DRagLint.Preprocess.Profile,
  DRagLint.Preprocess.Types,
  DRagLint.Project.DefineProfile,
  DRagLint.Project.LegacyOptions,
  DRagLint.Project.Settings,
  DRagLint.Project.SourcePages,
  DRagLint.Refactor.GateBaselineCache,
  DRagLint.Refactor.LastChange,
  DRagLint.Refactor.MultiProjectRename,
  DRagLint.Refactor.RedundantCast,
  DRagLint.Refactor.TextEdit,
  DRagLint.Refactor.TextScan,
  DRagLint.Storage.SQLite;

const
  VERB = 'rename';
  SCHEMA = 'rename-unit/1';
  EXT_PAS = '.pas';
  EXT_INC = '.inc';
  EXT_DPR = '.dpr';
  EXT_DPK = '.dpk';
  EXT_DPROJ = '.dproj';
  EXT_DCU = '.dcu';
  { files that belong to a unit when it names them: the forms, the resource and its script }
  COMPANION_EXTENSIONS: array[0..5] of string = ('.dfm', '.fmx', '.res', '.rc', '.dcr', EXT_INC);
  KIND_NAMES: array[TUnitPlaceKind] of string = ('heading', 'uses', 'path', 'qualified', 'directive', 'project-file', 'alias', 'comment');
  MASKED_STRING = #1; { TMaskedSource puts it in the place of a literal }
  LONG_QUOTE = ''''''''; { opens and closes a literal of several lines }
  DOC_UNIT = 'dl:unit';
  GROUP_PARENT_LEVELS = 2; { a .groupproj is looked for beside the project and in two folders above }
  MS_PER_SECOND = 1000;
  JSON_INDENT = 2;

type
  { One name in code, with everything that is joined to it by dots. }
  TChain = record
    Names: TArray<string>;
    Offsets: TArray<Integer>;
    Next: Integer; { the first character behind it that is no blank }
    function Text: string;
    function StartsWith(const pName: string): Boolean;
    class function PartCount(const pName: string): Integer; static;
  end;

  { A span of comment or literal. }
  TSpan = record
    First, Last: Integer;
    IsString: Boolean;
  end;

  { One entry of a uses or contains clause. }
  TUsesEntry = record
    Chain: TChain;
    PathFirst, PathLast: Integer; { the literal behind `in`, quotes included; 0 = none }
  end;

  { One file of a closure, split up once. }
  TUnitText = class
  public
    Path: string;
    Text: string;
    Problem: string;          { why the file cannot be changed; '' = it can }
    Source: TMaskedSource;
    HeadingAt: TChain;        { the name behind `unit`; without names when the file is none }
    Uses_: TArray<TUsesEntry>;
    Chains: TArray<TChain>;   { every name in code outside the clauses }
    Spans: TArray<TSpan>;
    constructor Create(const pPath: string);
    destructor Destroy; override;
    procedure Position(pOffset: Integer; out pLine, pCol: Integer);
  end;

  TProjectOfRun = class
  public
    Dproj: string;
    DbPath: string;
    Files: TArray<string>;
    SearchPaths: TArray<string>;
    Scopes: TArray<string>;
    Aliases: TArray<TPair<string, string>>;
    Profile: TDefineProfile;
    Units: TDictionary<string, string>; { lower-case unit name -> file }
    destructor Destroy; override;
    function Meaning(const pName: string): string;
  end;

  TUnitRenamer = class // dl:ok high-response@0a9f -- one planner per run: its steps share the texts, projects and refusals of one plan
  strict private
    FRequest: TUnitRenameRequest;
    FPlan: TUnitRenamePlan;
    FProjects: TObjectList<TProjectOfRun>;
    FTexts: TObjectDictionary<string, TUnitText>;
    FStores: TDictionary<string, ISymbolStore>;
    FSeen: TDictionary<string, Boolean>;     { file|offset of a place }
    FTargets: TDictionary<string, Boolean>;  { lower-case paths of the files that move }
    FManifest: TIndexManifest;
    function TextOf(const pPath: string): TUnitText;
    function StoreOf(const pProject: TProjectOfRun): ISymbolStore;
    procedure Refuse(const pKind, pFile: string; pLine, pCol: Integer; const pWhy: string);
    procedure RefuseAt(const pKind: string; pText: TUnitText; pOffset: Integer; const pWhy: string);
    procedure AddPlace(pText: TUnitText; pOffset, pLength: Integer; const pNew: string; pKind: TUnitPlaceKind);
    procedure DeclarePages(const pDproj: string; const pFiles: TArray<string>);
    function LoadProject(const pDproj, pDb: string): TProjectOfRun;
    function FindUnit: Boolean;
    procedure TakeOwners;
    procedure ReportOthers;
    procedure TakeCompanions;
    procedure CheckNewName;
    procedure CheckLibraries;
    function ProjectsWith(const pFile: string): TArray<TProjectOfRun>;
    function IsCompiled(pText: TUnitText; pOffset, pLength: Integer; pIsDirective: Boolean): Boolean;
    function CheckBranch(pText: TUnitText; pOffset, pLength: Integer; pIsDirective: Boolean): Boolean;
    function UsesTarget(pText: TUnitText; pTake: Boolean): Boolean;
    procedure TakeUsesPath(pText: TUnitText; const pEntry: TUsesEntry);
    function BoundFile(pText: TUnitText; pOffset: Integer; const pName: string): string;
    function IsNameElsewhere(const pName: string): Boolean;
    function KindInUnit(const pName: string): string;
    procedure TakeChains(pText: TUnitText);
    procedure TakeChain(pText: TUnitText; const pChain: TChain; const pOld: string);
    procedure CheckCapture(pText: TUnitText; pHasQualified: Boolean);
    procedure TakeSpans(pText: TUnitText; pUsesIt: Boolean);
    procedure TakeDirective(pText: TUnitText; const pSpan: TSpan; pUsesIt: Boolean);
    procedure TakeFileNames(pText: TUnitText; pFrom, pTo: Integer);
    procedure TakeComment(pText: TUnitText; const pSpan: TSpan);
    procedure TakeString(pText: TUnitText; const pSpan: TSpan);
    procedure TakeProjectFile(const pDproj: string);
    function LongerUnit(pText: TUnitText; const pChain: TChain; pParts: Integer): Boolean;
    function OldNamesIn(pText: TUnitText): TArray<string>;
    function MovedName(const pFileName: string): string;
    function IsMovedFile(const pWritten, pBaseDir: string): Boolean;
    procedure CheckWritable;
    procedure SortPlaces;
  public
    constructor Create(const pRequest: TUnitRenameRequest);
    destructor Destroy; override;
    function Run: TUnitRenamePlan;
  end;

{ TChain }

function TChain.Text: string;
begin
  Result:= string.Join('.', Names);
end;

class function TChain.PartCount(const pName: string): Integer;
begin
  Result:= Length(pName.Split(['.']));
end;

function TChain.StartsWith(const pName: string): Boolean;
begin
  var Parts:= pName.Split(['.']);
  if Length(Parts) > Length(Names) then Exit(False);
  for var I:= 0 to High(Parts) do
    if not SameText(Parts[I], Names[I]) then Exit(False);
  Result:= True;
end;

{ TUnitText }

{ Reads the name at pAt with its dots. pAt is on its first character. }
function ReadChain(pSource: TMaskedSource; pAt: Integer): TChain;
begin
  Result:= Default(TChain);
  var Len:= Length(pSource.Masked);
  while True do
  begin
    var Stop:= pAt;
    while (Stop <= Len) and IsNameChar(pSource.Masked[Stop]) do Inc(Stop);
    Result.Names:= Result.Names + [Copy(pSource.Masked, pAt, Stop - pAt)];
    Result.Offsets:= Result.Offsets + [pAt];
    Result.Next:= SkipBlanks(pSource, Stop);
    if (Result.Next < 1) or (Result.Next >= Len) or (pSource.Masked[Result.Next] <> '.') then Exit;
    pAt:= SkipBlanks(pSource, Result.Next + 1);
    if (pAt > 0) and (pAt < Len) and (pSource.Masked[pAt] = '&') then Inc(pAt);
    if (pAt < 1) or (pAt > Len) or not IsNameStart(pSource.Masked[pAt]) then Exit;
  end;
end;

{ Comments and literals: where the masked text is not the text. }
function SpansOf(pSource: TMaskedSource): TArray<TSpan>;
begin
  var Found:= TList<TSpan>.Create;
  try
    var I:= 1;
    var Len:= Length(pSource.Text);
    while I <= Len do
    begin
      if pSource.Masked[I] = pSource.Text[I] then
      begin
        Inc(I);
        Continue;
      end;
      var Span:= Default(TSpan);
      Span.First:= I;
      Span.IsString:= pSource.Masked[I] = MASKED_STRING;
      var Close:= if Span.IsString then '' else if pSource.Text[I] = '{' then '}' else if pSource.Text[I] = '(' then '*)' else #10;
      if Span.IsString then
        while (I < Len) and ((pSource.Masked[I + 1] = MASKED_STRING) or (CharInSet(pSource.Text[I + 1], [#13, #10]) and (Pos(MASKED_STRING, Copy(pSource.Masked, I + 1, Length(LONG_QUOTE))) > 0)
          and pSource.Text.Substring(Span.First - 1, Length(LONG_QUOTE)).Equals(LONG_QUOTE))) do Inc(I)
      else
      begin
        var Stop:= PosEx(Close, pSource.Text, I);
        I:= if Stop = 0 then Len else Stop + Length(Close) - 1;
      end;
      Span.Last:= I;
      Found.Add(Span);
      Inc(I);
    end;
    Result:= Found.ToArray;
  finally
    Found.Free;
  end;
end;

{ The end of a literal that starts at pFrom, or 0 when there is none. }
function LiteralEnd(pSource: TMaskedSource; pFrom: Integer): Integer;
begin
  if (pFrom < 1) or (pFrom > Length(pSource.Masked)) or (pSource.Masked[pFrom] <> MASKED_STRING) then Exit(0);
  Result:= pFrom;
  while (Result < Length(pSource.Masked)) and (pSource.Masked[Result + 1] = MASKED_STRING) do Inc(Result);
end;

constructor TUnitText.Create(const pPath: string);
var
  Bytes: TBytes;
begin
  inherited Create;
  Path:= pPath;
  if TryReadSourceBytes(pPath, Bytes) then
  begin
    var FileFormat:= TTextFileFormat.Decode(Bytes, Text, pPath);
    Problem:= if FileFormat.Loses then 'its text does not give its bytes back (a stray character in a UTF-8 file)' else FileFormat.Foreign;
  end
  else
    Problem:= 'it cannot be read';
  Source:= TMaskedSource.CreateFromText(Text);
  Spans:= SpansOf(Source);
  var InPackage:= SameText(ExtractFileExt(pPath), EXT_DPK);
  var IsFirst:= True;
  var InClause:= False;
  var InRequires:= False;
  var Found:= TList<TChain>.Create;
  var Entries:= TList<TUsesEntry>.Create;
  try
    var I:= 1;
    var Before:= #0; { the last character of code before I that is no blank }
    while I <= Length(Source.Masked) do
    begin
      var C:= Source.Masked[I];
      if not IsNameStart(C) or CharInSet(Before, ['.', '&']) or ((I > 1) and (IsNameChar(Source.Masked[I - 1]) or CharInSet(Source.Masked[I - 1], ['$', '#', '&']))) then
      begin
        if C = ';' then
        begin
          InClause:= False;
          InRequires:= False;
        end;
        if not IsBlank(C) and not CharInSet(C, [#13, #10]) then Before:= C;
        Inc(I);
        Continue;
      end;
      var Chain:= ReadChain(Source, I);
      I:= Chain.Offsets[High(Chain.Offsets)] + Length(Chain.Names[High(Chain.Names)]);
      Before:= 'x';
      var Word:= if Length(Chain.Names) = 1 then Chain.Names[0] else '';
      if IsFirst and SameText(Word, 'unit') and (Chain.Next > 0) and (Chain.Next <= Length(Source.Masked)) then
      begin
        HeadingAt:= ReadChain(Source, Chain.Next);
        I:= HeadingAt.Offsets[High(HeadingAt.Offsets)] + Length(HeadingAt.Names[High(HeadingAt.Names)]);
      end
      else if SameText(Word, 'uses') or (InPackage and SameText(Word, 'contains')) then
        InClause:= True
      else if InPackage and SameText(Word, 'requires') then
        InRequires:= True
      else if InClause and SameText(Word, 'in') then
      begin
        if (Entries.Count > 0) and (LiteralEnd(Source, Chain.Next) > 0) then
        begin
          var Entry:= Entries.Last;
          Entry.PathFirst:= Chain.Next;
          Entry.PathLast:= LiteralEnd(Source, Chain.Next);
          Entries[Entries.Count - 1]:= Entry;
        end;
      end
      else if InClause then
      begin
        var Entry:= Default(TUsesEntry);
        Entry.Chain:= Chain;
        Entries.Add(Entry);
      end
      else if not InRequires then
        Found.Add(Chain);
      IsFirst:= False;
    end;
    Chains:= Found.ToArray;
    Uses_:= Entries.ToArray;
  finally
    Entries.Free;
    Found.Free;
  end;
end;

destructor TUnitText.Destroy;
begin
  Source.Free;
  inherited;
end;

procedure TUnitText.Position(pOffset: Integer; out pLine, pCol: Integer);
begin
  pLine:= Source.LineOf(pOffset);
  pCol:= pOffset - Source.Starts[pLine] + 1;
end;

{ TProjectOfRun }

destructor TProjectOfRun.Destroy;
begin
  Units.Free;
  inherited;
end;

{ The file of the project that a name in a uses clause means; '' = none of its own files. A name that a file has as written wins, then the unit scopes. }
function TProjectOfRun.Meaning(const pName: string): string;
begin
  if Units.TryGetValue(LowerCase(pName), Result) then Exit;
  for var Scope in Scopes do
    if Units.TryGetValue(LowerCase(Scope + '.' + pName), Result) then Exit;
  Result:= '';
end;

{ TUnitRenamer }

constructor TUnitRenamer.Create(const pRequest: TUnitRenameRequest);
begin
  inherited Create;
  FRequest:= pRequest;
  FProjects:= TObjectList<TProjectOfRun>.Create(True);
  FTexts:= TObjectDictionary<string, TUnitText>.Create([doOwnsValues]);
  FStores:= TDictionary<string, ISymbolStore>.Create;
  FSeen:= TDictionary<string, Boolean>.Create;
  FTargets:= TDictionary<string, Boolean>.Create;
end;

destructor TUnitRenamer.Destroy;
begin
  FTargets.Free;
  FSeen.Free;
  FStores.Free;
  FTexts.Free;
  FProjects.Free;
  inherited;
end;

function TUnitRenamer.TextOf(const pPath: string): TUnitText;
begin
  var Key:= LowerCase(pPath);
  if FTexts.TryGetValue(Key, Result) then Exit;
  Result:= TUnitText.Create(pPath);
  FTexts.Add(Key, Result);
end;

function TUnitRenamer.StoreOf(const pProject: TProjectOfRun): ISymbolStore;
begin
  if (pProject.DbPath = '') or not TFile.Exists(pProject.DbPath) then Exit(nil);
  var Key:= LowerCase(ExpandFileName(pProject.DbPath));
  if FStores.TryGetValue(Key, Result) then Exit;
  Result:= TSQLiteSymbolStore.CreateReadable(pProject.DbPath, True);
  FStores.Add(Key, Result);
end;

procedure TUnitRenamer.Refuse(const pKind, pFile: string; pLine, pCol: Integer; const pWhy: string);
begin
  var Refusal:= Default(TRenameRefusal);
  Refusal.Kind:= pKind;
  Refusal.FilePath:= pFile;
  Refusal.Line:= pLine;
  Refusal.Col:= pCol;
  Refusal.Why:= pWhy;
  FPlan.Refusals:= FPlan.Refusals + [Refusal];
end;

procedure TUnitRenamer.RefuseAt(const pKind: string; pText: TUnitText; pOffset: Integer; const pWhy: string);
var
  Line, Col: Integer;
begin
  pText.Position(pOffset, Line, Col);
  Refuse(pKind, pText.Path, Line, Col, pWhy);
end;

procedure TUnitRenamer.AddPlace(pText: TUnitText; pOffset, pLength: Integer; const pNew: string; pKind: TUnitPlaceKind);
begin
  var Place:= Default(TUnitPlace);
  Place.OldText:= Copy(pText.Text, pOffset, pLength);
  if (Place.OldText = pNew) or not FSeen.TryAdd(LowerCase(pText.Path) + '|' + pOffset.ToString, True) then Exit;
  Place.FilePath:= pText.Path;
  Place.Offset:= pOffset;
  pText.Position(pOffset, Place.Line, Place.Col);
  Place.NewText:= pNew;
  Place.Kind:= pKind;
  FPlan.Places:= FPlan.Places + [Place];
end;

{ The code pages that the project declares now, before a file of it is read: the index may be older than the setting, or not there at all. }
procedure TUnitRenamer.DeclarePages(const pDproj: string; const pFiles: TArray<string>);
begin
  var Rule:= Default(TPageRule);
  try
    var Build:= ResolveActiveBuild(pDproj, GatePlatform(pDproj, FRequest.Platform), '', True);
    Rule:= ReadPageRule(TProjectSettings.ResolveAnchor(pDproj, '', '', ''), pDproj, Build.Platform, Build.Config, '');
  except
    on E: ESettingsError do Refuse(CRefuseUnreadable, pDproj, 0, 0, E.Message);
  end;
  var Pages: TArray<TFilePage>:= nil;
  if Rule.IsDeclared then
    for var Path in pFiles do
    begin
      var Declared:= Rule.DeclaredFor(Path);
      if Declared.Page = 0 then Continue;
      var Page:= Default(TFilePage);
      Page.Path:= Path;
      Page.Page:= Declared.Page;
      Page.Origin:= Declared.Origin;
      Pages:= Pages + [Page];
    end;
  TSourcePages.SetIndex(pDproj, Rule, Pages);
end;

{ The project with the files it compiles, as `index --project` and the rename of a symbol see it. }
function TUnitRenamer.LoadProject(const pDproj, pDb: string): TProjectOfRun;
begin
  Result:= TProjectOfRun.Create;
  try
    Result.Dproj:= ExpandFileName(pDproj);
    Result.DbPath:= pDb;
    Result.Units:= TDictionary<string, string>.Create;
    var Closure:= ClosureOfProject(Result.Dproj, GatePlatform(Result.Dproj, FRequest.Platform), Result.Profile); { the branches that the check build compiles }
    DeclarePages(Result.Dproj, Closure.Files);
    Result.SearchPaths:= Closure.SearchPaths;
    var Content:= TSourceFile.ReadAllText(Result.Dproj);
    Result.Scopes:= DprojUnitScopes(Content);
    Result.Aliases:= DprojUnitAliases(Content);
    var Main:= TRegEx.Match(Content, '<MainSource>\s*([^<]+?)\s*</MainSource>', [roIgnoreCase]);
    var Sources: TArray<string>:= [ChangeFileExt(Result.Dproj, EXT_DPR), ChangeFileExt(Result.Dproj, EXT_DPK)];
    if Main.Success then
      Sources:= [ExpandFileName(TPath.Combine(ExtractFilePath(Result.Dproj), Main.Groups[1].Value))] + Sources;
    for var Path in Sources do
      if TFile.Exists(Path) then
      begin
        Result.Files:= [Path];
        Break;
      end;
    for var Path in Closure.Files do
    begin
      Result.Files:= Result.Files + [Path];
      if SameText(ExtractFileExt(Path), EXT_PAS) then
        Result.Units.TryAdd(LowerCase(TPath.GetFileNameWithoutExtension(Path)), Path);
    end;
  except
    Result.Free;
    raise;
  end;
end;

{ The unit in the primary project. }
function TUnitRenamer.FindUnit: Boolean;
begin
  Result:= False;
  var Asked:= if FRequest.UnitFile <> '' then ExtractFileName(FRequest.UnitFile) else FRequest.UnitName;
  FProjects.Add(LoadProject(FRequest.PrimaryProject, FRequest.PrimaryDb));
  var Primary:= FProjects[0];
  if FRequest.UnitFile <> '' then
  begin
    for var Path in Primary.Units.Values do
      if SameText(Path, ExpandFileName(FRequest.UnitFile)) then FPlan.UnitFile:= Path;
  end
  else if not Primary.Units.TryGetValue(LowerCase(FRequest.UnitName), FPlan.UnitFile) then
    FPlan.UnitFile:= '';
  if FPlan.UnitFile = '' then
  begin
    Refuse(CRefuseNoUnit, Primary.Dproj, 0, 0, Format('%s compiles no unit %s of its own; a program, a package and a unit of a library are not renamed',
      [ExtractFileName(Primary.Dproj), Asked]));
    Exit;
  end;
  var Heading:= TextOf(FPlan.UnitFile).HeadingAt;
  if (Heading.Names = nil) or not SameText(Heading.Text, TPath.GetFileNameWithoutExtension(FPlan.UnitFile)) then
  begin
    Refuse(CRefuseNoUnit, FPlan.UnitFile, 1, 1, 'the file does not begin with the heading of a unit that has the name of the file');
    Exit;
  end;
  FPlan.OldName:= Heading.Text;
  if FPlan.OldName = FPlan.NewName then
    Refuse(CRefuseUnitNameClash, FPlan.UnitFile, 0, 0, Format('the unit is named %s already', [FPlan.NewName]))
  else
    Result:= True;
end;

{ Every other project whose index holds the file, and every project the caller names. }
procedure TUnitRenamer.TakeOwners;
var
  Reason: string;

  function IsTaken(const pDproj: string): Boolean;
  begin
    Result:= False;
    for var Project in FProjects do Result:= Result or SameText(Project.Dproj, ExpandFileName(pDproj));
  end;

begin
  var Problem:= '';
  try
    FManifest:= TManifestIO.Load(FRequest.ExeDir, GetCurrentDir);
    Problem:= FManifest.LoadError;
  except
    on E: Exception do Problem:= E.Message;
  end;
  if Problem <> '' then
  begin
    Refuse(CRefuseOwnerUnknown, '', 0, 0, 'the manifest did not load completely, so a project may be missed: ' + Problem);
    Exit;
  end;
  var Found:= FindRenameOwners(FManifest, if FRequest.Platform <> '' then FRequest.Platform else FManifest.Settings.DefaultPlatform, FPlan.UnitFile, FRequest.PrimaryDb);
  for var Unknown in Found.Unknown do Refuse(CRefuseOwnerUnknown, FPlan.UnitFile, 0, 0, 'ownership unknown: ' + Unknown);
  for var Owner in Found.Owners do
  begin
    if Owner.Kind = okLibrary then
    begin
      Refuse(CRefuseOwnerLibrary, FPlan.UnitFile, 0, 0, 'library ' + Owner.SectionName + ': a library unit is not project code');
      Continue;
    end;
    var Dproj:= if Owner.ProjectFile = '' then '' else ChangeFileExt(ExpandFileName(Owner.ProjectFile), EXT_DPROJ);
    if (Dproj = '') or not TFile.Exists(Dproj) then
    begin
      FPlan.Notes:= FPlan.Notes + [Format('index %s holds the unit, but has no .dproj: nothing of it is changed or built', [Owner.DbPath])];
      Continue;
    end;
    var Fresh:= RefreshOwner(Owner, FRequest.Reindex, Reason);
    if (Fresh = ofUnverified) or ((Fresh = ofStale) and Assigned(FRequest.Reindex)) then
      Refuse(CRefuseOwnerUnverified, FPlan.UnitFile, 0, 0, Format('project %s: %s', [ExtractFileName(Dproj), Reason]))
    else if Fresh = ofStale then
      FPlan.Notes:= FPlan.Notes + [Format('project %s: planned on a stale index (%s); --apply brings it up to date first', [ExtractFileName(Dproj), Reason])];
    if not IsTaken(Dproj) then FProjects.Add(LoadProject(Dproj, Owner.DbPath));
  end;
  for var Named in FRequest.AlsoProjects do
  begin
    if IsTaken(Named) then Continue;
    var Project:= LoadProject(Named, '');
    FProjects.Add(Project);
    if not MatchText(FPlan.UnitFile, Project.Files) then
      Refuse(CRefuseNoUnit, Project.Dproj, 0, 0, 'the project was named, but it does not compile ' + FPlan.UnitFile);
  end;
  for var Project in FProjects do FPlan.Projects:= FPlan.Projects + [Project.Dproj];
  for var Dproj in Found.UnindexedProjects do
    if not IsTaken(Dproj) and not MatchText(Dproj, FPlan.OtherProjects) then FPlan.OtherProjects:= FPlan.OtherProjects + [Dproj];
end;

{ Projects of the project groups around that compile the unit and are not part of the run. }
procedure TUnitRenamer.ReportOthers;
begin
  var Dir:= ExtractFileDir(FProjects[0].Dproj);
  for var Level:= 0 to GROUP_PARENT_LEVELS do
  begin
    for var Group in TDirectory.GetFiles(Dir, '*.groupproj') do
    begin
      var Members:= GroupProjectFiles(Group);
      if not MatchText(FProjects[0].Dproj, Members) then Continue;
      for var Member in Members do
      begin
        if MatchText(Member, FPlan.Projects + FPlan.OtherProjects) or not SameText(ExtractFileExt(Member), EXT_DPROJ) or not TFile.Exists(Member) then Continue;
        try
          var Project:= LoadProject(Member, '');
          try
            if MatchText(FPlan.UnitFile, Project.Files) then FPlan.OtherProjects:= FPlan.OtherProjects + [Project.Dproj];
          finally
            Project.Free;
          end;
        except
          on E: Exception do
            FPlan.Notes:= FPlan.Notes + [Format('project %s of %s cannot be read, so nobody knows whether it compiles the unit: %s', [Member, ExtractFileName(Group), E.Message])];
        end;
      end;
    end;
    var Up:= ExtractFileDir(Dir);
    if (Up = Dir) or (Up = '') then Break;
    Dir:= Up;
  end;
  for var Dproj in FPlan.OtherProjects do
    FPlan.Notes:= FPlan.Notes + [Format('NOT changed: %s compiles the unit too, but has no index and was not named (--also-project)', [Dproj])];
end;

{ The file name with the new unit name when it is a file of the unit: Old.pas, Old.dfm, Old.iPhone.fmx. }
function TUnitRenamer.MovedName(const pFileName: string): string;
begin
  Result:= FPlan.NewName + pFileName.Substring(Length(FPlan.OldName));
end;

{ The .pas and every file beside it that the unit itself names, by `*` or by name. }
procedure TUnitRenamer.TakeCompanions;
var
  Move: TUnitMove;

  procedure Take(const pPath: string);
  begin
    if not FTargets.TryAdd(LowerCase(pPath), True) then Exit;
    Move.OldPath:= pPath;
    Move.NewPath:= TPath.Combine(ExtractFilePath(pPath), MovedName(ExtractFileName(pPath)));
    FPlan.Moves:= FPlan.Moves + [Move];
    if not FPlan.IsRecasing and (TFile.Exists(Move.NewPath) or TDirectory.Exists(Move.NewPath)) then
      Refuse(CRefuseUnitExists, Move.NewPath, 0, 0, 'a file with the new name exists already');
  end;

begin
  Take(FPlan.UnitFile);
  var Text:= TextOf(FPlan.UnitFile);
  var Dir:= ExtractFilePath(FPlan.UnitFile);
  var FileDirective:= TRegEx.Create('^(?:\{|\(\*)\$(?:R|RESOURCE|I|INCLUDE)\s+(.*?)(?:\}|\*\))$', [roIgnoreCase, roSingleLine]);
  for var Span in Text.Spans do
  begin
    if Span.IsString then Continue;
    var Found:= FileDirective.Match(Copy(Text.Text, Span.First, Span.Last - Span.First + 1));
    if not Found.Success then Continue;
    for var Name in Found.Groups[1].Value.Split([' ', #9, ''''], TStringSplitOptions.ExcludeEmpty) do
    begin
      var FileName:= if Name.StartsWith('*.') then FPlan.OldName + Name.Substring(1) else Name;
      if MatchText(ExtractFileExt(FileName), COMPANION_EXTENSIONS) and ExtractFileName(FileName).StartsWith(FPlan.OldName + '.', True) then
      begin
        var Path:= ExpandFileName(TPath.Combine(Dir, FileName));
        if SameText(ExtractFilePath(Path), Dir) and TFile.Exists(Path) then Take(Path);
      end;
    end;
  end;
  for var Extension in COMPANION_EXTENSIONS do
  begin
    var Beside:= Dir + FPlan.OldName + Extension;
    if TFile.Exists(Beside) and not FTargets.ContainsKey(LowerCase(Beside)) then
      FPlan.Notes:= FPlan.Notes + [Format('%s keeps its name: the unit does not name it', [Beside])];
  end;
  if TFile.Exists(Dir + FPlan.OldName + EXT_DCU) then
    FPlan.Notes:= FPlan.Notes + [Format('%s is left from an earlier build; delete it, or a forgotten reference would still find it', [Dir + FPlan.OldName + EXT_DCU])];
end;

{ Places where the new name has a meaning already. }
procedure TUnitRenamer.CheckNewName;
begin
  if FPlan.IsRecasing then Exit;
  for var Project in FProjects do
  begin
    var Other: string;
    if Project.Units.TryGetValue(LowerCase(FPlan.NewName), Other) then
      Refuse(CRefuseUnitExists, Other, 0, 0, Format('project %s compiles a unit of that name already', [ExtractFileName(Project.Dproj)]));
    for var Alias in Project.Aliases do
      if SameText(Alias.Key, FPlan.NewName) then
        Refuse(CRefuseUnitNameClash, Project.Dproj, 0, 0, Format('%s is a unit alias for %s in this project', [Alias.Key, Alias.Value]));
    for var Path in Project.Files do
    begin
      var Text:= TextOf(Path);
      for var Entry in Text.Uses_ do
      begin
        var Name:= Entry.Chain.Text;
        if SameText(Project.Meaning(Name), FPlan.UnitFile) then Continue;
        var IsHit:= SameText(Name, FPlan.NewName);
        for var Scope in Project.Scopes do
          IsHit:= IsHit or (SameText(Scope + '.' + Name, FPlan.NewName) and not Project.Units.ContainsKey(LowerCase(Name)));
        if IsHit then RefuseAt(CRefuseUnitNameClash, Text, Entry.Chain.Offsets[0], Format('%s means another unit here and would mean the renamed one', [Name]));
      end;
    end;
  end;
  CheckLibraries;
end;

{ A library unit of the new name would be hidden by the renamed one. }
procedure TUnitRenamer.CheckLibraries;
begin
  for var Library_ in FRequest.Libraries do
    for var Symbol in Library_.FindSymbolsByNameAnyCase(FPlan.NewName) do
      if Symbol.Kind = skUnit then
      begin
        Refuse(CRefuseUnitExists, Library_.GetFilePath(Symbol.FileId), 0, 0, 'a library has a unit of that name');
        Exit;
      end;
end;

function TUnitRenamer.ProjectsWith(const pFile: string): TArray<TProjectOfRun>;
begin
  Result:= nil;
  for var Project in FProjects do
    if MatchText(pFile, Project.Files) then Result:= Result + [Project];
end;

{ Whether a project of the run compiles the text at pOffset. The preprocessor keeps every byte in its place and blanks what is not compiled. A directive
  is blanked always, so a name of the same length stands in for it. }
function TUnitRenamer.IsCompiled(pText: TUnitText; pOffset, pLength: Integer; pIsDirective: Boolean): Boolean;
begin
  if not pText.Source.CondAt[pText.Source.LineOf(pOffset)] then Exit(True);
  var Bytes:= TEncoding.UTF8.GetBytes(pText.Text);
  var At:= TEncoding.UTF8.GetByteCount(Copy(pText.Text, 1, pOffset - 1));
  if pIsDirective then
    for var I:= At to At + TEncoding.UTF8.GetByteCount(Copy(pText.Text, pOffset, pLength)) - 1 do Bytes[I]:= Ord('a');
  for var Project in ProjectsWith(pText.Path) do
  begin
    var Options:= TPPOptionsDefault;
    Options.Profile:= Project.Profile;
    Options.BaseDir:= ExtractFilePath(pText.Path);
    Options.SearchPaths:= Project.SearchPaths;
    Options.IncludeMode:= 'defines-only';
    if Preprocess(Bytes, Options)[At] <> Ord(' ') then Exit(True);
  end;
  Result:= False;
end;

function TUnitRenamer.CheckBranch(pText: TUnitText; pOffset, pLength: Integer; pIsDirective: Boolean): Boolean;
begin
  Result:= IsCompiled(pText, pOffset, pLength, pIsDirective);
  if not Result then
    RefuseAt(CRefuseInactiveBranch, pText, pOffset, 'the name is in a branch of a conditional that no project of the run compiles, so no build can prove the change there');
end;

{ `Old in '..\x\Old.pas'`: the file name in the literal. }
procedure TUnitRenamer.TakeUsesPath(pText: TUnitText; const pEntry: TUsesEntry);
begin
  if pEntry.PathFirst = 0 then Exit;
  TakeFileNames(pText, pEntry.PathFirst, pEntry.PathLast);
end;

{ Whether a uses entry of the file means the unit; with pTake its places are taken. }
function TUnitRenamer.UsesTarget(pText: TUnitText; pTake: Boolean): Boolean;
begin
  Result:= SameText(pText.Path, FPlan.UnitFile);
  var Projects:= ProjectsWith(pText.Path);
  for var Entry in pText.Uses_ do
  begin
    var Name:= Entry.Chain.Text;
    var Yes:= 0;
    for var Project in Projects do
      if SameText(Project.Meaning(Name), FPlan.UnitFile) then Inc(Yes);
    if Yes = 0 then Continue;
    Result:= True;
    if not pTake then Continue;
    var First:= Entry.Chain.Offsets[0];
    var Len:= Entry.Chain.Offsets[High(Entry.Chain.Offsets)] + Length(Entry.Chain.Names[High(Entry.Chain.Names)]) - First;
    if Yes < Length(Projects) then
      RefuseAt(CRefuseUnitNameClash, pText, First, Format('%s means the unit in one project and another unit in a second one', [Name]))
    else if CheckBranch(pText, First, Len, False) then
    begin
      AddPlace(pText, First, Len, FPlan.NewName, upUses);
      TakeUsesPath(pText, Entry);
    end;
  end;
end;

{ The names that mean the unit in code of this file. The compiler knows it by the word of the uses entry only: beside `uses Orders` (with the unit scope
  Shop) a `Shop.Orders.X` does not compile, and the other way round. An include file has the entries of whoever includes it: any spelling counts. }
function TUnitRenamer.OldNamesIn(pText: TUnitText): TArray<string>;
begin
  Result:= nil;
  var Projects:= ProjectsWith(pText.Path);
  if not SameText(ExtractFileExt(pText.Path), EXT_INC) then
  begin
    if SameText(pText.Path, FPlan.UnitFile) then Result:= [FPlan.OldName];
    for var Entry in pText.Uses_ do
      for var Project in Projects do
        if SameText(Project.Meaning(Entry.Chain.Text), FPlan.UnitFile) and not MatchText(Entry.Chain.Text, Result) then Result:= Result + [Entry.Chain.Text];
    Exit;
  end;
  Result:= [FPlan.OldName];
  for var Project in Projects do
    for var Scope in Project.Scopes do
      if FPlan.OldName.StartsWith(Scope + '.', True) then
      begin
        var Short:= FPlan.OldName.Substring(Length(Scope) + 1);
        if SameText(Project.Meaning(Short), FPlan.UnitFile) and not MatchText(Short, Result) then Result:= Result + [Short];
      end;
end;

{ Whether a longer unit name fits the chain: in `A.B.C.X` the unit A.B.C wins over A.B. }
function TUnitRenamer.LongerUnit(pText: TUnitText; const pChain: TChain; pParts: Integer): Boolean;
begin
  Result:= False;
  var Name:= string.Join('.', Copy(pChain.Names, 0, pParts));
  for var I:= pParts to High(pChain.Names) - 1 do
  begin
    Name:= Name + '.' + pChain.Names[I]; // dl:ok concat-in-loop@1bb4 -- the parts of one unit name, a handful
    for var Project in ProjectsWith(pText.Path) do
      if Project.Units.ContainsKey(LowerCase(Name)) then Exit(True);
    for var Entry in pText.Uses_ do
      if SameText(Entry.Chain.Text, Name) then Exit(True);
  end;
end;

{ The file of the symbol the index has bound the name at pOffset to; '' = not bound, or the index does not know this text. }
function TUnitRenamer.BoundFile(pText: TUnitText; pOffset: Integer; const pName: string): string;
var
  Line, Col: Integer;
begin
  Result:= '';
  pText.Position(pOffset, Line, Col);
  for var Project in ProjectsWith(pText.Path) do
  begin
    var Store:= StoreOf(Project);
    if (Store = nil) or not IsFileCurrent(Store, pText.Path) then Continue;
    var Query:= TFDQuery.Create(nil);
    try
      Query.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
      Query.SQL.Text:= 'SELECT f.path FROM refs r JOIN symbols s ON s.id = r.symbol_id JOIN files f ON f.id = s.file_id ' +
        'WHERE r.file_id = :f AND r.start_line = :l AND r.start_col = :c AND r.name_text = :n COLLATE NOCASE LIMIT 1';
      Query.ParamByName('f').AsLargeInt:= Store.FindFileIdByPath(pText.Path);
      Query.ParamByName('l').AsInteger:= Line;
      Query.ParamByName('c').AsInteger:= Col;
      Query.ParamByName('n').AsWideString:= pName;
      Query.Open;
      if not Query.Eof then Exit(Query.Fields[0].AsString);
    finally
      Query.Free;
    end;
  end;
end;

{ Whether any index knows something that is no unit under this name. }
function TUnitRenamer.IsNameElsewhere(const pName: string): Boolean;

  function Knows(const pStore: ISymbolStore): Boolean;
  begin
    Result:= False;
    if pStore <> nil then
      for var Symbol in pStore.FindSymbolsByNameAnyCase(pName) do
        if Symbol.Kind <> skUnit then Exit(True);
  end;

begin
  for var Project in FProjects do
    if Knows(StoreOf(Project)) then Exit(True);
  for var Library_ in FRequest.Libraries do
    if Knows(Library_) then Exit(True);
  Result:= False;
end;

{ The kind of a unit-level name of the unit, as the index stores it; '' = the unit has none of this name. }
function TUnitRenamer.KindInUnit(const pName: string): string;
begin
  Result:= '';
  for var Project in FProjects do
  begin
    var Store:= StoreOf(Project);
    if Store = nil then Continue;
    var Query:= TFDQuery.Create(nil);
    try
      Query.Connection:= (Store as TSQLiteSymbolStore).GetConnection;
      Query.SQL.Text:= 'SELECT s.kind FROM symbols s JOIN symbols p ON p.id = s.parent_id WHERE s.file_id = :f AND s.name = :n COLLATE NOCASE AND p.kind = ''unit'' LIMIT 1';
      Query.ParamByName('f').AsLargeInt:= Store.FindFileIdByPath(FPlan.UnitFile);
      Query.ParamByName('n').AsWideString:= pName;
      Query.Open;
      if not Query.Eof then Exit(Query.Fields[0].AsString);
    finally
      Query.Free;
    end;
  end;
end;

{ One name in code that begins like the unit. }
procedure TUnitRenamer.TakeChain(pText: TUnitText; const pChain: TChain; const pOld: string); // dl:ok too-many-exit-points@63f6 -- one Exit per reason that leaves the name alone, in the order of the proof
begin
  var Parts:= pChain.PartCount(pOld);
  if Length(pChain.Names) = Parts then
  begin
    { without a member behind it: in an include file it can be a piece of a uses clause }
    if SameText(ExtractFileExt(pText.Path), EXT_INC) and (pChain.Next <= Length(pText.Text)) and CharInSet(pText.Source.Masked[pChain.Next], [',', ';']) then
      RefuseAt(CRefuseQualifier, pText, pChain.Offsets[0], 'an include file names the unit outside a uses clause of its own');
    Exit;
  end;
  if LongerUnit(pText, pChain, Parts) then Exit;
  var Member:= pChain.Names[Parts];
  var Bound:= BoundFile(pText, pChain.Offsets[Parts], Member);
  { a declaration of an include file belongs to the unit that includes it }
  var IsInclude:= SameText(ExtractFileExt(Bound), EXT_INC);
  if (Bound <> '') and not IsInclude and not SameText(Bound, FPlan.UnitFile) then Exit;
  var IsOwn:= (Bound <> '') and FTargets.ContainsKey(LowerCase(Bound));
  if not IsOwn and ((Bound = '') or IsInclude) and IsNameElsewhere(pChain.Names[0]) then
  begin
    if not IsInclude and (KindInUnit(Member) = '') then Exit; { the unit has no such name: it is the other one }
    if not SameText(BoundFile(pText, pChain.Offsets[0], pChain.Names[0]), '') then Exit;
    if CheckBranch(pText, pChain.Offsets[0], Length(pChain.Names[0]), False) then
      RefuseAt(CRefuseQualifier, pText, pChain.Offsets[0], Format('%s can be the unit, but something else has that name too and the index has not bound %s', [pOld, Member]));
    Exit;
  end;
  var First:= pChain.Offsets[0];
  var Len:= pChain.Offsets[Parts - 1] + Length(pChain.Names[Parts - 1]) - First;
  if CheckBranch(pText, First, Len, False) then AddPlace(pText, First, Len, FPlan.NewName, upQualified);
end;

procedure TUnitRenamer.TakeChains(pText: TUnitText);
begin
  var Olds:= OldNamesIn(pText);
  for var Chain in pText.Chains do
    for var Old in Olds do
      if Chain.StartsWith(Old) then
      begin
        TakeChain(pText, Chain, Old);
        Break;
      end;
end;

{ The first part of the new name, where the file says it already and means no unit by it. A use of the name in this file that a `New.X` stands beside
  could take it over; a declaration of the name on the level of the unit does not compile beside a used unit of that name, and a global of another unit
  that has a member (`Sales.Count`) would give way to the unit. }
procedure TUnitRenamer.CheckCapture(pText: TUnitText; pHasQualified: Boolean);
begin
  if FPlan.IsRecasing then Exit;
  var Head:= FPlan.NewName.Split(['.'])[0];
  for var Chain in pText.Chains do
  begin
    if not SameText(Chain.Names[0], Head) or Chain.StartsWith(FPlan.OldName) or LongerUnit(pText, Chain, 1) then Continue;
    var IsUnit:= False;
    for var Entry in pText.Uses_ do IsUnit:= IsUnit or ((Length(Chain.Names) > 1) and SameText(Entry.Chain.Text, Chain.Names[0]));
    if IsUnit then Continue;
    var IsClash:= pHasQualified or (FPlan.NewName.Contains('.') and Chain.StartsWith(FPlan.NewName));
    if not IsClash and not FPlan.NewName.Contains('.') then
      for var Project in ProjectsWith(pText.Path) do
      begin
        var Store:= StoreOf(Project);
        if Store = nil then Continue;
        for var Symbol in Store.FindSymbolsByNameAnyCase(Head) do
        begin
          var IsSeen:= (Length(Chain.Names) > 1) or SameText(Store.GetFilePath(Symbol.FileId), pText.Path);
          IsClash:= IsClash or (IsSeen and (Symbol.Kind <> skUnit) and (Symbol.ParentId > 0) and (Store.GetSymbolById(Symbol.ParentId).Kind = skUnit));
        end;
      end;
    if not IsClash then Continue;
    RefuseAt(CRefuseUnitNameClash, pText, Chain.Offsets[0], Format('%s has a meaning here already; beside a unit %s it could mean the unit', [Head, FPlan.NewName]));
    Exit;
  end;
end;

{ True when a file name as written means one of the files that move. }
function TUnitRenamer.IsMovedFile(const pWritten, pBaseDir: string): Boolean;
begin
  if not TPath.HasValidPathChars(pWritten, False) then Exit(False);
  var Path:= ExpandFileName(TPath.Combine(pBaseDir, pWritten));
  if FTargets.ContainsKey(LowerCase(Path)) then Exit(True);
  if TFile.Exists(Path) then Exit(False);
  { found through a search path, or written with a macro: the name decides }
  Result:= False;
  for var Move in FPlan.Moves do Result:= Result or SameText(ExtractFileName(Move.OldPath), ExtractFileName(pWritten));
end;

{ File names between two positions, with or without quotes. }
procedure TUnitRenamer.TakeFileNames(pText: TUnitText; pFrom, pTo: Integer);
begin
  var Dir:= ExtractFilePath(pText.Path);
  for var Found in TRegEx.Matches(Copy(pText.Text, pFrom, pTo - pFrom + 1), '''([^'']+)''|([^\s'']+)') do
  begin
    var Group:= if Found.Groups.Count > 2 then Found.Groups[2] else Found.Groups[1];
    if not IsMovedFile(Group.Value, Dir) then Continue;
    var Name:= ExtractFileName(Group.Value);
    AddPlace(pText, pFrom + Group.Index - 1 + Length(Group.Value) - Length(Name), Length(FPlan.OldName), FPlan.NewName,
      if Found.Groups.Count > 2 then upDirective else if pText.Text[pFrom] = '''' then upPath else upDirective);
  end;
end;

procedure TUnitRenamer.TakeDirective(pText: TUnitText; const pSpan: TSpan; pUsesIt: Boolean);
begin
  var Body:= Copy(pText.Text, pSpan.First, pSpan.Last - pSpan.First + 1);
  var Named:= TRegEx.Match(Body, '^(?:\{|\(\*)\$(?:R|RESOURCE|I|INCLUDE)\s+(.*?)(?:\}|\*\))$', [roIgnoreCase, roSingleLine]);
  if Named.Success then
  begin
    var Before:= Length(FPlan.Places);
    TakeFileNames(pText, pSpan.First + Named.Groups[1].Index - 1, pSpan.First + Named.Groups[1].Index + Named.Groups[1].Length - 2);
    if Length(FPlan.Places) > Before then CheckBranch(pText, pSpan.First, Length(Body), True);
    Exit;
  end;
  if not pUsesIt or not TRegEx.IsMatch(Body, '^(?:\{|\(\*)\$(?:IF|ELSEIF)\b', [roIgnoreCase]) then Exit;
  for var Old in OldNamesIn(pText) do
  begin
    var Found:= TRegEx.Match(Body, '(?<![\w.])' + TRegEx.Escape(Old) + '\s*\.', [roIgnoreCase]);
    if Found.Success then RefuseAt(CRefuseDirective, pText, pSpan.First + Found.Index - 1, 'a conditional asks for a name of the unit; change it by hand first');
  end;
end;

{ `cref="Old..."` of a documentation comment and `dl:unit Old` of a review follow the unit; other words of a comment stay. }
procedure TUnitRenamer.TakeComment(pText: TUnitText; const pSpan: TSpan);
begin
  var Body:= Copy(pText.Text, pSpan.First, pSpan.Last - pSpan.First + 1);
  if not ContainsText(Body, FPlan.OldName) then Exit;
  for var Found in TRegEx.Matches(Body, '(?:cref="(?:[A-Z]:)?|dl:unit\s+)(' + TRegEx.Escape(FPlan.OldName) + ')(?=[".\s]|$)([\w.]*)', [roIgnoreCase]) do
  begin
    var Chain:= Default(TChain);
    Chain.Names:= (FPlan.OldName + Found.Groups[2].Value.TrimRight(['.'])).Split(['.']);
    if Found.Groups[2].Value.StartsWith('.') and SameText(Copy(Body, Found.Index, Length(DOC_UNIT)), DOC_UNIT) then Continue; { a longer unit name }
    if not LongerUnit(pText, Chain, Chain.PartCount(FPlan.OldName)) then
      AddPlace(pText, pSpan.First + Found.Groups[1].Index - 1, Length(FPlan.OldName), FPlan.NewName, upComment);
  end;
end;

{ A literal that is the full name of a type of the unit is a lookup by name (FindType): it compiles either way and finds nothing afterwards. }
procedure TUnitRenamer.TakeString(pText: TUnitText; const pSpan: TSpan);
var
  Line, Col: Integer;
begin
  var Value:= Copy(pText.Text, pSpan.First + 1, pSpan.Last - pSpan.First - 1);
  for var Entry in pText.Uses_ do
    if Entry.PathFirst = pSpan.First then Exit; { the path of a unit: this one's is taken, another one's is no text }
  if not Value.StartsWith(FPlan.OldName, True) or FSeen.ContainsKey(LowerCase(pText.Path) + '|' + (pSpan.First + 1).ToString) then Exit;
  var Rest:= Value.Substring(Length(FPlan.OldName));
  if (Rest <> '') and not Rest.StartsWith('.') then Exit;
  if (Rest <> '') and MatchText(KindInUnit(Rest.Substring(1)), ['class', 'record', 'interface', 'enum', 'type', 'type_alias', 'dispinterface']) then
  begin
    RefuseAt(CRefuseNameInString, pText, pSpan.First, Format('''%s'' names a type of the unit in a text: a lookup by name would find nothing afterwards', [Value]));
    Exit;
  end;
  pText.Position(pSpan.First, Line, Col);
  FPlan.Notes:= FPlan.Notes + [Format('%s:%d:%d: the text ''%s'' stays as it is', [pText.Path, Line, Col, Value])];
end;

procedure TUnitRenamer.TakeSpans(pText: TUnitText; pUsesIt: Boolean);
begin
  for var Span in pText.Spans do
    if Span.IsString then
      TakeString(pText, Span)
    else if ((Copy(pText.Text, Span.First, Length('{$')) = '{$') or (Copy(pText.Text, Span.First, Length('(*$')) = '(*$')) then
      TakeDirective(pText, Span, pUsesIt)
    else
      TakeComment(pText, Span);
end;

{ The .dproj: every path of a file that moves, and the target of an alias. }
procedure TUnitRenamer.TakeProjectFile(const pDproj: string);
begin
  var Text:= TextOf(pDproj);
  var Dir:= ExtractFilePath(pDproj);
  for var Found in TRegEx.Matches(Text.Text, '"([^"<>\r\n]+)"|>([^<>\r\n]+)<') do
  begin
    var Group:= Found.Groups[Found.Groups.Count - 1];
    var Value:= Group.Value.Replace('&amp;', '&');
    if not ExtractFileName(Value).StartsWith(FPlan.OldName + '.', True) or not IsMovedFile(Value, Dir) then Continue;
    var Name:= ExtractFileName(Group.Value);
    AddPlace(Text, Group.Index + Length(Group.Value) - Length(Name), Length(FPlan.OldName), FPlan.NewName, upProjectFile);
  end;
  for var Setting in TRegEx.Matches(Text.Text, '<DCC_UnitAlias\b[^>]*>([^<]*)</DCC_UnitAlias>', [roIgnoreCase]) do
    for var Found in TRegEx.Matches(Setting.Groups[1].Value, '=\s*(' + TRegEx.Escape(FPlan.OldName) + ')\s*(?=;|$)', [roIgnoreCase]) do
      AddPlace(Text, Setting.Groups[1].Index + Found.Groups[1].Index - 1, Length(FPlan.OldName), FPlan.NewName, upAlias);
end;

{ Every file of the change can be read back and written. }
procedure TUnitRenamer.CheckWritable;
begin
  var Paths:= TStringList.Create(TDuplicates.dupIgnore, True, False);
  try
    for var Place in FPlan.Places do Paths.Add(Place.FilePath);
    for var Path in Paths do
      if TextOf(Path).Problem <> '' then Refuse(CRefuseUnreadable, Path, 0, 0, TextOf(Path).Problem);
    for var Move in FPlan.Moves do Paths.Add(Move.OldPath);
    for var Path in Paths do
      if TFile.Exists(Path) and (TFileAttribute.faReadOnly in TFile.GetAttributes(Path)) then
        Refuse(CRefuseReadOnly, Path, 0, 0, 'the file is read-only');
  finally
    Paths.Free;
  end;
end;

procedure TUnitRenamer.SortPlaces;
begin
  TArray.Sort<TUnitPlace>(FPlan.Places, TComparer<TUnitPlace>.Construct(
    function(const pLeft, pRight: TUnitPlace): Integer
    begin
      Result:= CompareText(pLeft.FilePath, pRight.FilePath);
      if Result = 0 then Result:= pLeft.Offset - pRight.Offset;
    end));
end;

function TUnitRenamer.Run: TUnitRenamePlan;
begin
  FPlan.NewName:= FRequest.NewName;
  var Fault:= DelphiNameFault(FPlan.NewName, True);
  if Fault <> '' then
    Refuse(CRefuseUnitNameClash, '', 0, 0, Fault)
  else if FindUnit then
  begin
    TakeOwners;
    ReportOthers;
    TakeCompanions;
    CheckNewName;
    var Done:= TDictionary<string, Boolean>.Create;
    try
      for var Project in FProjects do
        for var Path in Project.Files do
        begin
          if not Done.TryAdd(LowerCase(Path), True) then Continue;
          var Text:= TextOf(Path);
          if SameText(Path, FPlan.UnitFile) then
          begin
            var Heading:= Text.HeadingAt;
            var First:= Heading.Offsets[0];
            AddPlace(Text, First, Heading.Offsets[High(Heading.Offsets)] + Length(Heading.Names[High(Heading.Names)]) - First, FPlan.NewName, upHeading);
          end;
          var UsesIt:= UsesTarget(Text, True) or SameText(ExtractFileExt(Path), EXT_INC);
          if UsesIt then
          begin
            var Before:= Length(FPlan.Places);
            TakeChains(Text);
            CheckCapture(Text, Length(FPlan.Places) > Before);
          end;
          TakeSpans(Text, UsesIt);
        end;
    finally
      Done.Free;
    end;
    for var Dproj in FPlan.Projects do TakeProjectFile(Dproj);
    CheckWritable;
    SortPlaces;
  end;
  Result:= FPlan;
end;

function PlanUnitRename(const pRequest: TUnitRenameRequest): TUnitRenamePlan;
begin
  var Renamer:= TUnitRenamer.Create(pRequest);
  try
    Result:= Renamer.Run;
  finally
    Renamer.Free;
  end;
end;

{ TUnitRenamePlan }

function TUnitRenamePlan.IsRecasing: Boolean;
begin
  Result:= SameText(OldName, NewName);
end;

function TUnitRenamePlan.NewPathOf(const pPath: string): string;
begin
  Result:= pPath;
  for var Move in Moves do
    if SameText(Move.OldPath, pPath) then Exit(Move.NewPath);
end;

function TUnitRenamePlan.Outputs: TArray<TDfmwOutput>;

  procedure Add(const pPath: string; const pOld, pNew: TBytes);
  begin
    var Output:= Default(TDfmwOutput);
    Output.FileName:= NewPathOf(pPath);
    Output.OldBytes:= pOld;
    Output.NewBytes:= pNew;
    if Output.FileName <> pPath then Output.WasFile:= pPath;
    Result:= Result + [Output];
  end;

begin
  Result:= nil;
  var Done: TArray<string>:= nil;
  var I:= 0;
  while I <= High(Places) do
  begin
    var Path:= Places[I].FilePath;
    var Text: string;
    var Bytes:= TSourceFile.ReadAllBytes(Path);
    var Format_:= TTextFileFormat.Decode(Bytes, Text, Path);
    var Last:= I;
    while (Last < High(Places)) and SameText(Places[Last + 1].FilePath, Path) do Inc(Last);
    for var K:= Last downto I do
    begin
      if Copy(Text, Places[K].Offset, Length(Places[K].OldText)) <> Places[K].OldText then
        raise EEncodingError.CreateFmt('%s was changed since the plan was made', [Path]);
      Delete(Text, Places[K].Offset, Length(Places[K].OldText));
      Insert(Places[K].NewText, Text, Places[K].Offset);
    end;
    Add(Path, Bytes, Format_.Encode(Text, Path));
    Done:= Done + [Path];
    I:= Last + 1;
  end;
  for var Move in Moves do
    if not MatchText(Move.OldPath, Done) then
    begin
      var Same:= TSourceFile.ReadAllBytes(Move.OldPath);
      Add(Move.OldPath, Same, Same);
    end;
end;

function ApplyUnitRename(const pPlan: TUnitRenamePlan; const pOptions: TRenameGateOptions): TUnitRenameDone;
begin
  Result:= Default(TUnitRenameDone);
  var Outputs: TArray<TDfmwOutput>;
  var Kept: TKeptChange;
  try
    Outputs:= pPlan.Outputs;
    Kept:= RememberChange(Outputs);
  except
    on E: Exception do
    begin
      Result.Gate.Refusal:= CGateWriteFailed;
      Result.Gate.Detail:= 'the rewrite could not be computed or remembered: ' + E.Message + '; nothing written';
      Exit;
    end;
  end;
  var Request:= Default(TGateRequest);
  for var Output in Outputs do
  begin
    var GateFile: TGateFile;
    GateFile.Path:= Output.FileName;
    GateFile.Bytes:= Output.NewBytes;
    Result.Files:= Result.Files + [Output.FileName];
    if (Output.WasFile = '') or pPlan.IsRecasing then
      Request.Files:= Request.Files + [GateFile]
    else
    begin
      Request.NewFiles:= Request.NewFiles + [GateFile];
      Request.Removed:= Request.Removed + [Output.WasFile];
    end;
  end;
  GBuildTimeoutMs:= if pOptions.BuildTimeoutSecs <= 0 then INFINITE else Cardinal(pOptions.BuildTimeoutSecs) * MS_PER_SECOND;
  Request.Project:= ExpandFileName(pOptions.Project);
  Request.Platform:= pOptions.Platform;
  Request.Verb:= VERB;
  Request.RsVars:= if pOptions.RsVars <> '' then ExpandFileName(pOptions.RsVars) else '';
  Request.NoBackup:= True; { the undo record holds the old bytes of every file }
  Request.AlsoProjects:= Copy(pPlan.Projects, 1, Length(pPlan.Projects));
  Request.LogDir:= FreshScratchName('_build');
  Result.Gate:= ApplyGated(Request);
  try
    if not GScratchCited and TDirectory.Exists(Request.LogDir) then TDirectory.Delete(Request.LogDir, True);
  except
    on EInOutError do Writeln(ErrOutput, 'drag-lint: note: scratch not deleted: ', Request.LogDir); // a locked log must not change the result
  end;
  if not Result.Gate.Applied then
  begin
    if not Result.Gate.RollbackFailed then ForgetChange(Kept);
    Exit;
  end;
  if pPlan.IsRecasing then
    for var Move in pPlan.Moves do
      if not RenameFile(Move.OldPath, Move.NewPath) then
        Writeln(ErrOutput, 'drag-lint: note: ', Move.OldPath, ' keeps the case of its name: ', SysErrorMessage(GetLastError));
end;

function UnitRenamePreview(const pPlan: TUnitRenamePlan; const pApplyCmd: string): TRefactorPreview;
begin
  Result:= TRefactorPreview.Make(VERB, pPlan.OldName, pApplyCmd);
  if pPlan.Refusals <> nil then
  begin
    Result.Refuse('rename-not-proved', Format('%d reason(s) against it; first: %s', [Length(pPlan.Refusals), RefusalLine(pPlan.Refusals[0])]));
    Exit;
  end;
  try
    for var Output in pPlan.Outputs do
      if Output.WasFile = '' then
        PreviewAddRewrite(Result, Output.FileName, Output.NewBytes)
      else
        PreviewAddMove(Result, Output.WasFile, Output.FileName, Output.NewBytes);
  except
    on E: EEncodingError do Result.Refuse(PREVIEW_REFUSE_ENCODING_MISFIT, E.Message);
  end;
  for var Note in pPlan.Notes do
  begin
    var Line:= Default(TPreviewNote);
    Line.FilePath:= pPlan.UnitFile;
    Line.Reason:= Note;
    Result.Notes:= Result.Notes + [Line];
  end;
end;

function UnitRenameText(const pPlan: TUnitRenamePlan): string;
begin
  var Lines:= TStringList.Create;
  try
    for var Move in pPlan.Moves do Lines.Add(Format('Move: %s -> %s', [Move.OldPath, ExtractFileName(Move.NewPath)]));
    var Last:= '';
    for var Place in pPlan.Places do
    begin
      if not SameText(Last, Place.FilePath) then Lines.Add('File: ' + Place.FilePath);
      Last:= Place.FilePath;
      Lines.Add(Format('  %d:%d  %s -> %s  (%s)', [Place.Line, Place.Col, Place.OldText, Place.NewText, KIND_NAMES[Place.Kind]]));
    end;
    for var Refusal in pPlan.Refusals do Lines.Add(RefusalLine(Refusal));
    for var Note in pPlan.Notes do Lines.Add('note: ' + Note);
    if pPlan.Projects <> nil then Lines.Add('Projects that change and are built: ' + string.Join(', ', pPlan.Projects));
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

function UnitRenameJson(const pPlan: TUnitRenamePlan; pApplied: Boolean; const pError: string): string;

  function Texts(const pItems: TArray<string>): TJSONArray;
  begin
    Result:= TJSONArray.Create;
    for var Item in pItems do Result.Add(Item);
  end;

begin
  var Root:= TJSONObject.Create;
  try
    Root.AddPair('schema', SCHEMA).AddPair('unit', pPlan.OldName).AddPair('to', pPlan.NewName).AddPair('file', pPlan.UnitFile);
    Root.AddPair('proved', TJSONBool.Create(pPlan.Refusals = nil)).AddPair('applied', TJSONBool.Create(pApplied));
    if pError <> '' then Root.AddPair('error', pError);
    var Moves:= TJSONArray.Create;
    Root.AddPair('moves', Moves);
    for var Move in pPlan.Moves do Moves.AddElement(TJSONObject.Create.AddPair('from', Move.OldPath).AddPair('to', Move.NewPath));
    var Places:= TJSONArray.Create;
    Root.AddPair('places', Places);
    for var Place in pPlan.Places do
      Places.AddElement(TJSONObject.Create.AddPair('file', Place.FilePath).AddPair('line', TJSONNumber.Create(Place.Line)).AddPair('col', TJSONNumber.Create(Place.Col))
        .AddPair('old', Place.OldText).AddPair('new', Place.NewText).AddPair('kind', KIND_NAMES[Place.Kind]));
    var Refusals:= TJSONArray.Create;
    Root.AddPair('refusals', Refusals);
    for var Refusal in pPlan.Refusals do
      Refusals.AddElement(TJSONObject.Create.AddPair('kind', Refusal.Kind).AddPair('file', Refusal.FilePath).AddPair('line', TJSONNumber.Create(Refusal.Line))
        .AddPair('col', TJSONNumber.Create(Refusal.Col)).AddPair('why', Refusal.Why));
    Root.AddPair('notes', Texts(pPlan.Notes)).AddPair('projects', Texts(pPlan.Projects)).AddPair('other_projects', Texts(pPlan.OtherProjects));
    Result:= JsonDocText(Root, JSON_INDENT);
  finally
    Root.Free;
  end;
end;

end.
