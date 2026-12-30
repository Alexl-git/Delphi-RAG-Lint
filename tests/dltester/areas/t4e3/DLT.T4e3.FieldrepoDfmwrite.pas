unit DLT.T4e3.FieldrepoDfmwrite;

/// <summary>Twin of run_fieldrepo_dfmwrite.ps1 : DfmWriteTests.exe (built gated) plus repo write-dfm on the dfmwrite fixture forms and generated forms (W1..W20: dry run, selection, apply with golden bytes, round trip, convert.exe, forms built (gated, DevExpress) and loaded, removal, refusals, usage, inherited / BDE / SQL datasets, --json, lookup rewiring, by-name bindings, plan id, first field, directives, two forms); 135 checks -> 135 tests.</summary>
/// <remarks>Port of run_fieldrepo_dfmwrite.ps1 (DTEST4E slice 3): every compile goes through the dcc gate (DLT.T4e.Dcc), each check of the runner is one test (id = the runner's check name; the runner's two checks named from a variable carry the expanded name), a check after a fatal red step is red with "not reached". The engine is the lane's private copy (TDLPaths.EngineExe), always on scratch files. The runner never stops on a red check; the twin mirrors that: only a missing engine (F0 not a check) or an exception inside a step (a FATAL SetCol, a failed copy) is recorded red (ABORT) and ends the sequence. Engine output is normalised to LF lines (the runner joins PowerShell lines with LF); file texts are read raw (Latin1, CRLF kept) like the runner. The runner's -SkipUnit / -SkipForm are not set. W5 and W17c use the RAD Studio convert.exe (not a compiler, not gated). Category t4e3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fieldrepo_dfmwrite.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e3')]
  TDLT4e3FieldrepoDfmwriteTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner once and records its checks.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T4e3FieldrepoDfmwriteCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.JSON,
  System.StrUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e3.Common;

const
  CONVERT_EXE = 'C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\convert.exe'; // dl:ok hardcoded-absolute-path@05e0 -- REVIEWED 2026-12-08 DTEST4E-LINT: the RAD Studio 37.0 DFM converter the runner calls by this path
  LF = #10;
  CRLF = #13#10;
  CHECKS: array[0..134] of string = (
    'U0 the unit tests build',
    'U1 unit tests (Summary: pass=164 fail=0), none skipped',
    'R y.dlrepo restored',
    'W1a dry run without a selection: only property changes',
    'W1b a value the repository does not hold changes nothing (a new row''s VISIBLE False included)',
    'W1c hiding a field is unchecked',
    'W1d no byte written, no backup',
    'W1e a graphical row whose column the form has: nothing planned, nothing to warn',
    'W2a a lookup pulls its key in, each kind has its class',
    'W2b a field that is not selected: delete, unchecked',
    'W2c a field the code uses cannot be removed',
    'W2d a field that would be removed gets no property change',
    'W2e all: every kind but the graphical one',
    'W3a --apply: one log line per checked change (6 properties, 9 fields)',
    'W3b the DFM is the golden one, byte for byte',
    'W3c the unit is the golden one, byte for byte',
    'W3d backups hold the old bytes',
    'W3e the unit: only declarations were added',
    'W3f the DFM: only the planned changes',
    'W4a read-dfm finds no difference in a field but the two part-B FIELD_PROPS (BlobType of DESCR, Size of PRICE: written by write-dfm from the type mapping, the repository holds no FIELD_PROPS for them; 1.67 TT-1), plus the two grid columns the repository never read',
    'W4b a second write has nothing to do and writes nothing',
    'W5 convert.exe: to binary and back gives the same text',
    'W6a control: the form loads before the write',
    'W6b the written form compiles and loads, every field is published',
    'W6c kinds and properties as Delphi sees them',
    'W6d the lookup works at run time',
    'W6e the graphical columns are still there',
    'W6f control: without the declarations the same DFM does not load',
    'W7a --select removes block and declaration, nothing else',
    'W7b the form without it loads',
    'W8a a binary DFM is refused and stays the same',
    'W8b no unit: no field is added, property changes stay possible',
    'W8c a unit that does not use Data.DB',
    'W8d a unit without the form class',
    'W8e a read-only unit: nothing is written, not even the DFM',
    'W9 usage errors exit 2, failures 1, --dry-run wins; nothing written',
    'W10a a lookup without its key field is refused, a usage error',
    'W10b an inherited field: only what it states changes',
    'W10c a SELECT alias: the column behind it',
    'W10d a join has no table',
    'W10e no field is added to an inherited dataset',
    'W10f a BDE dataset, no fieldrepo.bde setting: the column field and the calc field are planned',
    'W10g a column the SELECT does not return is not added',
    'W10h a selection needs a table',
    'R z.dlrepo restored',
    'W10i lookup wiring follows the repository',
    'W10j a changed kind is unchecked',
    'W10k a property the class does not have is blocked',
    'W10l a chosen kind change rewrites FieldKind and Calculated only',
    'W10m two datasets of the lookup table: the stored LOOKUP_DATASET is taken',
    'R nolookupds.dlrepo restored',
    'W10m2 without a stored LOOKUP_DATASET: two datasets named, not guessed (1.60 rule)',
    'W10n LF line ends and an ANSI byte stay',
    'W11 --json: one object, the same change set, the plan id',
    'W12a a lookup into a join is not rewired',
    'W12b nor is any part of its wiring',
    'W12c --apply leaves it alone',
    'W12d an inherited table that does not restate TableName',
    'W12e a data module of another folder',
    'W12f a dataset in a frame is found by its qualified name: no change',
    'W12g control: a current dataset that reads another table is rewired',
    'W12h a dataset inside a frame is no new target',
    'W12i an inherited lookup that states no wiring gets none',
    'W12j a query with parameters is no new target',
    'W12k nor is a dataset bound to a master',
    'W12l a current target with parameters stays, its wiring is not changed',
    'W12m a new lookup into a query with parameters is blocked',
    'W12n control: a colon in a SQL string or comment is no parameter',
    'W12o the same in a data module',
    'W12p a frame of a module',
    'W12q control: a plain dataset of a module',
    'W12r SQL set in code: no new target',
    'W12r SQL set in code: already wired there: unchecked with the reason',
    'W12r SQL set in code: a new lookup into it is blocked',
    'W12s a SELECT over two tables: no new target',
    'W12s a SELECT over two tables: already wired there: unchecked with the reason',
    'W12s a SELECT over two tables: a new lookup into it is blocked',
    'W12t an unreadable SELECT: no new target',
    'W12t an unreadable SELECT: already wired there: unchecked with the reason',
    'W12t an unreadable SELECT: a new lookup into it is blocked',
    'W12u Filtered: no new target',
    'W12u Filtered: already wired there: unchecked with the reason',
    'W12u Filtered: a new lookup into it is blocked',
    'W12v macros: no new target',
    'W12v macros: already wired there: unchecked with the reason',
    'W12v macros: a new lookup into it is blocked',
    'W12w a WHERE: no new target',
    'W12w a WHERE: already wired there: unchecked with the reason',
    'W12w a WHERE: a new lookup into it is blocked',
    'W12x a memory table: no new target',
    'W12x a memory table: already wired there: unchecked with the reason',
    'W12x a memory table: a new lookup into it is blocked',
    'W12y an inherited dataset: no new target',
    'W12y an inherited dataset: already wired there: unchecked with the reason',
    'W12y an inherited dataset: a new lookup into it is blocked',
    'W12z control: a whole SELECT, a filter that is off',
    'W12z control: a table',
    'W20a the key and result field are written with the new dataset',
    'W20b a part that has no name blocks the wiring',
    'R nv.dlrepo restored',
    'W20c the repository does not hold the result column: blocked',
    'W20d the same for a field of the form itself',
    'W18a one part alone is refused, the missing ids are named, nothing written',
    'W18b two of three are refused',
    'W18c control: all parts together are written',
    'W18d one blocked part blocks the whole wiring',
    'R wz.dlrepo restored',
    'W19 KeyFields: wiring to a deleted field is refused, nothing written',
    'W19 KeyFields: control: deleting an unrelated field with it works',
    'W19 Expression: wiring to a deleted field is refused, nothing written',
    'W19 Expression: control: deleting an unrelated field with it works',
    'W19 a new lookup: wiring to a deleted field is refused, nothing written',
    'W19 a new lookup: control: deleting an unrelated field with it works',
    'W13a a column of a tree list binds NOTE (1.55: removed with it, run_v155_DFMWRITE2 E7), a grid QTY; OLDCOL is free',
    'W13b the result field of a lookup',
    'W13c DataField, IndexFieldNames, Expression, KeyFields, MasterFields, a SQL parameter, a grid column; Locate, Filter, IndexFieldNames, MasterFields and a string in the code that is a reference (FieldByName / Locate / a property of the list); not a word of any other string (ShowMessage), a caption, a selected column, the field of another dataset, a longer word',
    'W13d Q17: a caption (G1) and a word of a message (G1, G4) do not block; DataField (G2), FieldByName (G3) and FieldValues[] (G5) do',
    'W13e Q17 whole expression: Format inside Filter := (H1), the second literal of a concatenation (H2), ds[..] (H3), a const given to FieldByName (H4, typed H9), a SQL parameter in a later literal (H11), a nested argument (H12) BLOCK; a message with Format (H5), a caption (H6), a log line (H7), a set (H8), a const only shown (H10), a message before / after a Filter statement (H13, H14) do not',
    'W14a the same files and repository: the same plan id',
    'W14b the form changed: --select and --apply --select are refused, nothing written',
    'W14b the unit changed: --select and --apply --select are refused, nothing written',
    'R y2.dlrepo restored',
    'W14b the repository changed, the change list did not: --select and --apply --select are refused, nothing written',
    'W14b another selection: --select and --apply --select are refused, nothing written',
    'W14c no plan line: a usage error, nothing written',
    'W14d control: the plan is the same again: written',
    'W15a the first persistent field is unchecked, with a warning',
    'W15b --apply writes nothing',
    'W15c control: --select writes it',
    'W15d control: the second one is checked',
    'W16a the new declaration goes outside $IFDEF',
    'W16b no safe place: blocked',
    'W17a one form given twice is planned once',
    'W17b two forms are both written',
    'W17c the second form cannot be written: the first one stays');

var
  GWork: string;
  GSrc: string;
  GY: string;
  GDfm: string;
  GSel: string;
  GLd: string;
  GLdfm: string;
  GOther: string;
  GOneTool: string;
  GPlainTool: string;
  GNoTool: string;
  GSeq: TT4e3Seq;
  GL1: TEncoding;
  GEdit: Integer;
  GHd: string;
  GForms: string;
  GPas: string;
  GNewDfm: string;
  GNewPas: string;
  GWant: string;
  GOldDfm: string;
  GOldPas: string;
  GNd: string;
  GNdfm: string;
  GH: string;
  GWz: string;
  GMore: string;
  GWpas: string;
  GAll: TArray<string>;

// Runs the engine (merged output, LF lines).
function Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4e3.Eng(pArgs, GWork);
  Result.StdOut:= Result.StdOut.Replace(CRLF, LF);
end;

function Cat(const pA, pB: array of string): TArray<string>;
begin
  Result:= [];
  for var S: string in pA do
    Result:= Result + [S];
  for var S: string in pB do
    Result:= Result + [S];
end;

function Wd(const pMore: array of string; const pDfm, pRepo: string): TDLProcResult; overload;
begin
  Result:= Eng(Cat(['repo', 'write-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'repo-to-dfm'], pMore));
end;

function Wd(const pMore: array of string; const pDfm: string): TDLProcResult; overload;
begin
  Result:= Wd(pMore, pDfm, GY);
end;

function Wd(const pMore: array of string): TDLProcResult; overload;
begin
  Result:= Wd(pMore, GDfm, GY);
end;

function Rd(const pMore: array of string; const pDfm, pRepo: string): TDLProcResult;
begin
  Result:= Eng(Cat(['repo', 'read-dfm', '--repo', pRepo, '--dfm', pDfm, '--direction', 'dfm-to-repo'], pMore));
end;

function Has(const pR: TDLProcResult; const pText: string): Boolean;
begin
  Result:= pR.StdOut.Contains(pText);
end;

function M(const pR: TDLProcResult; const pPattern: string): Boolean;
begin
  Result:= TT4e3.Rx(pR.StdOut, pPattern);
end;

function Hash(const pFile: string): string;
begin
  Result:= TT4e3.HashOf(pFile);
end;

function Text(const pFile: string): string;
begin
  Result:= TFile.ReadAllText(pFile, GL1);
end;

procedure Put(const pFile, pText: string);
begin
  TFile.WriteAllText(pFile, pText.Replace(CRLF, LF).Replace(LF, CRLF), GL1);
end;

// "~" is a line feed and a double quote a single quote (keeps the DFM / unit texts readable).
function Nl(const pText: string): string;
begin
  Result:= pText.Replace('~', LF).Replace('"', '''');
end;

function IdOf(const pR: TDLProcResult; const pPattern: string): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.StdOut, '^\[(\d+)\] ' + pPattern, [roMultiLine, roIgnoreCase]);
  Result:= '';
  if Mt.Success then
    Result:= Mt.Groups[1].Value;
end;

function PlanOf(const pR: TDLProcResult): string;
begin
  var Mt: TMatch:= TRegEx.Match(pR.StdOut, '^# plan ([0-9a-f]{16})$', [roMultiLine, roIgnoreCase]);
  Result:= 'none';
  if Mt.Success then
    Result:= Mt.Groups[1].Value;
end;

procedure PutSel(const pFile: string; const pR: TDLProcResult; const pIds: array of string);
begin
  var Ids: string:= '';
  for var I: Integer:= 0 to High(pIds) do
    Ids:= Ids + (if I > 0 then LF else '') + pIds[I];
  TT4e3.WriteUtf8(pFile, '# plan ' + PlanOf(pR) + LF + Ids);
end;

function BackupFiles(const pDir: string): TArray<string>;
begin
  Result:= [];
  for var F: string in TDirectory.GetFiles(pDir) do
    if TRegEx.IsMatch(TPath.GetFileName(F), '\.before-write-dfm-', [roIgnoreCase]) then
      Result:= Result + [F];
end;

function Backups(const pDir: string): Integer;
begin
  Result:= Length(BackupFiles(pDir));
end;

// Sets one KEY=VALUE line of one DL_FIELDS_INFO record (the runner's SetCol); a missing record or key is the runner's FATAL.
function SetCol(const pText, pKey, pCol, pVal: string): string;
begin
  var Head: string:= '[DL_FIELDS_INFO ' + pKey + ']' + CRLF;
  var I: Integer:= pText.IndexOf(Head);
  if I < 0 then
    raise Exception.Create('FATAL: no record ' + pKey);  // dl:ok raise-bare-exception@c94e -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
  var E: Integer:= pText.IndexOf(CRLF + '[', I + Length(Head));
  if E < 0 then
    E:= Length(pText);
  var Rec: string:= pText.Substring(I, E - I);
  var New_: string:= TRegEx.Replace(Rec, '^' + pCol + '=[^\r\n]*', pCol + '=' + pVal, [roMultiLine, roIgnoreCase]);
  if (New_ = Rec) and not TRegEx.IsMatch(Rec, '^' + pCol + '=', [roMultiLine, roIgnoreCase]) then
    raise Exception.Create('FATAL: no ' + pKey + ' ' + pCol);  // dl:ok raise-bare-exception@ff0a -- REVIEWED 2026-12-08 DTEST4E-LINT: test setup failure: a plain Exception with the message is the intended verdict, no caller handles a subclass
  Result:= pText.Substring(0, I) + New_ + pText.Substring(E);
end;

// A repository with edited values: pEdit gets the backup text and returns the new one; records its "restored" check.
procedure EditRepo(const pFrom, pTo: string; pEdit: TFunc<string, string>; pIsCheck: Boolean = True);
begin
  Inc(GEdit);
  var Bk: string:= TPath.Combine(GWork, 'edit-' + IntToStr(GEdit) + '.txt');
  Eng(['repo', 'backup', '--repo', pFrom, '--out', Bk]);
  TT4e3.WriteUtf8(Bk, pEdit(TFile.ReadAllText(Bk, TEncoding.UTF8)));
  var R: TDLProcResult:= Eng(['repo', 'restore', '--repo', pTo, '--in', Bk]);
  if pIsCheck then
    GSeq.Add(R.ExitCode = 0, R.StdOut);
end;

function BuildForm(const pDir: string): string;
begin
  var B: TDLProcResult:= TT4eDcc.RunRepoBat(TDLPaths.Repo('build\_build_fieldrepo_dfmwrite_form_local.bat'), [pDir]);
  if not B.Both.Contains('BUILD_EXITCODE=0') then
  begin
    var Es: string:= '';
    var N: Integer:= 0;
    for var L: string in TT4e3.Lines(B.Both) do
      if (N < 3) and TT4e3.Rx(L, 'Error|Fatal') then  // dl:ok magic-literal@a80d -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
      begin
        Es:= Es + (if N > 0 then ' / ' else '') + L;
        Inc(N);
      end;
    Exit('BUILD FAILED ' + Es);
  end;
  Result:= TT4e3.RunExe(TPath.Combine(pDir, 'AllKindsLoad.exe'), [], GWork).StdOut.Replace(CRLF, LF).TrimRight([#10]);
end;

function NewForms(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
  for var F: string in ['uAllKinds.dfm', 'uAllKinds.pas', 'AllKindsLoad.dpr'] do
    TFile.Copy(TPath.Combine(GSrc, F), TPath.Combine(Result, F));
end;

function NewDir(const pName: string): string;
begin
  Result:= TPath.Combine(GWork, pName);
  TDirectory.CreateDirectory(Result);
end;

procedure ToConvert(const pFile, pSwitch: string);
begin
  TDLProcess.Run(CONVERT_EXE, ['-i', pSwitch, pFile], GWork);
end;

function Count(const pText, pPattern: string): Integer;
begin
  Result:= TRegEx.Matches(pText, pPattern).Count;
end;

function StateOf(const pR: TDLProcResult; const pPrefix: string; pFrom, pTo: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pFrom to pTo do
  begin
    var Mt: TMatch:= TRegEx.Match(pR.StdOut, 'delete ' + pPrefix + IntToStr(I) + ': [^\n]*\n  (BLOCKED: [^\n]*|\(unchecked\))', [roIgnoreCase]);
    if not Mt.Success then
      Result:= Result + '?'  // dl:ok concat-in-loop@f16b -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
    else if Mt.Value.Contains('BLOCKED') then
      Result:= Result + 'B'  // dl:ok concat-in-loop@86bc -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
    else
      Result:= Result + '-';  // dl:ok concat-in-loop@e461 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  end;
end;

procedure PartUnit;
begin
  TT4e3.BuildSoft(GSeq, 'build\_build_fieldrepo_dfmwrite_tests_local.bat', [GWork], 'Error: E\d+');
  var UExe: string:= TPath.Combine(GWork, 'DfmWriteTests.exe');
  var Sum: string:= '';
  var Code: Integer:= -1;
  var Fails: string:= '';
  if TFile.Exists(UExe) then
  begin
    var U: TDLProcResult:= TT4e3.RunExe(UExe, [], GWork);
    Code:= U.ExitCode;
    Sum:= TT4e3.LastLine(U.StdOut, '^Summary: ');
    for var L: string in TT4e3.Lines(U.StdOut) do
      if L.StartsWith('FAIL') then
        Fails:= Fails + L + LF;
  end;
  GSeq.Add((Code = 0) and SameText(Sum, 'Summary: pass=164 fail=0'), 'exit=' + IntToStr(Code) + ' ' + Sum + LF + Fails);
end;

procedure PartW1toW5(out pDfm, pPas, pNewDfm, pNewPas, pWant, pOldDfm, pOldPas: string; out pForms: string);  // dl:ok cyclomatic-complexity@2974, too-many-parameters@7045 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: one test method replays a whole runner scenario; splitting it would break the 1:1 map to the runner; REVIEWED 2026-12-08 DTEST4E-LINT: test twin: helper signature mirrors the runner fixture arguments
begin
  GSrc:= TDLPaths.Repo('tests\fixtures\fieldrepo\dfmwrite');
  var X: string:= TPath.Combine(GWork, 'x.dlrepo');
  var New_: string:= TPath.Combine(GWork, 'new.dlrepo');
  Eng(['repo', 'init', '--repo', New_]);
  Eng(['repo', 'seed-fb', '--ddl', TPath.Combine(GSrc, 'schema.sql'), '--repo', New_, '--apply']);
  // a repository as 2.13.0 and older seeded it: VISIBLE False in every new row and no word about it (2.13.1: DLT.V3131fields.Flow)
  EditRepo(New_, X, function(pT: string): string
    begin
      Result:= TRegEx.Replace(pT, '(visible_stated\]\r?\nMETA_VALUE=)1', '${1}0').Replace('VISIBLE=true', 'VISIBLE=false');
    end, False);
  Rd(['--apply'], TPath.Combine(GSrc, 'uFull.dfm'), X);
  // STATUS becomes a graphical column; NOTE and PRICE are edited rows with the VISIBLE False of a new row
  GY:= TPath.Combine(GWork, 'y.dlrepo');
  EditRepo(X, GY, function(pT: string): string
    begin
      Result:= SetCol(SetCol(SetCol(SetCol(SetCol(pT, 'ORDERS|STATUS', 'FIELD_KIND', '10'), 'ORDERS|STATUS', 'ISCALCULATED', 'false'),
        'ORDERS|NOTE', 'DISPLAY_WIDTH', '33'), 'ORDERS|QTY', 'VISIBLE', 'true'), 'ORDERS|PRICE', 'DISPLAY_FORMAT', '0.00');
    end);
  pForms:= NewForms('forms');
  GDfm:= TPath.Combine(pForms, 'uAllKinds.dfm');
  pDfm:= GDfm;
  pPas:= TPath.Combine(pForms, 'uAllKinds.pas');
  GHd:= Hash(pDfm);
  var Hp: string:= Hash(pPas);
  var Hr: string:= Hash(GY);
  pOldDfm:= Text(pDfm);
  pOldPas:= Text(pPas);
  var R: TDLProcResult:= Wd([]);
  GSeq.Add((R.ExitCode = 0) and M(R, 'direction repo-to-dfm, \d+ changes, 0 blocked, \d+ unchecked') and not M(R, '\] (insert|delete) ')  // dl:ok boolean-expression-complexity@805e -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and M(R, 'memOrdersQTY DisplayLabel: Qty -> It''s a quantity, \\u00E9!\n\[') and M(R, 'memOrdersNOTE Size: 40 -> 80\n')
    and M(R, 'memOrdersQTY Visible: False -> True\n\[') and M(R, 'memOrdersNOTE DisplayWidth: 40 -> 33\n'), R.StdOut);
  GSeq.Add(not M(R, 'memOrdersID ') and not M(R, 'memOrdersOLDCOL ') and not M(R, 'memTools(ID|NAME) '), R.StdOut);
  GSeq.Add(M(R, 'memOrdersNOTE Visible: True -> False\n  \(unchecked\)'), R.StdOut);
  GSeq.Add((GHd = Hash(pDfm)) and (Hp = Hash(pPas)) and (Hr = Hash(GY)) and (Backups(pForms) = 0) and Has(R, 'dry run: nothing written'), R.StdOut);
  GSeq.Add(not M(R, 'GridViewSTATUS') and not Has(R, 'graphical column'), R.StdOut);
  R:= Wd(['--dataset', 'memorders', '--names', 'TOTAL,SUMQ,BIG,TOOL,ID,QTY,NOTE,USEDCOL']);
  GSeq.Add((R.ExitCode = 0) and Has(R, 'insert uAllKinds.dfm memOrdersTOOLID:  -> TIntegerField; FieldName = ''TOOLID''')  // dl:ok boolean-expression-complexity@5816 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and Has(R, 'memOrdersTOOL:  -> TStringField; DisplayLabel = ''Tool''; FieldKind = fkLookup; FieldName = ''TOOL''; LookupDataSet = memTools; LookupKeyFields = ''ID''; LookupResultField = ''NAME''; KeyFields = ''TOOLID''; Size = 30; Lookup = True')
    and Has(R, 'memOrdersSUMQ:  -> TAggregateField;') and Has(R, 'FieldKind = fkInternalCalc') and Has(R, 'Calculated = True'), R.StdOut);
  GSeq.Add(M(R, '\] delete uAllKinds\.dfm memOrdersOLDCOL: TIntegerField; FieldName = ''OLDCOL'' -> \n  \(unchecked\)'), R.StdOut);
  var Ru: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'ID']);
  GSeq.Add(M(Ru, 'delete uAllKinds\.dfm memOrdersUSEDCOL: [^\n]*\n  BLOCKED: used in the code of the unit'), Ru.StdOut);
  GSeq.Add(M(Ru, 'update uAllKinds\.dfm memOrdersQTY DisplayLabel[^\n]*\n  BLOCKED: the field is not in the selection'), Ru.StdOut);
  var Ra: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'all']);
  GSeq.Add(M(Ra, 'insert uAllKinds\.dfm memOrdersPRICE:  -> TBCDField; FieldName = ''PRICE''; DisplayFormat = ''0\.00''; Size = 2')
    and Has(Ra, 'memOrdersWHENAT:  -> TSQLTimeStampField') and Has(Ra, 'memOrdersDESCR:  -> TMemoField') and Has(Ra, 'memOrdersFLAG:  -> TBooleanField')
    and not Has(Ra, 'memOrdersSTATUS'), Ra.StdOut);
  // ---- apply ----
  R:= Wd(['--dataset', 'memOrders', '--names', 'all', '--apply']);
  var N: Integer:= TRegEx.Matches(R.StdOut, '^replacing ', [roMultiLine]).Count;
  GSeq.Add((R.ExitCode = 0) and (N = 15) and Has(R, 'applied: 15 changes'), R.StdOut);  // dl:ok magic-literal@9563 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  pNewDfm:= Text(pDfm);
  pNewPas:= Text(pPas);
  GSeq.Add(pNewDfm = Text(TPath.Combine(GSrc, 'uAllKinds.expected.dfm')), pNewDfm);
  GSeq.Add(pNewPas = Text(TPath.Combine(GSrc, 'uAllKinds.expected.pas')), pNewPas);
  var Bk: TArray<string>:= BackupFiles(pForms);
  var BkDfm: string:= '';
  var BkPas: string:= '';
  for var B: string in Bk do
  begin
    if ContainsText(TPath.GetFileName(B), '.dfm.') then
      BkDfm:= B;
    if ContainsText(TPath.GetFileName(B), '.pas.') then
      BkPas:= B;
  end;
  GSeq.Add((Length(Bk) = 2) and (BkDfm <> '') and (BkPas <> '') and (Hash(BkDfm) = GHd) and (Hash(BkPas) = Hp), IntToStr(Length(Bk)) + ' backups');
  // independent of the golden files: take the planned lines out again
  var Keep: string:= '';
  var First: Boolean:= True;
  for var L: string in pNewPas.Split([CRLF]) do
    if not TRegEx.IsMatch(L, 'memOrders(BIG|DESCR|FLAG|PRICE|SUMQ|TOOLID|TOTAL|WHENAT|TOOL)\b', [roIgnoreCase]) then
    begin
      Keep:= Keep + (if First then '' else CRLF) + L;
      First:= False;
    end;
  GSeq.Add(Keep = pOldPas, Keep);
  var Cut: string:= TRegEx.Replace(pNewDfm, '^    object memOrders(BIG|DESCR|FLAG|PRICE|SUMQ|TOOLID|TOTAL|WHENAT|TOOL): .*?^    end\r\n', '', [roMultiLine, roSingleLine]);
  pWant:= pOldDfm.Replace('DisplayLabel = ''Qty''', 'DisplayLabel = ''It''#39''s a quantity, ''#233''!''').Replace('      Visible = False' + CRLF, '')
    .Replace('DisplayFormat = ''0''', 'DisplayFormat = ''#,##0''' + CRLF + '      EditFormat = ''0''')
    .Replace('      FieldName = ''NOTE''' + CRLF + '      Size = 40', '      DisplayWidth = 33' + CRLF + '      FieldName = ''NOTE''' + CRLF + '      Size = 80');
  GSeq.Add(Cut = pWant, Cut);
  // ---- round trip ----
  var Rr: TDLProcResult:= Rd([], pDfm, GY);
  GSeq.Add((Rr.ExitCode = 0) and Has(Rr, 'direction dfm-to-repo, 4 changes, 0 blocked, 0 unchecked')  // dl:ok boolean-expression-complexity@1dcf -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and Has(Rr, '[1] update DL_FIELDS_INFO ORDERS|DESCR FIELD_PROPS:  -> BlobType = ftMemo') and Has(Rr, '[2] update DL_FIELDS_INFO ORDERS|PRICE FIELD_PROPS:  -> Size = 2')
    and (TRegEx.Matches(Rr.StdOut, '^\[\d+\] update DL_FIELDS_INFO ', [roMultiLine]).Count = 2)
    and (TRegEx.Matches(Rr.StdOut, '^\[\d+\] insert DL_GRID_COLUMNS frmAllKinds\|GridView\|', [roMultiLine]).Count = 2)
    and Has(Rr, 'memOrders (TFDMemTable) -> ORDERS: 10 data, 1 calc, 1 lookup, 1 internal-calc, 1 aggregate'), Rr.StdOut);
  var H2: string:= Hash(pDfm);
  var H3: string:= Hash(pPas);
  var Rw: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'all', '--apply']);
  GSeq.Add((Rw.ExitCode = 0) and Has(Rw, 'applied: 0 changes') and (H2 = Hash(pDfm)) and (H3 = Hash(pPas)) and (Backups(pForms) = 2), Rw.StdOut);
  var Cd: string:= NewDir('conv');
  var ACopy: string:= TPath.Combine(Cd, 'a.dfm');
  TFile.Copy(pDfm, ACopy);
  ToConvert(ACopy, '-b');
  var FirstByte: Integer:= TFile.ReadAllBytes(ACopy)[0];
  ToConvert(ACopy, '-t');
  GSeq.Add(((FirstByte = $FF) or (FirstByte = $54)) and (Text(ACopy) = pNewDfm), 'first byte ' + IntToStr(FirstByte));  // dl:ok magic-literal@c7a2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;


procedure PartW6W7;
begin
  var Before: string:= BuildForm(NewForms('load0'));
  GSeq.Add(TT4e3.Rx(Before, 'LOADED$') and TT4e3.Rx(Before, 'columns=2,2') and (Count(Before, 'published=TRUE') = 5), Before);  // dl:ok magic-literal@2a14 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var After: string:= BuildForm(GForms);
  GSeq.Add(TT4e3.Rx(After, 'LOADED$') and (Count(After, 'published=TRUE') = 14) and not TT4e3.Rx(After, 'published=FALSE'), After);  // dl:ok magic-literal@b0dc -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  GSeq.Add(TT4e3.Rx(After, 'memOrdersQTY\|TIntegerField\|fkData\|QTY\|label=It''s a quantity, #233!\|visible=TRUE\|align=2')  // dl:ok boolean-expression-complexity@bb62 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(After, 'memOrdersTOTAL\|TFloatField\|fkCalculated') and TT4e3.Rx(After, 'memOrdersBIG\|TStringField\|fkInternalCalc\|BIG\|label=BIG\|visible=FALSE\|align=0\|size=3')
    and TT4e3.Rx(After, 'memOrdersSUMQ\|TAggregateField\|fkAggregate') and TT4e3.Rx(After, 'memOrdersNOTE\|TStringField\|fkData\|NOTE\|label=NOTE\|visible=TRUE\|align=0\|size=80')
    and TT4e3.Rx(After, 'memOrdersPRICE\|TBCDField\|fkData\|PRICE\|label=PRICE\|visible=TRUE\|align=1\|size=2'), After);
  GSeq.Add(TT4e3.Rx(After, '(?m)^lookup=Drill\r?$'), After);
  GSeq.Add(TT4e3.Rx(After, '(?m)^columns=2,2\r?$'), After);
  // negative control: the DFM alone, without the declarations, must NOT load (why the unit is written too)
  var Nc: string:= NewForms('nodecl');
  Put(TPath.Combine(Nc, 'uAllKinds.dfm'), GNewDfm);
  var Bad: string:= BuildForm(Nc);
  GSeq.Add(TT4e3.Rx(Bad, 'FAILED EClassNotFound'), Bad);
  // ---- removal ----
  var Rm: string:= NewForms('remove');
  var Rdfm: string:= TPath.Combine(Rm, 'uAllKinds.dfm');
  var R: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,USEDCOL'], Rdfm);
  var Id: string:= IdOf(R, 'delete uAllKinds\.dfm memOrdersOLDCOL');
  GSel:= TPath.Combine(GWork, 'sel.txt');
  PutSel(GSel, R, [Id]);
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,USEDCOL', '--select', GSel], Rdfm);
  GSeq.Add((Id <> '') and (R.ExitCode = 0)
    and (Text(Rdfm) = GOldDfm.Replace('    object memOrdersOLDCOL: TIntegerField' + CRLF + '      FieldName = ''OLDCOL''' + CRLF + '    end' + CRLF, ''))
    and (Text(TPath.Combine(Rm, 'uAllKinds.pas')) = GOldPas.Replace('    memOrdersOLDCOL: TIntegerField;' + CRLF, '')), R.StdOut);
  After:= BuildForm(Rm);
  GSeq.Add(TT4e3.Rx(After, 'LOADED$') and not TT4e3.Rx(After, 'OLDCOL') and (Count(After, 'published=TRUE') = 4), After);  // dl:ok magic-literal@81be -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
end;

procedure PartW8W9;
begin
  var Bd: string:= NewForms('bin');
  var Bdfm: string:= TPath.Combine(Bd, 'uAllKinds.dfm');
  ToConvert(Bdfm, '-b');
  var Hb: string:= Hash(Bdfm);
  var R: TDLProcResult:= Wd(['--apply'], Bdfm);
  GSeq.Add((Hb <> GHd) and (R.ExitCode = 1) and Has(R, 'a binary DFM is not written') and (Hb = Hash(Bdfm)) and (Backups(Bd) = 0), R.StdOut);
  GNd:= NewForms('nounit');
  GNdfm:= TPath.Combine(GNd, 'uAllKinds.dfm');
  var Npas: string:= TPath.Combine(GNd, 'uAllKinds.pas');
  TFile.Delete(Npas);
  R:= Wd(['--dataset', 'memOrders', '--names', 'all'], GNdfm);
  GSeq.Add(M(R, 'insert uAllKinds\.dfm memOrdersBIG: [^\n]*\n  BLOCKED: no unit beside the DFM') and M(R, 'update uAllKinds\.dfm memOrdersQTY DisplayLabel: [^\n]*\n\['), R.StdOut);
  Put(Npas, GOldPas.Replace('Data.DB, ', ''));
  R:= Wd(['--dataset', 'memOrders', '--names', 'all'], GNdfm);
  GSeq.Add(M(R, 'insert uAllKinds\.dfm memOrdersBIG: [^\n]*\n  BLOCKED: the interface section of the unit does not use Data\.DB'), R.StdOut);
  Put(Npas, GOldPas.Replace('TfrmAllKinds', 'TfrmOther'));
  R:= Wd(['--dataset', 'memOrders', '--names', 'all'], GNdfm);
  GSeq.Add(M(R, 'BLOCKED: uAllKinds\.pas: class TfrmAllKinds is not declared'), R.StdOut);
  Put(Npas, GOldPas);
  var H: string:= Hash(GNdfm);
  FileSetAttr(Npas, faReadOnly);
  try
    R:= Wd(['--dataset', 'memOrders', '--names', 'all', '--apply'], GNdfm);
  finally
    FileSetAttr(Npas, faNormal);
  end;
  GSeq.Add((R.ExitCode = 1) and Has(R, 'cannot be written') and (H = Hash(GNdfm)) and (Backups(GNd) = 0), R.StdOut);
  // ---- usage ----
  GH:= Hash(GNdfm);
  PutSel(GSel, Wd([], GNdfm), ['999']);
  var Codes: string:=
    IntToStr(Eng(['repo', 'write-dfm', '--repo', GY, '--dfm', GNdfm, '--apply']).ExitCode) + ',' +
    IntToStr(Eng(['repo', 'write-dfm', '--repo', GY, '--dfm', GNdfm, '--direction', 'dfm-to-repo', '--apply']).ExitCode) + ',' +
    IntToStr(Eng(['repo', 'write-dfm', '--repo', GY, '--direction', 'repo-to-dfm', '--apply']).ExitCode) + ',' +
    IntToStr(Wd(['--select', GSel], GNdfm).ExitCode) + ',' +
    IntToStr(Wd(['--names', 'ID', '--apply'], GNdfm).ExitCode) + ',' +
    IntToStr(Wd(['--dataset', 'memOrders', '--names', 'NOPE', '--apply'], GNdfm).ExitCode) + ',' +
    IntToStr(Wd(['--dataset', 'nope', '--apply'], GNdfm).ExitCode) + ',' +
    IntToStr(Wd(['--apply', '--dry-run'], GNdfm).ExitCode) + ',' +
    IntToStr(Wd(['--apply'], TPath.Combine(GNd, 'missing.dfm')).ExitCode);
  GSeq.Add((Codes = '2,2,2,2,2,2,1,0,1') and (GH = Hash(GNdfm)) and (Backups(GNd) = 0), Codes);
end;

procedure PartW10;
begin
  var R: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'all'], GNdfm);
  PutSel(GSel, R, [IdOf(R, 'insert uAllKinds\.dfm memOrdersTOOL:')]);
  R:= Wd(['--dataset', 'memOrders', '--names', 'all', '--select', GSel], GNdfm);
  GSeq.Add((R.ExitCode = 2) and M(R, 'change \d+ needs change \d+ \(select it too\)') and (GH = Hash(GNdfm)), R.StdOut);
  var Od: string:= NewDir('other');
  var Odfm: string:= TPath.Combine(Od, 'uOther.dfm');
  Put(Odfm, Nl('inherited frmOther: TfrmOther~  inherited memOrders: TFDMemTable~    UpdateOptions.UpdateTableName = "ORDERS"~    inherited memOrdersQTY: TIntegerField~'
    + '      DisplayLabel = "Mine"~      FieldName = "QTY"~    end~    inherited memOrdersNOTE: TStringField~      DisplayWidth = 5~    end~  end~'
    + '  object tblOrders: TTable~    TableName = "Orders.DB"~    object tblOrdersQTY: TIntegerField~      FieldName = "QTY"~    end~  end~'
    + '  object qryOrders: TFDQuery~    SQL.Strings = (~      "SELECT O.ID, O.QTY AS HOWMANY FROM ORDERS O")~    object qryOrdersHOWMANY: TIntegerField~      FieldName = "HOWMANY"~    end~  end~'
    + '  object qryJoin: TFDQuery~    SQL.Strings = (~      "SELECT * FROM ORDERS, TOOLS")~  end~end'));
  Put(TPath.Combine(Od, 'uOther.pas'), Nl('unit uOther;~interface~uses DB;~type~  TfrmOther = class(TfrmBase)~    tblOrders: TTable;~    tblOrdersQTY: TIntegerField;~'
    + '    qryOrders: TFDQuery;~    qryOrdersHOWMANY: TIntegerField;~    qryJoin: TFDQuery;~  end;~implementation~end.~'));
  R:= Wd([], Odfm);
  GSeq.Add(Has(R, 'memOrdersQTY DisplayLabel: Mine -> It''s a quantity') and not M(R, 'memOrdersQTY (DisplayFormat|EditFormat|Alignment)') and Has(R, '1 inherited fields not written'), R.StdOut);
  GSeq.Add(Has(R, 'qryOrdersHOWMANY DisplayFormat:  -> #,##0'), R.StdOut);
  GSeq.Add(Has(R, 'qryJoin (TFDQuery) <- UNRESOLVED (the SQL reads 2 tables)'), R.StdOut);
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID'], Odfm);
  GSeq.Add(M(R, 'insert [^\n]*memOrdersID[^\n]*\n  BLOCKED: the dataset is inherited'), R.StdOut);
  R:= Wd(['--dataset', 'tblOrders', '--names', 'ID,TOTAL'], Odfm);
  // 1.55 owner ruling 2026-11-26: BDE policy is per project (fieldrepo.bde); with no setting (full) a BDE dataset gets column fields like any other
  GSeq.Add(M(R, 'insert uOther\.dfm tblOrdersID: [^\n]*\n(?!  BLOCKED)') and M(R, 'insert uOther\.dfm tblOrdersTOTAL: [^\n]*\n(?!  BLOCKED)'), R.StdOut);
  R:= Wd(['--dataset', 'qryOrders', '--names', 'ID,QTY,PRICE'], Odfm);
  GSeq.Add(M(R, 'insert uOther\.dfm qryOrdersPRICE: [^\n]*\n  BLOCKED: the SQL does not return it')
    and M(R, 'insert uOther\.dfm qryOrdersID:  -> TIntegerField; FieldName = ''ID''\n(?!  BLOCKED)') and not M(R, 'insert uOther\.dfm qryOrdersQTY'), R.StdOut);
  R:= Wd(['--dataset', 'qryJoin', '--names', 'ID'], Odfm);
  GSeq.Add((R.ExitCode = 2) and Has(R, 'qryJoin has no table'), R.StdOut);
  var Z: string:= TPath.Combine(GWork, 'z.dlrepo');
  EditRepo(GY, Z, function(pT: string): string
    begin
      Result:= SetCol(SetCol(SetCol(pT, 'ORDERS|TOOL', 'SOURCEKEY', 'QTY'), 'ORDERS|TOTAL', 'FIELD_KIND', '1'), 'ORDERS|NOTE', 'DISPLAY_FORMAT', '0.0');
    end);
  R:= Wd([], GDfm, Z);
  GSeq.Add(M(R, 'memOrdersTOOL KeyFields: TOOLID -> QTY\n(?!  )'), R.StdOut);
  GSeq.Add(M(R, 'memOrdersTOTAL FieldKind: fkCalculated -> fkData\n  \(unchecked\)'), R.StdOut);
  GSeq.Add(M(R, 'memOrdersNOTE DisplayFormat:  -> 0\.0\n  BLOCKED: TStringField has no property DisplayFormat'), R.StdOut);
  var Kd: string:= NewForms('kind');
  var Kdfm: string:= TPath.Combine(Kd, 'uAllKinds.dfm');
  var Kpas: string:= TPath.Combine(Kd, 'uAllKinds.pas');
  Put(Kdfm, GNewDfm);
  Put(Kpas, GNewPas);
  R:= Wd([], Kdfm, Z);
  PutSel(GSel, R, [IdOf(R, 'update uAllKinds\.dfm memOrdersTOTAL FieldKind')]);
  R:= Wd(['--select', GSel], Kdfm, Z);
  var KindWant: string:= GNewDfm.Replace('      FieldKind = fkCalculated' + CRLF + '      FieldName = ''TOTAL''' + CRLF + '      DisplayFormat = ''0.00''' + CRLF + '      Calculated = True' + CRLF,
    '      FieldName = ''TOTAL''' + CRLF + '      DisplayFormat = ''0.00''' + CRLF);
  GSeq.Add((R.ExitCode = 0) and (KindWant <> GNewDfm) and (Text(Kdfm) = KindWant), R.StdOut + Text(Kdfm));
  Put(Kpas, GOldPas);
  Put(Kdfm, GOldDfm.Replace('  object Image: TImage', '  object memTools2: TFDMemTable' + CRLF + '    UpdateOptions.UpdateTableName = ''TOOLS''' + CRLF + '  end' + CRLF + '  object Image: TImage'));
  R:= Wd(['--dataset', 'memOrders', '--names', 'all'], Kdfm);
  // 1.61 FR2-FIELDS: read-dfm stored LOOKUP_DATASET = memTools (schema 7), so the stored dataset is taken, not guessed
  GSeq.Add(M(R, 'memOrdersTOOL:  -> TStringField;[^\n]*LookupDataSet = memTools;') and not M(R, 'memOrdersTOOL: [^\n]*\n  BLOCKED'), R.StdOut);
  var Nl_: string:= TPath.Combine(GWork, 'nolookupds.dlrepo');
  EditRepo(GY, Nl_, function(pT: string): string
    begin
      Result:= TRegEx.Replace(pT, '^LOOKUP_DATASET=.*\r?\n', '', [roMultiLine, roIgnoreCase]);
    end);
  R:= Wd(['--dataset', 'memOrders', '--names', 'all'], Kdfm, Nl_);
  GSeq.Add(M(R, 'memOrdersTOOL: [^\n]*\n  BLOCKED: 2 datasets read TOOLS: memTools memTools2'), R.StdOut);
  var Cafe: string:= 'Caption = ''Caf' + Char($E9) + '''';  // dl:ok magic-literal@b5e0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  var LfText: string:= GOldDfm.Replace(CRLF, LF).Replace('Caption = ''All field kinds''', Cafe);
  TFile.WriteAllText(Kdfm, LfText, GL1);
  Put(Kpas, GOldPas);
  R:= Wd(['--apply'], Kdfm);
  var LfWant: string:= GWant.Replace(CRLF, LF).Replace('Caption = ''All field kinds''', Cafe);
  GSeq.Add((R.ExitCode = 0) and (Text(Kdfm) = LfWant), R.StdOut);
  var Js: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, ['repo', 'write-dfm', '--repo', GY, '--dfm', GNdfm, '--direction', 'repo-to-dfm', '--dataset', 'memOrders', '--names', 'all', '--json'], GWork);
  var J: TJSONObject:= TT4e3.JsonObj(Js.StdOut);
  try
    GSeq.Add((J <> nil) and TRegEx.IsMatch(TT4e3.JsonStr(J, 'plan'), '^[0-9a-f]{16}$') and (TT4e3.JsonStr(J, 'changeSet.direction') = 'repo-to-dfm')  // dl:ok boolean-expression-complexity@56b0 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
      and (TT4e3.JsonStr(J, 'changeSet.count') = '16') and (TT4e3.JsonStr(J, 'applied') = '0')
      and (J.FindValue('datasets') is TJSONArray) and (TJSONArray(J.FindValue('datasets')).Count = 1), Js.StdOut);
  finally
    J.Free;
  end;
end;

procedure LookForm(const pCurrent, pDatasets: string);
begin
  Put(GLdfm, Nl('object frmLook: TfrmLook~  object qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~    object qryMainTOOLID: TIntegerField~      FieldName = "TOOLID"~    end~    object qryMainQTY: TIntegerField~      FieldName = "QTY"~    end~')
    + Nl('    object qryMainTOOL: TStringField~      FieldKind = fkLookup~      FieldName = "TOOL"~      LookupDataSet = ') + pCurrent
    + Nl('~      LookupKeyFields = "ID"~      LookupResultField = "NAME"~      KeyFields = "QTY"~      Size = 30~      Lookup = True~    end~  end~') + pDatasets + Nl('~end~'));
end;

function Unwired(const pDataset: string): Boolean;
begin
  var T: string:= Text(GLdfm);
  Result:= T.Contains('LookupDataSet = ' + pDataset + CRLF) and T.Contains(' KeyFields = ''QTY''' + CRLF) and T.Contains('LookupResultField = ''NAME''' + CRLF);
end;

function Query(const pName, pSql, pProps: string): string;
begin
  Result:= Nl('  object ' + pName + ': TFDQuery~' + pProps + '    UpdateOptions.UpdateTableName = "TOOLS"~');
  if pSql <> '' then
    Result:= Result + Nl('    SQL.Strings = (~      "' + pSql + '")~');
  Result:= Result + '  end';
end;

procedure ModForm(const pBody: string);
begin
  Put(TPath.Combine(GLd, 'uMod.dfm'), Nl('object dmMod: TdmMod~') + pBody + Nl('~end~'));
end;

procedure PartW12;
begin
  GLd:= NewDir('look');
  GLdfm:= TPath.Combine(GLd, 'uLook.dfm');
  GOneTool:= Nl('  object qryOneTool: TFDQuery~    SQL.Strings = (~      "SELECT ID, NAME FROM TOOLS WHERE ID = :ID")~  end');
  Put(TPath.Combine(GLd, 'uLook.pas'), Nl('unit uLook;~interface~uses Data.DB;~type~  TfrmLook = class(TForm)~    qryMain: TFDQuery;~  end;~implementation~end.~'));
  GPlainTool:= Nl('  object qryTools: TFDQuery~    SQL.Strings = (~      "SELECT ID, NAME, "":x &z"" AS X FROM TOOLS /* :y !z */")~  end');
  GOther:= Nl('  object qryOther: TFDQuery~    SQL.Strings = (~      "SELECT ID FROM ORDERS")~  end~');
  const FrameTools: string = '  inline Frame1: TFrame1~    object tblTools: TFDTable~      TableName = "TOOLS"~    end~  end';
  LookForm('qryToolsJoin', Nl('  object qryToolsJoin: TFDQuery~    SQL.Strings = (~      "SELECT T.ID, T.NAME FROM TOOLS T JOIN ORDERS O ON O.TOOLID = T.ID")~  end~') + GOneTool);
  var R: TDLProcResult:= Wd([], GLdfm);
  GSeq.Add(M(R, 'qryMainTOOL LookupDataSet: qryToolsJoin -> TOOLS\n  BLOCKED: the table of the current lookup dataset qryToolsJoin is not known: the SQL reads 2 tables'), R.StdOut);
  GSeq.Add(M(R, 'qryMainTOOL KeyFields: QTY -> TOOLID\n  BLOCKED: the table of') and not M(R, '-> qryOneTool'), R.StdOut);
  R:= Wd(['--apply'], GLdfm);
  GSeq.Add((R.ExitCode = 0) and TT4e3.Rx(Text(GLdfm), 'LookupDataSet = qryToolsJoin\r\n') and TT4e3.Rx(Text(GLdfm), 'KeyFields = ''QTY''\r\n'), R.StdOut);
  LookForm('tblTools', Nl('  inherited tblTools: TFDTable~    Left = 8~  end~') + GOneTool);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: tblTools -> TOOLS\n  BLOCKED: the table of the current lookup dataset tblTools is not known: no TableName'), R.StdOut);
  LookForm('dmMain.tblTools', GOneTool);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: dmMain\.tblTools -> TOOLS\n  BLOCKED: the current lookup dataset dmMain\.tblTools is not in the form'), R.StdOut);
  LookForm('Frame1.tblTools', Nl(FrameTools + '~') + GOneTool);
  R:= Wd([], GLdfm);
  GSeq.Add(not M(R, 'LookupDataSet') and M(R, 'qryMainTOOL KeyFields: QTY -> TOOLID\n(?!  )'), R.StdOut);
  LookForm('qryOther', GOther + GPlainTool);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'qryMainTOOL LookupDataSet: qryOther -> qryTools\n(?!  )') and M(R, 'qryMainTOOL KeyFields: QTY -> TOOLID\n(?!  )'), R.StdOut);
  LookForm('qryOther', GOther + Nl(FrameTools));
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: the only dataset that reads TOOLS, Frame1\.tblTools, is inside a frame'), R.StdOut);
  Put(GLdfm, Nl('inherited frmLook: TfrmLook~  inherited qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~    inherited qryMainTOOL: TStringField~      FieldKind = fkLookup~      FieldName = "TOOL"~    end~  end~')
    + GOneTool + Nl('~end~'));
  R:= Wd([], GLdfm);
  GSeq.Add((R.ExitCode = 0) and not M(R, 'LookupDataSet|KeyFields|LookupResult'), R.StdOut);
  var Param: string:= 'the only dataset that reads TOOLS, qryOneTool, has SQL parameters';
  LookForm('qryOther', GOther + GOneTool);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: ' + Param), R.StdOut);
  var Bound: string:= Nl('  object dsMain: TDataSource~    DataSet = qryMain~  end~  object tblTools: TFDTable~    MasterSource = dsMain~    TableName = "TOOLS"~  end');
  LookForm('qryOther', GOther + Bound);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: the only dataset that reads TOOLS, tblTools, is bound to a master \(MasterSource\)'), R.StdOut);
  LookForm('qryOneTool', GOneTool);
  R:= Wd([], GLdfm);
  GSeq.Add(not M(R, 'LookupDataSet:') and M(R, 'qryMainTOOL KeyFields: QTY -> TOOLID\n  BLOCKED: the current lookup dataset qryOneTool has SQL parameters'), R.StdOut);
  GNoTool:= Nl('object frmLook: TfrmLook~  object qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~    object qryMainTOOLID: TIntegerField~      FieldName = "TOOLID"~    end~  end~');
  Put(GLdfm, GNoTool + GOneTool + Nl('~end~'));
  R:= Wd(['--dataset', 'qryMain', '--names', 'TOOL'], GLdfm);
  GSeq.Add(M(R, 'insert uLook\.dfm qryMainTOOL: [^\n]*\n  BLOCKED: ' + Param), R.StdOut);
  Put(GLdfm, GNoTool + GPlainTool + Nl('~end~'));
  R:= Wd(['--dataset', 'qryMain', '--names', 'TOOL'], GLdfm);
  GSeq.Add(M(R, 'insert uLook\.dfm qryMainTOOL: [^\n]*LookupDataSet = qryTools[^\n]*\n(?!  )'), R.StdOut);
  // a data module named by the unit
  var LPasFile: string:= TPath.Combine(GLd, 'uLook.pas');
  var LPasText: string:= Text(LPasFile);
  Put(LPasFile, LPasText.Replace('uses Data.DB;', 'uses Data.DB, uMod;'));
  ModForm(GOneTool);
  LookForm('qryOther', GOther);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: the only dataset that reads TOOLS, dmMod\.qryOneTool, has SQL parameters'), R.StdOut);
  ModForm(Nl(FrameTools));
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: the only dataset that reads TOOLS, dmMod\.Frame1\.tblTools, is inside a frame'), R.StdOut);
  ModForm(GPlainTool);
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> dmMod\.qryTools\n(?!  )'), R.StdOut);
  Put(LPasFile, LPasText);
  // ---- N2: a target whose rows the DFM does not settle ----
  var SetNames: TArray<string>:= ['W12r SQL set in code', 'W12s a SELECT over two tables', 'W12t an unreadable SELECT', 'W12u Filtered', 'W12v macros', 'W12w a WHERE', 'W12x a memory table', 'W12y an inherited dataset'];
  var SetBodies: TArray<string>:= [
    Query('qryCode', '', ''),
    Query('qryCode', 'SELECT T.ID, T.NAME FROM TOOLS T JOIN ORDERS O ON O.TOOLID = T.ID', ''),
    Query('qryCode', 'SELECT ID, NAME FROM TOOLS UNION SELECT ID, NAME FROM TOOLS', ''),
    Query('qryCode', 'SELECT ID, NAME FROM TOOLS', Nl('    Filter = "ID > 1"~    Filtered = True~')),
    Query('qryCode', 'SELECT ID, NAME FROM TOOLS &COND', ''),
    Query('qryCode', 'SELECT ID, NAME FROM TOOLS WHERE ID > 1', ''),
    Nl('  object qryCode: TFDMemTable~    UpdateOptions.UpdateTableName = "TOOLS"~  end'),
    Nl('  inherited qryCode: TFDTable~    TableName = "TOOLS"~  end')];
  var SetReasons: TArray<string>:= ['has no SELECT in the DFM', 'has a SELECT that does not read TOOLS alone', 'has a SELECT that is not understood', 'is filtered',
    'has SQL macros', 'has a SELECT that may not return all rows \(WHERE\)', 'has no SELECT in the DFM', 'is inherited'];
  for var I: Integer:= 0 to High(SetNames) do
  begin
    LookForm('qryOther', GOther + SetBodies[I]);
    R:= Wd(['--apply'], GLdfm);
    GSeq.Add(M(R, 'LookupDataSet: qryOther -> TOOLS\n  BLOCKED: the only dataset that reads TOOLS, qryCode, ' + SetReasons[I]) and Has(R, 'applied: ') and Unwired('qryOther'), R.StdOut);
    LookForm('qryCode', SetBodies[I]);
    R:= Wd(['--apply'], GLdfm);
    GSeq.Add(M(R, 'qryMainTOOL KeyFields: QTY -> TOOLID\n  \(unchecked\)')
      and M(R, 'warning: uLook\.dfm qryMainTOOL: the lookup changes are unchecked: the current lookup dataset qryCode ' + SetReasons[I]) and Has(R, 'applied: ') and Unwired('qryCode'), R.StdOut);
    Put(GLdfm, GNoTool + SetBodies[I] + Nl('~end~'));
    R:= Wd(['--dataset', 'qryMain', '--names', 'TOOL'], GLdfm);
    GSeq.Add(M(R, 'insert uLook\.dfm qryMainTOOL: [^\n]*\n  BLOCKED: the only dataset that reads TOOLS, qryCode, ' + SetReasons[I]), R.StdOut);
  end;
  LookForm('qryOther', GOther + Query('qryCode', 'SELECT ID, NAME FROM TOOLS ORDER BY NAME', Nl('    Filter = "ID > 1"~')));
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> qryCode\n(?!  )') and not M(R, 'unchecked:'), R.StdOut);
  LookForm('qryOther', GOther + Nl('  object tblTools: TFDTable~    TableName = "TOOLS"~  end'));
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> tblTools\n(?!  )'), R.StdOut);
end;

procedure InheritedLook(const pTools: string);
begin
  Put(GLdfm, Nl('inherited frmLook: TfrmLook~  inherited qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~') + pTools
    + Nl('    inherited qryMainTOOL: TStringField~      FieldKind = fkLookup~      FieldName = "TOOL"~      LookupDataSet = qryOther~    end~  end~') + GOther + GPlainTool + Nl('~end~'));
end;

procedure WireForm;
begin
  LookForm('qryTools', GPlainTool);
  Put(GLdfm, Text(GLdfm).Replace('    object qryMainTOOL:', GMore + Nl('    object qryMainSUMQ: TAggregateField~      FieldName = "SUMQ"~      Expression = "SUM(QTY)"~    end~    object qryMainTOOL:')));
end;

procedure Both(const pPattern: string);
begin
  var R: TDLProcResult:= Wd(GAll, GLdfm, GWz);
  var W: string:= IdOf(R, pPattern);
  var Dx: string:= IdOf(R, 'delete uLook\.dfm qryMainXCOL');
  var Dy: string:= IdOf(R, 'delete uLook\.dfm qryMainYCOL');
  var H: string:= Hash(GLdfm);
  var PasFile: string:= TPath.Combine(GLd, 'uLook.pas');
  var Hp2: string:= Hash(PasFile);
  var N: Integer:= Backups(GLd);
  PutSel(GSel, R, [W, Dx]);
  var X1: TDLProcResult:= Wd(Cat(GAll, ['--select', GSel]), GLdfm, GWz);
  GSeq.Add((W <> '') and (Dx <> '') and (X1.ExitCode = 2) and M(X1, 'deletes qryMainXCOL, but the form would still name ''XCOL'': ') and (H = Hash(GLdfm))  // dl:ok boolean-expression-complexity@596d -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and (Hp2 = Hash(PasFile)) and (N = Backups(GLd)), R.StdOut + X1.StdOut);
  PutSel(GSel, R, [W, Dy]);
  X1:= Wd(Cat(GAll, ['--select', GSel]), GLdfm, GWz);
  GSeq.Add((Dy <> '') and (X1.ExitCode = 0) and Has(X1, 'applied: 2 changes') and not TT4e3.Rx(Text(GLdfm), 'YCOL')
    and TT4e3.Rx(Text(GLdfm), 'XCOL'), X1.StdOut);
  Put(PasFile, GWpas);
end;

procedure PartW20W18W19;
begin
  var ToolId: string:= Nl('    inherited qryMainTOOLID: TIntegerField~      FieldName = "TOOLID"~    end~');
  // ---- N3: an inherited lookup that states only its dataset ----
  InheritedLook(ToolId);
  var R: TDLProcResult:= Wd(['--apply'], GLdfm);
  var T: string:= Text(GLdfm);
  GSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 4 changes') and TT4e3.Rx(T, 'LookupDataSet = qryTools\r\n') and TT4e3.Rx(T, 'LookupKeyFields = ''ID''\r\n')  // dl:ok boolean-expression-complexity@6515 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    and TT4e3.Rx(T, 'LookupResultField = ''NAME''\r\n') and TT4e3.Rx(T, ' KeyFields = ''TOOLID''\r\n'), R.StdOut + T);
  InheritedLook('');
  var H: string:= Hash(GLdfm);
  R:= Wd(['--apply'], GLdfm);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> qryTools\n  BLOCKED: part of a lookup wiring that is blocked') and Has(R, 'qryMain has no field for ORDERS.TOOLID') and (H = Hash(GLdfm)), R.StdOut);
  var Nv: string:= TPath.Combine(GWork, 'nv.dlrepo');
  EditRepo(GY, Nv, function(pT: string): string
    begin
      Result:= SetCol(pT, 'ORDERS|TOOL', 'DESTVALUE', '');
    end);
  InheritedLook(ToolId);
  H:= Hash(GLdfm);
  R:= Wd(['--apply'], GLdfm, Nv);
  GSeq.Add(M(R, 'LookupDataSet: qryOther -> qryTools\n  BLOCKED: part of') and M(R, 'LookupResultField: [^\n]*\n  BLOCKED: the repository does not hold it') and (H = Hash(GLdfm)), R.StdOut);
  LookForm('qryOther', GOther + GPlainTool);
  R:= Wd(['--apply'], GLdfm, Nv);
  GSeq.Add(M(R, 'LookupResultField: NAME -> \n  BLOCKED: the repository does not hold it') and Unwired('qryOther'), R.StdOut);
  // ---- one wiring, one change ----
  LookForm('qryOther', GOther + GPlainTool);
  Put(GLdfm, Text(GLdfm).Replace('LookupResultField = ''NAME''', 'LookupResultField = ''ID'''));
  R:= Wd([], GLdfm);
  var Parts: TArray<string>:= ['KeyFields', 'LookupDataSet', 'LookupResultField'];
  var Wire: TArray<string>:= [];
  for var P: string in Parts do
    Wire:= Wire + [IdOf(R, 'update uLook\.dfm qryMainTOOL ' + P + ':')];
  H:= Hash(GLdfm);
  var Bad: string:= '';
  for var I: Integer:= 0 to 2 do
  begin
    PutSel(GSel, R, [Wire[I]]);
    var X1: TDLProcResult:= Wd(['--select', GSel], GLdfm);
    var Miss: string:= '';
    for var K: Integer:= 0 to 2 do
      if Wire[K] <> Wire[I] then
        Miss:= Miss + (if Miss <> '' then ', ' else '') + Wire[K];
    if (X1.ExitCode <> 2) or not Has(X1, 'change ' + Wire[I] + ' needs changes ' + Miss + ' (select them too)') or (H <> Hash(GLdfm)) then
      Bad:= Bad + X1.StdOut;  // dl:ok concat-in-loop@9982 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  end;
  GSeq.Add((Wire[0] <> '') and (Wire[1] <> '') and (Wire[2] <> '') and (Bad = ''), Wire[0] + ' ' + Wire[1] + ' ' + Wire[2] + Bad + R.StdOut);
  H:= Hash(GLdfm);
  PutSel(GSel, R, [Wire[0], Wire[1]]);
  var X2: TDLProcResult:= Wd(['--select', GSel], GLdfm);
  GSeq.Add((X2.ExitCode = 2) and Has(X2, 'needs change ' + Wire[2] + ' (select it too)') and (H = Hash(GLdfm)), X2.StdOut);
  PutSel(GSel, R, Wire);
  X2:= Wd(['--select', GSel], GLdfm);
  var Wired: string:= Text(GLdfm);
  GSeq.Add((X2.ExitCode = 0) and Has(X2, 'applied: 3 changes') and TT4e3.Rx(Wired, 'LookupDataSet = qryTools\r\n') and TT4e3.Rx(Wired, 'LookupResultField = ''NAME''')
    and TT4e3.Rx(Wired, ' KeyFields = ''TOOLID'''), X2.StdOut + Wired);
  LookForm('qryOther', GOther + Nl('  object qryTools: TFDQuery~    SQL.Strings = (~      "SELECT ID, NAME FROM TOOLS")~    object qryToolsID: TIntegerField~      FieldName = "ID"~    end~  end'));
  Put(GLdfm, Text(GLdfm).Replace('LookupResultField = ''NAME''', 'LookupResultField = ''ID'''));
  R:= Wd([], GLdfm);
  GSeq.Add(M(R, 'LookupResultField: ID -> NAME\n  BLOCKED: qryTools has no field for TOOLS\.NAME') and M(R, 'LookupDataSet: qryOther -> qryTools\n  BLOCKED: part of a lookup wiring that is blocked \(change \d+\)')
    and M(R, 'KeyFields: QTY -> TOOLID\n  BLOCKED: part of a lookup wiring that is blocked'), R.StdOut);
  // ---- a field wired and deleted in one selection ----
  GWz:= TPath.Combine(GWork, 'wz.dlrepo');
  EditRepo(GY, GWz, function(pT: string): string
    begin
      Result:= SetCol(pT, 'ORDERS|TOOL', 'SOURCEKEY', 'XCOL').Replace('|SUM(QTY)', '|SUM(XCOL)');
    end);
  GAll:= ['--dataset', 'qryMain', '--names', 'all'];
  GMore:= Nl('    object qryMainXCOL: TIntegerField~      FieldName = "XCOL"~    end~    object qryMainYCOL: TIntegerField~      FieldName = "YCOL"~    end~');
  var PasFile: string:= TPath.Combine(GLd, 'uLook.pas');
  Put(PasFile, Nl('unit uLook;~interface~uses Data.DB;~type~  TfrmLook = class(TForm)~    qryMain: TFDQuery;~    qryMainXCOL: TIntegerField;~    qryMainYCOL: TIntegerField;~  end;~implementation~end.~'));
  GWpas:= Text(PasFile);
  WireForm;
  Both('update uLook\.dfm qryMainTOOL KeyFields: QTY -> XCOL');
  WireForm;
  Both('update uLook\.dfm qryMainSUMQ Expression: SUM\(QTY\) -> SUM\(XCOL\)');
  Put(GLdfm, GNoTool.Replace('    object qryMainTOOLID', GMore + '    object qryMainTOOLID') + GPlainTool + Nl('~end~'));
  Both('insert uLook\.dfm qryMainTOOL:');
end;

procedure PartW13;
begin
  // ---- M1: by-name bindings ----
  var R: TDLProcResult:= Wd(['--dataset', 'memOrders', '--names', 'ID'], GNdfm);
  GSeq.Add(M(R, 'delete uAllKinds\.dfm TreeNOTE: [^\n]*\n  \(unchecked\)\n\[\d+\] delete uAllKinds\.dfm memOrdersNOTE: [^\n]*\n  \(unchecked\)')
    and M(R, 'delete uAllKinds\.dfm memOrdersQTY: [^\n]*\n  BLOCKED: its grid item GridViewQTY cannot be removed: used in the DFM')
    and M(R, 'delete uAllKinds\.dfm memOrdersOLDCOL: [^\n]*\n  \(unchecked\)'), R.StdOut);
  R:= Wd(['--dataset', 'memTools', '--names', 'ID'], GDfm);
  GSeq.Add(M(R, 'delete uAllKinds\.dfm memToolsNAME: [^\n]*\n  BLOCKED: the DFM names ''NAME'': memOrdersTOOL\.LookupResultField'), R.StdOut);
  var Bd2: string:= NewDir('bind');
  var Bdf: string:= TPath.Combine(Bd2, 'uBind.dfm');
  var Fields: string:= '';
  for var I: Integer:= 1 to 16 do  // dl:ok magic-literal@75c2 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Fields:= Fields + Nl('    object qryMainF' + IntToStr(I) + ': TIntegerField~      FieldName = "F' + IntToStr(I) + '"~    end~');  // dl:ok concat-in-loop@9e63 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Put(Bdf, Nl('object frmBind: TfrmBind~  object dsMain: TDataSource~    DataSet = qryMain~  end~  object Edit: TDBEdit~    DataField = "F1"~    DataSource = dsMain~  end~  object Lbl: TLabel~    Caption = "F7"~  end~')
    + Nl('  object Grid: TDBGrid~    Columns = <~      item~        Expanded = False~        FieldName = "F9"~        Title.Caption = "F8"~      end>~  end~')
    + Nl('  object qryMain: TFDQuery~    IndexFieldNames = "F2:D;ID"~    UpdateOptions.UpdateTableName = "ORDERS"~    object qryMainID: TIntegerField~      FieldName = "ID"~    end~') + Fields
    + Nl('    object qryMainSUM: TAggregateField~      FieldName = "SUM"~      Expression = "SUM(F3)"~    end~    object qryMainLK: TStringField~      FieldKind = fkLookup~      FieldName = "LK"~      LookupDataSet = qryDet~      LookupKeyFields = "A;B"~      LookupResultField = "C"~      KeyFields = "ID;F4"~    end~  end~')
    + Nl('  object qryDet: TFDQuery~    MasterSource = dsMain~    MasterFields = "ID;F5"~    SQL.Strings = (~      "SELECT F8, X FROM DET"~      "WHERE Y = :F6")~    object qryDetF7: TIntegerField~      FieldName = "F7"~      Origin = "F12"~    end~  end~end~'));
  Put(TPath.Combine(Bd2, 'uBind.pas'), Nl('unit uBind;~interface~uses Data.DB;~type~  TfrmBind = class(TForm)~  end;~implementation~procedure P;~begin~  Q.Locate("ID;F10", V, []);~  ShowMessage("F11 is a word of a text");~'
    + '  Q.Filter := "F13 > 1";~  Q.IndexFieldNames := "F14:D";~  Q.MasterFields := "A;F15";~  S := "F16X, XF16";~end;~end.~'));
  R:= Wd(['--dataset', 'qryMain', '--names', 'ID'], Bdf);
  var State: string:= StateOf(R, 'uBind\.dfm qryMainF', 1, 16);
  GSeq.Add(State = 'BBBBBB--BB--BBB-', State + LF + R.StdOut);
  // Q17 B (owner 2026-11-26): only REAL references block a field delete -- a caption in the DFM or a word of a message in the code does not
  var Q: string:= NewDir('q17');
  var Qdfm: string:= TPath.Combine(Q, 'uQ.dfm');
  Put(Qdfm, Nl('object frmQ: TfrmQ~  object dsMain: TDataSource~    DataSet = qryMain~  end~  object Lbl: TLabel~    Caption = "G1"~  end~  object Edit: TDBEdit~    DataField = "G2"~    DataSource = dsMain~  end~')
    + Nl('  object qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~    object qryMainID: TIntegerField~      FieldName = "ID"~    end~    object qryMainG1: TIntegerField~      FieldName = "G1"~    end~    object qryMainG2: TIntegerField~      FieldName = "G2"~    end~')
    + Nl('    object qryMainG3: TIntegerField~      FieldName = "G3"~    end~    object qryMainG4: TIntegerField~      FieldName = "G4"~    end~    object qryMainG5: TIntegerField~      FieldName = "G5"~    end~  end~end~'));
  Put(TPath.Combine(Q, 'uQ.pas'), Nl('unit uQ;~interface~uses Data.DB;~type~  TfrmQ = class(TForm)~  end;~implementation~procedure P;~begin~  ShowMessage("G1 is a caption, G4 a word");~'
    + '  V := qryMain.FieldByName("G3").AsInteger;~  V := qryMain.FieldValues["G5"];~end;~end.~'));
  R:= Wd(['--dataset', 'qryMain', '--names', 'ID'], Qdfm);
  State:= StateOf(R, 'uQ\.dfm qryMainG', 1, 5);
  GSeq.Add(State = '-BB-B', State + LF + R.StdOut);
  // REVFIX (1.55 final review #6): the whole expression counts, not only a literal directly after := or directly inside the call
  var Q2: string:= NewDir('q17b');
  var Q2dfm: string:= TPath.Combine(Q2, 'uQ.dfm');
  var Hf: string:= '';
  for var I: Integer:= 1 to 14 do  // dl:ok magic-literal@3d86 -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
    Hf:= Hf + Nl('    object qryMainH' + IntToStr(I) + ': TIntegerField~      FieldName = "H' + IntToStr(I) + '"~    end~');  // dl:ok concat-in-loop@5a81 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin builds a small fixture text; a TStringBuilder would hide the runner line-by-line shape
  Put(Q2dfm, Nl('object frmQ: TfrmQ~  object qryMain: TFDQuery~    UpdateOptions.UpdateTableName = "ORDERS"~    object qryMainID: TIntegerField~      FieldName = "ID"~    end~') + Hf + Nl('  end~end~'));
  Put(TPath.Combine(Q2, 'uQ.pas'), Nl('unit uQ;~interface~uses Data.DB;~type~  TfrmQ = class(TForm)~  end;~implementation~const~  C_H4 = "H4";~  C_H9: string = "H9";~  C_H10 = "H10";~procedure P;~begin~')
    + Nl('  Q.Filter := Format("H1 > %d", [N]);~  Q.IndexFieldNames := "A;" + "H2";~  V := qryMain["H3"];~  V := qryMain.FieldByName(C_H4).AsInteger;~')
    + Nl('  ShowMessage(Format("H5 is %s", ["H5"]));~  Lbl.Caption := "H6";~  Log("H7" + " and " + qryMain.FieldByName("ID").AsString);~  if S in ["H8", "x"] then~    Exit;~')
    + Nl('  V := qryMain.FieldByName(C_H9).AsInteger;~  ShowMessage(C_H10);~  Q.SQL.Text := "SELECT 1 FROM T " + "WHERE A = :H11";~  V := qryMain.FieldByName(Format("%s", ["H12"])).AsInteger;~')
    + Nl('  if Ask("H13?") then~    Q.Filter := "A = 1";~  Q.Filter := "A = 1";~  ShowMessage("H14");~end;~end.~'));
  R:= Wd(['--dataset', 'qryMain', '--names', 'ID'], Q2dfm);
  State:= StateOf(R, 'uQ\.dfm qryMainH', 1, 14);
  GSeq.Add(State = 'BBBB----B-BB--', State + LF + R.StdOut);
end;

procedure PartW14;
begin
  // ---- M2: the plan id ----
  var Pd: string:= NewForms('plan');
  var Pdfm: string:= TPath.Combine(Pd, 'uAllKinds.dfm');
  var Ppas: string:= TPath.Combine(Pd, 'uAllKinds.pas');
  var Names: TArray<string>:= ['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,USEDCOL'];
  var R: TDLProcResult:= Wd(Names, Pdfm);
  var Again: TDLProcResult:= Wd(Names, Pdfm);
  var Id: string:= IdOf(R, 'delete uAllKinds\.dfm memOrdersOLDCOL');
  GSeq.Add((PlanOf(R) = PlanOf(Again)) and (PlanOf(R) <> 'none'), R.StdOut);
  PutSel(GSel, R, [Id]);
  var Refused: TProc<string, TArray<string>, string>:=
    procedure(pWhat: string; pMore: TArray<string>; pRepo: string)
    begin
      var H1: string:= Hash(Pdfm);
      var H2: string:= Hash(Ppas);
      var X1: TDLProcResult:= Wd(Cat(pMore, ['--select', GSel]), Pdfm, pRepo);
      var X2: TDLProcResult:= Wd(Cat(pMore, ['--apply', '--select', GSel]), Pdfm, pRepo);
      GSeq.Add((X1.ExitCode = 1) and (X2.ExitCode = 1) and M(X1, 'the plan is now') and (H1 = Hash(Pdfm)) and (H2 = Hash(Ppas)) and (Backups(Pd) = 0), X1.StdOut + X2.StdOut + pWhat);  // dl:ok boolean-expression-complexity@36ab -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: a long and/or chain is the runner assertion transcribed one-to-one
    end;
  Put(Pdfm, GOldDfm.Replace('''All field kinds''', '''All the field kinds'''));
  Refused('the form changed', Names, GY);
  Put(Pdfm, GOldDfm);
  Put(Ppas, GOldPas + '{ }' + CRLF);
  Refused('the unit changed', Names, GY);
  Put(Ppas, GOldPas);
  var Y2: string:= TPath.Combine(GWork, 'y2.dlrepo');
  EditRepo(GY, Y2, function(pT: string): string
    begin
      Result:= SetCol(pT, 'ORDERS|PRICE', 'DISPLAY_LABEL', 'Cost');
    end);
  Refused('the repository changed, the change list did not', Names, Y2);
  Refused('another selection', ['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE'], GY);
  TT4e3.WriteUtf8(GSel, Id);
  var H: string:= Hash(Pdfm);
  R:= Wd(Cat(Names, ['--select', GSel]), Pdfm);
  GSeq.Add((R.ExitCode = 2) and Has(R, 'has no line') and (H = Hash(Pdfm)) and (Backups(Pd) = 0), R.StdOut);
  PutSel(GSel, Again, [Id]);
  R:= Wd(Cat(Names, ['--apply', '--select', GSel]), Pdfm);
  GSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 1 changes') and not TT4e3.Rx(Text(Pdfm), 'OLDCOL'), R.StdOut);
end;

procedure PartW15toW17;
begin
  // ---- M3: the first persistent field ----
  var Fd: string:= NewDir('first');
  var Fdfm: string:= TPath.Combine(Fd, 'uFirst.dfm');
  Put(Fdfm, Nl('object frmFirst: TfrmFirst~  object qryPlain: TFDQuery~    SQL.Strings = (~      "SELECT ID, QTY FROM ORDERS")~  end~end~'));
  Put(TPath.Combine(Fd, 'uFirst.pas'), Nl('unit uFirst;~interface~uses Data.DB;~type~  TfrmFirst = class(TForm)~    qryPlain: TFDQuery;~  end;~implementation~end.~'));
  var H: string:= Hash(Fdfm);
  var R: TDLProcResult:= Wd(['--dataset', 'qryPlain', '--names', 'ID'], Fdfm);
  GSeq.Add(M(R, 'insert uFirst\.dfm qryPlainID: [^\n]*\n  \(unchecked\)') and M(R, 'warning: uFirst\.dfm qryPlain: has no persistent field\. .*vanish'), R.StdOut);
  PutSel(GSel, R, [IdOf(R, 'insert uFirst\.dfm qryPlainID')]);
  var Ra: TDLProcResult:= Wd(['--dataset', 'qryPlain', '--names', 'ID', '--apply'], Fdfm);
  GSeq.Add(Has(Ra, 'applied: 0 changes') and (H = Hash(Fdfm)), Ra.StdOut);
  Ra:= Wd(['--dataset', 'qryPlain', '--names', 'ID', '--select', GSel], Fdfm);
  GSeq.Add(Has(Ra, 'applied: 1 changes') and TT4e3.Rx(Text(Fdfm), 'object qryPlainID: TIntegerField'), Ra.StdOut);
  R:= Wd(['--dataset', 'qryPlain', '--names', 'ID,QTY'], Fdfm);
  GSeq.Add(M(R, 'insert uFirst\.dfm qryPlainQTY: [^\n]*\n(?!  )'), R.StdOut);
  // ---- M4: directives ----
  var Cd2: string:= NewForms('cond');
  var Cdfm: string:= TPath.Combine(Cd2, 'uAllKinds.dfm');
  var Cpas: string:= TPath.Combine(Cd2, 'uAllKinds.pas');
  var Used: string:= '    memOrdersUSEDCOL: TIntegerField;' + CRLF;
  var Demo: string:= GOldPas.Replace(Used, '    {$IFDEF DEMO}' + CRLF + Used + '    {$ENDIF}' + CRLF);
  Put(Cpas, Demo);
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,OLDCOL,USEDCOL,FLAG', '--apply'], Cdfm);
  GSeq.Add((R.ExitCode = 0) and (Text(Cpas) = Demo.Replace('    memOrdersOLDCOL: TIntegerField;' + CRLF, '    memOrdersOLDCOL: TIntegerField;' + CRLF + '    memOrdersFLAG: TBooleanField;' + CRLF)), Text(Cpas));
  Put(Cdfm, GOldDfm);
  Put(Cpas, GOldPas.Replace('TfrmAllKinds = class(TForm)', 'TfrmAllKinds = class(TForm) {$IFNDEF X}').Replace('  private' + CRLF, '  {$ENDIF}' + CRLF + '  private' + CRLF));
  R:= Wd(['--dataset', 'memOrders', '--names', 'ID,QTY,NOTE,OLDCOL,USEDCOL,FLAG'], Cdfm);
  GSeq.Add(M(R, 'insert uAllKinds\.dfm memOrdersFLAG: [^\n]*\n  BLOCKED: uAllKinds\.pas: no place to declare'), R.StdOut);
  // ---- two forms ----
  var T1: string:= NewForms('two1');
  var T2: string:= NewForms('two2');
  var F1: string:= TPath.Combine(T1, 'uAllKinds.dfm');
  var F2: string:= TPath.Combine(T2, 'uAllKinds.dfm');
  R:= Wd(['--apply'], F1 + ';' + F1);
  GSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 6 changes') and (Text(F1) = GWant), R.StdOut);
  Put(F1, GOldDfm);
  R:= Wd(['--apply'], F1 + ';' + F2);
  GSeq.Add((R.ExitCode = 0) and Has(R, 'applied: 12 changes') and (Text(F1) = GWant) and (Text(F2) = GWant), R.StdOut);
  Put(F1, GOldDfm);
  ToConvert(F2, '-b');
  var N1: Integer:= Backups(T1);
  R:= Wd(['--apply'], F1 + ';' + F2);
  GSeq.Add((R.ExitCode = 1) and (Text(F1) = GOldDfm) and (Backups(T1) = N1), R.StdOut);
end;

procedure Run(pSeq: TT4e3Seq; const pWork: string);
begin
  GSeq:= pSeq;
  GWork:= pWork;
  GSel:= TPath.Combine(pWork, 'sel.txt');
  GEdit:= 0;
  try
    if not ((TDLPaths.EngineExe <> '') and TFile.Exists(TDLPaths.EngineExe)) then
    begin
      pSeq.Add(False, 'engine exe not found', True);
      Exit;
    end;
    PartUnit;
    PartW1toW5(GDfm, GPas, GNewDfm, GNewPas, GWant, GOldDfm, GOldPas, GForms);
    PartW6W7;
    PartW8W9;
    PartW10;
    PartW12;
    PartW20W18W19;
    PartW13;
    PartW14;
    PartW15toW17;
  except
    on E: Exception do
      pSeq.Add(False, 'ABORT: ' + E.Message, True);
  end;
end;

procedure Execute(pRec: TC4Rec);
begin
  var Fx: TC4Fx:= TC4Fx.Create('t4e3fieldrepodfmwrite');
  var Seq: TT4e3Seq:= TT4e3Seq.Create(pRec, CHECKS);
  try
    Run(Seq, Fx.Work);
  finally
    Seq.Free;
    Fx.Free;
  end;
end;

procedure TDLT4e3FieldrepoDfmwriteTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  Execute(FRec);
end;

procedure TDLT4e3FieldrepoDfmwriteTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e3FieldrepoDfmwriteTest.T4e3FieldrepoDfmwriteCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  GL1:= TEncoding.GetEncoding(28591);  // dl:ok magic-literal@63ba, large-magic-number@63ba -- REVIEWED 2026-12-08 DTEST4E-LINT: test expectation value (count, size, limit or code page) of the checked runner scenario
  TC4Registry.Add('T4e3FieldrepoDfmwriteCheck', CHECKS);
  TDUnitX.RegisterTestFixture(TDLT4e3FieldrepoDfmwriteTest);

finalization
  GL1.Free;

end.

