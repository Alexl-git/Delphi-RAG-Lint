unit DLT.V240ps2405.V164R1Repodfm;

// positive-control: repo-caption-drift
// positive-control: repo-grid-column-unknown-field
// positive-control: repo-persistent-field-unknown
// positive-control: repo-required-not-honoured
// positive-control: repo-size-drift
// positive-control: repo-update-table-drift

/// <summary>Twin of run_v164_R1_repodfm.ps1 (1.64 lane R1 REPO-DFM): the six DFM-side field repository rules (A1 repo-caption-drift, A2
/// repo-grid-column-unknown-field, A3 repo-persistent-field-unknown, A4 repo-required-not-honoured, A5 repo-size-drift, A14 repo-update-table-drift) on
/// tests\fixtures\repo-dfm\form1 through tests\V164RepoDfmTests.exe: per rule the trigger set and its DFM position (A*), nine well-formed findings (F1),
/// --rule narrowing (N1), repository edits that remove or add findings (P1-P7), the real engine's lint-all default config (L1-L4), the CheckProject
/// gate (G1-G3) and silence without a repository (S1).</summary>
/// <remarks>All 33 checks of the runner, one test case each (the ids are the runner's messages). The repository is built by tests\V164RepoFactsTests.exe
/// (build-repo); a missing exe fails the test, as the runner's exit 2. PATH carries the engine folder so the test exes find sqlite3.dll. Only a scratch
/// folder is written. Category v240ps2405. The six positive-control markers above make this unit the own positive-control runner of the six rules
/// (t4ds4 fpc_ownrunner.txt).</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_v164_R1_repodfm.ps1 twin.</summary>
  [TestFixture]
  [Category('v240ps2405')]
  TDLV240ps2405V164R1RepodfmTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V164R1RepodfmCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 600000;
  RCD = 'repo-caption-drift';
  RGC = 'repo-grid-column-unknown-field';
  RPF = 'repo-persistent-field-unknown';
  RRQ = 'repo-required-not-honoured';
  RSZ = 'repo-size-drift';
  RUT = 'repo-update-table-drift';
  CFindingTab = 'finding'#9;
  CIds: array[0..32] of string = ('T0 fixture indexed', 'T1 repository found',
    'A1 caption drift: field label and column caption (CODE excepted, REGION / QTY same, ID label = field name)',
    'A2 grid column unknown: unread NEWCOL and recorded BADCOL (ORDER_NO / NOTAB / QTY / REF known)',
    'A3 persistent field unknown: GONE (CALCX calculated, lookups, unresolved datasets silent)',
    'A4 required not honoured: NAME (ID has a sequence, REGION Required, CODE nullable)',
    'A5 size drift: field Size 20 vs 40 and column MaxLength 10 vs 12 (CODE, REGION, REFOK equal)',
    'A14 update table drift: qryBad (CUSTOMER vs grid ORDERS); qryOrders ORDERS, qryCust no grid rows silent',
    'A1 position: DisplayLabel line of qryCustNAME', 'A1 position: Caption line of the column', 'A2 position: DataBinding.FieldName line',
    'A3 position: FieldName line', 'A4 position: Required absent -> the component line', 'A5 position: Size line', 'A5 position: Properties.MaxLength line',
    'A14 position: UpdateTableName line', 'F1 nine findings, each with the dfm file and a message', 'N1 --rule narrows to one rule',
    'P1 A1: repository label = the DFM label -> qryCustNAME gone; CODE (exception moved away) now drifts', 'P2 A4: NAME nullable in the repository -> no finding',
    'P3 A5: CHAR_LENGTH 20 = Size 20 -> only the column REF remains', 'P4 A3: CODE is gone from the repository -> qryCustCODE is now unknown too',
    'P5 A2: QTY is gone from the repository -> the QTY column is unknown too', 'P6 A14: no DL_DATASETS_INFO row for ORDERS -> silent',
    'P7 A14: qryOrders UpdateTableName INVOICE vs grid rows ORDERS -> a second finding appears',
    'L1 plain lint-all: 0 findings of the three OFF repo DFM rules', 'L2 plain lint-all: repo-size-drift (ON) still reports its 2 findings',
    'L3 lint-all --enable repo-caption-drift: it reports (positive control for L1)',
    'L4 lint-all --rule repo-update-table-drift: an OFF rule named by --rule reports',
    'G1 CheckProject, default config: only the three ON rules are computed (size 2, caption 2, grid-column as found), none of the three OFF rules',
    'G2 CheckProject --enable repo-caption-drift: caption drift (2) + size drift (2)',
    'G3 CheckProject --rule repo-update-table-drift: the OFF rule named by --rule is computed, nothing else',
    'S1 no repository configured: silent (facts nil, no finding)');

type
  /// <summary>One indexed copy of the fixture: the folder, its DB and the index exit code.</summary>
  TCase = record
    Dir: string;
    Db: string;
    Rc: Integer;
  end;

  /// <summary>One finding line of the test exe: finding, rule, file, line, col, endcol, component, message.</summary>
  TFind = record
    Rule: string;
    Line: Integer;
    Col: Integer;
    EndCol: Integer;
    Comp: string;
  end;

/// <summary>Runs a test exe with the engine folder first on PATH (sqlite3.dll); stdout and stderr lines, the runner's Run.</summary>
function RunTool(const pTool: string; const pArgs: array of string): TArray<string>;
begin
  var OldPath: string:= GetEnvironmentVariable('PATH');
  SetEnvironmentVariable('PATH', PChar(string.Join(';', [ExtractFileDir(TT3.Exe), OldPath])));
  try
    Result:= TDLProcess.Run(pTool, pArgs, '', CTimeoutMs).Both.Replace(#13#10, #10).Split([#10]);
  finally
    SetEnvironmentVariable('PATH', PChar(OldPath));
  end;
end;

/// <summary>The finding lines of one rule (the runner's Found).</summary>
function Found(const pLines: TArray<string>; const pRule: string): TArray<TFind>;
begin
  Result:= nil;
  for var L: string in pLines do
    if L.StartsWith(CFindingTab + pRule + #9) then
    begin
      var F: TArray<string>:= L.Split([#9]);
      var R: TFind;
      R.Rule:= F[1];
      R.Line:= StrToInt(F[3]);
      R.Col:= StrToInt(F[4]);
      R.EndCol:= StrToInt(F[5]);
      R.Comp:= F[6];
      Result:= Result + [R];
    end;
end;

/// <summary>The components of the findings, sorted case-insensitively and comma-joined (the runner's Names).</summary>
function Names(const pF: TArray<TFind>): string;
begin
  var L: TList<string>:= TList<string>.Create(TIStringComparer.Ordinal);
  try
    for var F: TFind in pF do
      L.Add(F.Comp);
    L.Sort;
    Result:= string.Join(',', L.ToArray);
  finally
    L.Free;
  end;
end;

/// <summary>1-based line of `object pComp` (pProp empty) or of its pProp line before the next end / object; -1 when absent (the runner's DfmLineOf).</summary>
function DfmLineOf(const pDfm, pComp, pProp: string): Integer;
begin
  Result:= -1;
  var Lines: TArray<string>:= TFile.ReadAllLines(pDfm);
  var InComp: Boolean:= False;
  for var I: Integer:= 0 to High(Lines) do
  begin
    if TRegEx.IsMatch(Lines[I], '^\s*object ' + pComp + '\b', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@ca70 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
    begin
      InComp:= True;
      if pProp = '' then
        Exit(I + 1);
      Continue;
    end;
    if InComp and TRegEx.IsMatch(Lines[I], '^\s*' + TRegEx.Escape(pProp) + ' = ', [roIgnoreCase]) then
      Exit(I + 1);
    if InComp and TRegEx.IsMatch(Lines[I], '^\s*(end|object )', [roIgnoreCase]) then  // dl:ok regex-created-in-loop@ff40 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
      Exit(-1);
  end;
end;

/// <summary>Number of finding lines of any rule (the runner's CountFindings).</summary>
function CountFindings(const pLines: TArray<string>): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L.StartsWith(CFindingTab) then
      Inc(Result);
end;

/// <summary>Number of lines equal (case-sensitively) to pText.</summary>
function CountEq(const pLines: TArray<string>; const pText: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if L = pText then
      Inc(Result);
end;

/// <summary>Copies the fixture (repo.spec through pFrom -> pTo replacements), indexes it and, with pWithConfig, writes the project config and builds the
/// repository (the runner's Setup).</summary>
function Setup(pFx: TC4Fx; const pName: string; const pFrom, pTo: array of string; pWithConfig: Boolean; const pBuilder: string): TCase;
begin
  pFx.CopyFixture('tests\fixtures\repo-dfm\form1', pName);
  Result.Dir:= pFx.P(pName);
  Result.Db:= pFx.P(pName + '.sqlite');
  if Length(pFrom) > 0 then
  begin
    var Sp: string:= TPath.Combine(Result.Dir, 'repo.spec');
    var Txt: string:= TFile.ReadAllText(Sp, TEncoding.ASCII);
    for var I: Integer:= 0 to Min(High(pFrom), High(pTo)) do
      Txt:= Txt.Replace(pFrom[I], pTo[I]);
    TFile.WriteAllText(Sp, Txt, TEncoding.ASCII);
  end;
  Result.Rc:= TTwinKit.Eng(pFx, ['index', Result.Dir, '--db', Result.Db]).ExitCode;
  if pWithConfig then
  begin
    TDirectory.CreateDirectory(TPath.Combine(Result.Dir, '_D-RAG'));
    TFile.WriteAllText(TPath.Combine(Result.Dir, '_D-RAG\drag-lint-project.json'), '{ "fieldRepository": "repo.dlrepo" }', TEncoding.ASCII);
    var Tmp: string:= pFx.P(pName + '-tmp.dlrepo');
    RunTool(pBuilder, ['build-repo', Tmp, TPath.Combine(Result.Dir, 'repo.spec')]);
    TFile.Move(Tmp, TPath.Combine(Result.Dir, 'repo.dlrepo'));
  end;
end;

/// <summary>The test exe's lint of one case, optionally narrowed by --rule (the runner's Lint).</summary>
function Lint(const pTester: string; const pCase: TCase; const pRule: string = ''): TArray<string>;
begin
  var Args: TArray<string>:= ['lint', pCase.Db, '--project', TPath.Combine(pCase.Dir, 'RepoLint.dproj')];
  if pRule <> '' then
    Args:= Args + ['--rule', pRule];
  Result:= RunTool(pTester, Args);
end;

/// <summary>The runner's CheckAt: exactly one finding on pComp, on the DFM line of pProp, with a column span.</summary>
function AtOk(const pF: TArray<TFind>; const pComp, pProp, pDfm: string; out pDetail: string): Boolean;
begin
  var Want: Integer:= DfmLineOf(pDfm, pComp, pProp);
  var Hits: TArray<TFind>:= nil;
  var Shown: string:= '';
  for var F: TFind in pF do
    if F.Comp = pComp then
    begin
      Hits:= Hits + [F];
      Shown:= Shown + (if Shown = '' then '' else ';') + Format('%d:%d-%d', [F.Line, F.Col, F.EndCol]);  // dl:ok concat-in-loop@d8c6 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: builds a short fixture or diagnostic string from a handful of items
    end;
  pDetail:= 'want line ' + IntToStr(Want) + ' got ' + Shown;
  Result:= (Length(Hits) = 1) and (Want > 0) and (Hits[0].Line = Want) and (Hits[0].Col > 0) and (Hits[0].EndCol > Hits[0].Col);
end;

/// <summary>Rule ids of the engine's lint-all --json without the two engine notes (the runner's LintAll).</summary>
function LintAll(pFx: TC4Fx; const pCase: TCase; const pExtra: array of string): TArray<string>;
begin
  Result:= nil;
  var Args: TArray<string>:= ['lint-all', '--db', pCase.Db, '--project', TPath.Combine(pCase.Dir, 'RepoLint.dproj')];
  for var E: string in pExtra do
    Args:= Args + [E];
  Args:= Args + ['--json'];
  var Txt: string:= TTwinKit.Eng(pFx, Args).StdOut;
  var I: Integer:= Txt.IndexOf('[');
  if I < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(I));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
      begin
        var R: string:= V.GetValue<string>('rule', '');
        if (R <> 'library-rules-not-run') and (R <> 'shared-unit-checks-withheld') then
          Result:= Result + [R];
      end;
  finally
    J.Free;
  end;
end;

/// <summary>How many entries equal pRule.</summary>
function CountOf(const pList: TArray<string>; const pRule: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if S = pRule then
      Inc(Result);
end;

procedure TDLV240ps2405V164R1RepodfmTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1V164R1RepodfmCheck');
  var Tester: string:= TDLPaths.Repo('tests\V164RepoDfmTests.exe');
  var Builder: string:= TDLPaths.Repo('tests\V164RepoFactsTests.exe');
  for var P: string in [Tester, Builder] do
    if not TFile.Exists(P) then
      raise EFileNotFoundException.Create('missing: ' + P + ' -- "tests\battery.bat prepare" builds it');
  var Fx: TC4Fx:= TC4Fx.Create('r1');
  try
    var D: string;
    var T: TCase:= Setup(Fx, 't', [], [], True, Builder);
    FRec.Add(CIds[0], T.Rc = 0, 'rc=' + IntToStr(T.Rc));
    var All: TArray<string>:= Lint(Tester, T);
    FRec.Add(CIds[1], CountEq(All, 'facts'#9'ok') = 1, string.Join(' / ', All));
    var Dfm: string:= TPath.Combine(T.Dir, 'uCust.dfm');
    var Sets: array[0..5] of string;
    Sets[0]:= Names(Found(All, RCD));
    Sets[1]:= Names(Found(All, RGC));
    Sets[2]:= Names(Found(All, RPF));
    Sets[3]:= Names(Found(All, RRQ));
    Sets[4]:= Names(Found(All, RSZ));
    Sets[5]:= Names(Found(All, RUT));
    var Want: array[0..5] of string;
    Want[0]:= 'cxGrid1DBTableView1ORDER_NO,qryCustNAME';
    Want[1]:= 'cxGrid1DBTableView1NEWCOL,cxGrid1DBTableView2BADCOL';
    Want[2]:= 'qryCustGONE';
    Want[3]:= 'qryCustNAME';
    Want[4]:= 'cxGrid1DBTableView1REF,qryCustNAME';
    Want[5]:= 'qryBad';
    for var I: Integer:= 0 to 5 do
      FRec.Add(CIds[2 + I], Sets[I] = Want[I], 'want [' + Want[I] + '] got [' + Sets[I] + ']');
    var At1: Boolean:= AtOk(Found(All, RCD), 'qryCustNAME', 'DisplayLabel', Dfm, D);
    FRec.Add(CIds[8], At1, D);
    var At2: Boolean:= AtOk(Found(All, RCD), 'cxGrid1DBTableView1ORDER_NO', 'Caption', Dfm, D);
    FRec.Add(CIds[9], At2, D);
    var At3: Boolean:= AtOk(Found(All, RGC), 'cxGrid1DBTableView1NEWCOL', 'DataBinding.FieldName', Dfm, D);
    FRec.Add(CIds[10], At3, D);
    var At4: Boolean:= AtOk(Found(All, RPF), 'qryCustGONE', 'FieldName', Dfm, D);
    FRec.Add(CIds[11], At4, D);
    var At5: Boolean:= AtOk(Found(All, RRQ), 'qryCustNAME', '', Dfm, D);
    FRec.Add(CIds[12], At5, D);
    var At6: Boolean:= AtOk(Found(All, RSZ), 'qryCustNAME', 'Size', Dfm, D);
    FRec.Add(CIds[13], At6, D);
    var At7: Boolean:= AtOk(Found(All, RSZ), 'cxGrid1DBTableView1REF', 'Properties.MaxLength', Dfm, D);
    FRec.Add(CIds[14], At7, D);
    var At8: Boolean:= AtOk(Found(All, RUT), 'qryBad', 'UpdateOptions.UpdateTableName', Dfm, D);
    FRec.Add(CIds[15], At8, D);
    var Bad: Integer:= 0;
    for var L: string in All do
      if L.StartsWith(CFindingTab) then
      begin
        var F: TArray<string>:= L.Split([#9]);
        // The runner's ($f)[7] -eq '' is False for a missing field ($null), so only a present empty message is malformed.
        if not TRegEx.IsMatch(L, #9'uCust\.dfm'#9, [roIgnoreCase]) or ((Length(F) > 7) and (F[7] = '')) then  // dl:ok regex-created-in-loop@4762 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: TRegEx class call over a short fixture or child-output text, as the runner did; a cached TRegEx buys nothing measurable in a test
          Inc(Bad);
      end;
    FRec.Add(CIds[16], (CountFindings(All) = 9) and (Bad = 0), Format('%d findings, %d malformed', [CountFindings(All), Bad]));
    var N: TArray<string>:= Lint(Tester, T, RSZ);
    FRec.Add(CIds[17], (CountFindings(N) = 2) and (Length(Found(N, RSZ)) = 2), string.Join(' / ', N));
    var Tp: TCase:= Setup(Fx, 'p', ['FIELD_NAME=NAME|DISPLAY_LABEL=Customer|NULL_FLAG=1|CHAR_LENGTH=40', 'FIELD_NAME=CODE|PROP='],
      ['FIELD_NAME=NAME|DISPLAY_LABEL=Cust no|NULL_FLAG=0|CHAR_LENGTH=20', 'FIELD_NAME=NOCODE|PROP='], True, Builder);
    var Lp: TArray<string>:= Lint(Tester, Tp);
    var S: string:= Names(Found(Lp, RCD));
    FRec.Add(CIds[18], S = 'cxGrid1DBTableView1ORDER_NO,qryCustCODE', 'want [cxGrid1DBTableView1ORDER_NO,qryCustCODE] got [' + S + ']');
    S:= Names(Found(Lp, RRQ));
    FRec.Add(CIds[19], S = '', 'want [] got [' + S + ']');
    S:= Names(Found(Lp, RSZ));
    FRec.Add(CIds[20], S = 'cxGrid1DBTableView1REF', 'want [cxGrid1DBTableView1REF] got [' + S + ']');
    var Tq: TCase:= Setup(Fx, 'q', ['DL_FIELDS_INFO|TABLE_NAME=CUSTOMER|FIELD_NAME=CODE|DISPLAY_LABEL=Customer code|CHAR_LENGTH=10|FIELD_KIND=1'#13#10,
      'DL_FIELDS_INFO|TABLE_NAME=ORDERS|FIELD_NAME=QTY|DISPLAY_LABEL=Quantity|FIELD_KIND=1'#13#10, 'DL_DATASETS_INFO|DS_ID=2|UPDATE_TABLE_NAME=ORDERS|KEY_FIELD=ORDER_NO'#13#10],
      ['', '', ''], True, Builder);
    var Lq: TArray<string>:= Lint(Tester, Tq);
    S:= Names(Found(Lq, RPF));
    FRec.Add(CIds[21], S = 'qryCustCODE,qryCustGONE', 'want [qryCustCODE,qryCustGONE] got [' + S + ']');
    S:= Names(Found(Lq, RGC));
    FRec.Add(CIds[22], S = 'cxGrid1DBTableView1NEWCOL,cxGrid1DBTableView1QTY,cxGrid1DBTableView2BADCOL',
      'want [cxGrid1DBTableView1NEWCOL,cxGrid1DBTableView1QTY,cxGrid1DBTableView2BADCOL] got [' + S + ']');
    S:= Names(Found(Lq, RUT));
    FRec.Add(CIds[23], S = '', 'want [] got [' + S + ']');
    var Tr: TCase:= Setup(Fx, 'r', [], [], True, Builder);
    var Dr: string:= TPath.Combine(Tr.Dir, 'uCust.dfm');
    TFile.WriteAllText(Dr, TFile.ReadAllText(Dr, TEncoding.ASCII).Replace('  object qryOrders: TFDQuery'#13#10'    UpdateOptions.UpdateTableName = ''ORDERS''',
      '  object qryOrders: TFDQuery'#13#10'    UpdateOptions.UpdateTableName = ''INVOICE'''), TEncoding.ASCII);
    TTwinKit.Eng(Fx, ['index', Tr.Dir, '--db', Tr.Db]);
    S:= Names(Found(Lint(Tester, Tr), RUT));
    FRec.Add(CIds[24], S = 'qryBad,qryOrders', 'want [qryBad,qryOrders] got [' + S + ']');
    // REVFIX-164 SF1: the three OFF rules (1.67 DEFAULTS167 flipped caption-drift + grid-column ON) must not reach lint-all unless enabled or named.
    var Tl: TCase:= Setup(Fx, 'l', [], [], True, Builder);
    var La: TArray<string>:= LintAll(Fx, Tl, []);
    var OffHits: Integer:= CountOf(La, RPF) + CountOf(La, RRQ) + CountOf(La, RUT);
    FRec.Add(CIds[25], OffHits = 0, IntToStr(OffHits));
    FRec.Add(CIds[26], CountOf(La, RSZ) = 2, IntToStr(CountOf(La, RSZ)));
    var Le: TArray<string>:= LintAll(Fx, Tl, ['--enable', RCD]);
    FRec.Add(CIds[27], CountOf(Le, RCD) = 2, IntToStr(CountOf(Le, RCD)));
    var Lr: TArray<string>:= LintAll(Fx, Tl, ['--rule', RUT]);
    FRec.Add(CIds[28], CountOf(Lr, RUT) = 1, IntToStr(CountOf(Lr, RUT)));
    var Proj: TArray<string>:= ['lint', Tl.Db, '--project', TPath.Combine(Tl.Dir, 'RepoLint.dproj'), '--check-project'];
    var G: TArray<string>:= RunTool(Tester, Proj);
    FRec.Add(CIds[29], (Length(Found(G, RPF)) = 0) and (Length(Found(G, RRQ)) = 0) and (Length(Found(G, RUT)) = 0) and (Length(Found(G, RSZ)) = 2) and  // dl:ok boolean-expression-complexity@cff9 -- REVIEWED 2026-12-23 LINTSWEEP24: test twin: the and-chain is the runner assertion transcribed one to one
      (Length(Found(G, RCD)) = 2) and (CountFindings(G) = 4 + Length(Found(G, RGC))), string.Join(' / ', G));
    var Ge: TArray<string>:= RunTool(Tester, Proj + ['--enable', RCD]);
    FRec.Add(CIds[30], (CountFindings(Ge) = 4 + Length(Found(Ge, RGC))) and (Length(Found(Ge, RCD)) = 2), string.Join(' / ', Ge));
    var Gr: TArray<string>:= RunTool(Tester, Proj + ['--rule', RUT]);
    FRec.Add(CIds[31], (CountFindings(Gr) = 1) and (Length(Found(Gr, RUT)) = 1), string.Join(' / ', Gr));
    var Tn: TCase:= Setup(Fx, 'n', [], [], False, Builder);
    var Sn: TArray<string>:= Lint(Tester, Tn);
    FRec.Add(CIds[32], (CountEq(Sn, 'facts'#9'nil') = 1) and (CountFindings(Sn) = 0), string.Join(' / ', Sn));
  finally
    Fx.Free;
  end;
end;

procedure TDLV240ps2405V164R1RepodfmTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV240ps2405V164R1RepodfmTest.T1V164R1RepodfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V164R1RepodfmCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLV240ps2405V164R1RepodfmTest);

end.
