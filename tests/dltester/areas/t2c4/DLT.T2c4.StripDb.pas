unit DLT.T2c4.StripDb;

/// <summary>The value cast `: StripDB` of a #link strips a trailing .db from a table-name literal: in the .dfm (value kept
/// when it has no .db, mixed case handled) and in the .pas only when the literal is the WHOLE assigned value (one site per
/// line, comment/tab tolerant, `with` sites and concatenations are value-cast-check warnings, never silent); the plain link
/// is the positive control; an unknown value keyword exits 6; a second apply is a no-op; pas_uses rows never change an
/// edit; the converted unit compiles with dcc64.</summary>
/// <remarks>Twin of tests\autotest\run_convert_apply_strip_db.ps1 (36 checks -> 36 tests, same expectations; the shipped
/// castlib docs\examples\convrules\casts.castlib is read from the repo, the fixtures are written fresh into scratch folders;
/// the line numbers asserted are those of the fixture text below, which must not be reflowed). The runs happen once, in
/// order, in the fixture set-up. Category t2c4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_convert_apply_strip_db.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c4')]
  TDLT2c4StripDbTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FCastlib: string;
    procedure Fixture(const pDir, pLink, pExtraLine: string);
    function Run(const pDir: string; const pExtra: array of string; const pCastlib: string = ''): TC4Res;
  public
    /// <summary>Writes and indexes the fixtures and runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder and the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure StripDbCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Paths,
  DLT.T2a1;

const
  LIB_TBL = '''
    unit LibTbl;

    interface

    uses
      Classes;

    type
      TOldTable = class(TComponent)
      private
        FTableName: string;
      public
        procedure OldOnly;
      published
        property TableName: string read FTableName write FTableName;
      end;

      TNewTable = class(TComponent)
      private
        FTableName: string;
      published
        property TableName: string read FTableName write FTableName;
      end;

    implementation

    procedure TOldTable.OldOnly;
    begin
    end;

    end.
    ''';
  // Line numbers below are asserted -- keep the body as is.
  SFORM = '''
    unit SForm;

    interface

    uses
      Classes, LibTbl;

    type
      TSForm = class(TComponent)
        t1: TOldTable;
        t2: TOldTable;
        t3: TOldTable;
        t4: TOldTable;
        t5: TOldTable;
        t6: TOldTable;
        procedure Run;
      end;

    implementation

    {$R *.dfm}

    procedure TSForm.Run;
    var
      S: string;
    begin
      t1.TableName := 'MET1.db';
      t2.TableName := 'Pre' + 'X.db';
      S := t1.TableName;
      t3.TableName := 'A.dbf';
      t5.TableName := 'Q.Db';
      t4.TableName := 'O''Neil.db';
      if S = '' then Exit;
    end;

    end.
    ''';
  // Line numbers below are asserted -- keep the body as is. Line 35 has a TAB before :=.
  EFORM = '''
    unit EForm;

    interface

    uses
      Classes, LibTbl;

    type
      TEForm = class(TComponent)
        e1: TOldTable;
        e2: TOldTable;
        e3: TOldTable;
        e4: TOldTable;
        e5: TOldTable;
        e6: TOldTable;
        e7: TOldTable;
        e8: TOldTable;
        e9: TOldTable;
        procedure Run;
      end;

    implementation

    {$R *.dfm}

    procedure TEForm.Run;
    begin
      e1.TableName := 'A.db'
        // note
        + 'x';
      e2.TableName := 'B.db'#0;
      e3.TableName :=
        'C.db';
      e4.TableName {c} := 'D.db';
      e5.TableName<TAB>:= 'E.db';
      e6.TableName := 'F.db' { c } ; // tail
      with e7 do TableName := 'W.db';
      e8.TableName := 'G.db';
      if e8 = nil then
        e9.TableName := 'H.db'
      else
        Exit;
    end;

    end.
    ''';
  LINK_STRIP = '#link TableName <- TableName : StripDB';
  OBJS: array[0..5, 0..1] of string = (('t1', '''MET1.db'''), ('t2', '''X.DB'''), ('t3', '''A.dbf'''), ('t4', '''A.db.bak'''), ('t5', '''MET1'''), ('t6', ''''''));

/// <summary>The accepts list of one cast of a castlib text.</summary>
function CastAccepts(const pText, pName: string): TArray<string>;
begin
  Result:= nil;
  var M: TMatch:= TRegEx.Match(pText, '(?ms)^cast ' + pName + '\s*\r?\n(.*?)^end');
  if not M.Success then
    Exit;
  var A: TMatch:= TRegEx.Match(M.Groups[1].Value, '(?m)^\s*accepts\s+(.+?)\s*\r?$');
  if A.Success then
    Result:= TRegEx.Split(A.Groups[1].Value, '\s*,\s*');
end;

/// <summary>Case-insensitive list membership (PowerShell -contains).</summary>
function Has(const pList: TArray<string>; const pS: string): Boolean;
begin
  Result:= False;
  for var E: string in pList do
    if SameText(E, pS) then
      Exit(True);
end;

/// <summary>Items of a kind whose file ends with a suffix.</summary>
function ItemsOf(pJ: TJSONValue; const pKind, pSuffix: string): TArray<TJSONObject>;
begin
  Result:= nil;
  for var It: TJSONObject in C4Kinds(pJ, pKind) do
    if (pSuffix = '') or C4Str(It, 'file').ToLowerInvariant.EndsWith(pSuffix) then
      Result:= Result + [It];
end;

/// <summary>The line numbers of items, sorted numerically and comma-joined.</summary>
function LineSet(const pItems: TArray<TJSONObject>): string;
begin
  var L: TList<Integer>:= TList<Integer>.Create;
  try
    for var It: TJSONObject in pItems do
      L.Add(C4Int(It, 'line'));
    L.Sort;
    Result:= '';
    for var N: Integer in L do
      Result:= Result + (if Result = '' then '' else ',') + IntToStr(N);
  finally
    L.Free;
  end;
end;

/// <summary>Counts items of the array with a given line.</summary>
function AtLine(const pItems: TArray<TJSONObject>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var It: TJSONObject in pItems do
    if C4Int(It, 'line') = pLine then
      Inc(Result);
end;

/// <summary>Counts items with a given instance name.</summary>
function OfInstance(const pItems: TArray<TJSONObject>; const pName: string): Integer;
begin
  Result:= 0;
  for var It: TJSONObject in pItems do
    if SameText(C4Str(It, 'instance'), pName) then
      Inc(Result);
end;

procedure TDLT2c4StripDbTest.Fixture(const pDir, pLink, pExtraLine: string);
begin
  FFx.Put(pDir + '\LibTbl.pas', LIB_TBL);
  var Sf: string:= SFORM;
  if pExtraLine <> '' then
    Sf:= Sf.Replace('  if S = '''' then Exit;', pExtraLine + #10'  if S = '''' then Exit;');
  FFx.Put(pDir + '\SForm.pas', Sf);
  var D: string:= 'object SForm: TSForm'#10;
  for var I: Integer:= 0 to 5 do  // dl:ok magic-literal@c816 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    D:= D + '  object ' + OBJS[I, 0] + ': TOldTable'#10'    TableName = ' + OBJS[I, 1] + #10'  end'#10;
  FFx.Put(pDir + '\SForm.dfm', D + 'end'#10);
  FFx.Put(pDir + '\P.dpr', 'program P;'#10#10'uses'#10'  LibTbl, SForm;'#10#10'begin'#10'end.'#10);
  FFx.Put(pDir + '\s.rules', '#convert TOldTable -> TNewTable'#10 + pLink + #10);
  FFx.IndexProject(FFx.P(pDir + '\P.dpr'), FFx.P(pDir + '\fx.sqlite'));
end;

function TDLT2c4StripDbTest.Run(const pDir: string; const pExtra: array of string; const pCastlib: string): TC4Res;
begin
  var A: TArray<string>:= ['--castlib', (if pCastlib = '' then FCastlib else pCastlib)];
  for var X: string in pExtra do
    A:= A + [X];
  Result:= FFx.Apply(FFx.P(pDir + '\SForm.pas'), FFx.P(pDir + '\s.rules'), A, FFx.P(pDir + '\fx.sqlite'));
end;

procedure TDLT2c4StripDbTest.SetupFixture;  // dl:ok cognitive-complexity@e3c0, cyclomatic-complexity@4b50 -- REVIEWED 2026-12-03 DTEST2c: SetupFixture runs the runner script once; its sequential Check list mirrors the ps1 1:1 and splitting it would break the run order
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create('t2c4stripdb');
  FCastlib:= TDLPaths.Repo('docs\examples\convrules\casts.castlib');
  var Shipped: string:= TFile.ReadAllText(FCastlib);
  FRec.Add('S0', C4Rx(Shipped, '(?ms)^cast StripDB\s*\r?\n.*?^\s*value\s+strip-db\s*\r?\n.*?^end'));
  // S0b (E3D L2): StripDB must list the string alias TFileName beside string.
  var Acc: TArray<string>:= CastAccepts(Shipped, 'StripDB');
  var AccTxt: string:= 'accepts: ' + string.Join(',', Acc);
  FRec.Add('S0b1', Has(Acc, 'TFileName'), AccTxt);
  FRec.Add('S0b2', Has(Acc, 'string'), AccTxt);
  FRec.Add('S0b3', not Has(Acc, 'TStrings'), AccTxt);
  FRec.Add('S0b4', (Length(Acc) > 0) and C4Rx(Shipped, '(?m)^cast (?!StripDB)\w+'));
  Fixture('main', LINK_STRIP, '');
  Fixture('ctl', '#link TableName <- TableName', '');

  // ============================== dry run
  var R: TC4Res:= Run('main', ['--format', 'json']);
  FRec.Add('V', (R.Code = 0) and (R.J <> nil) and (C4Len(R.J, 'converted') = 6), R.Out);  // dl:ok magic-literal@f27b -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  var DfmIt: TArray<TJSONObject>:= ItemsOf(R.J, 'value-cast-applied', '.dfm');
  var T1: Integer:= 0;
  var T1Ok: Boolean:= False;
  var T2: Integer:= 0;
  var T2Ok: Boolean:= False;
  for var It: TJSONObject in DfmIt do
  begin
    if SameText(C4Str(It, 'instance'), 't1') then
    begin
      Inc(T1);
      T1Ok:= (C4Str(It, 'old_value') = '''MET1.db''') and (C4Str(It, 'value') = '''MET1''') and SameText(C4Str(It, 'path'), 'TableName') and (C4Int(It, 'line') = 3);  // dl:ok magic-literal@7f4f -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    end;
    if SameText(C4Str(It, 'instance'), 't2') then
    begin
      Inc(T2);
      T2Ok:= C4Str(It, 'value') = '''X''';
    end;
  end;
  FRec.Add('D1', (T1 = 1) and T1Ok, R.Out);
  FRec.Add('D2', (T2 = 1) and T2Ok, R.Out);
  FRec.Add('D3', Length(DfmIt) = 2, R.Out);
  var PasIt: TArray<TJSONObject>:= ItemsOf(R.J, 'value-cast-applied', '.pas');
  var O32: Integer:= 0;
  for var It: TJSONObject in PasIt do
    if (C4Int(It, 'line') = 32) and (C4Str(It, 'value') = '''O''''Neil''') and (C4Str(It, 'old_value') = '''O''''Neil.db''') then  // dl:ok magic-literal@aff7 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(O32);
  FRec.Add('P1', (LineSet(PasIt) = '27,31,32') and (O32 = 1), R.Out);
  var Chk: TArray<TJSONObject>:= C4Kinds(R.J, 'value-cast-check');
  var NonWarn: Integer:= 0;
  var L28, L29: Integer;
  L28:= 0;
  L29:= 0;
  for var It: TJSONObject in Chk do
  begin
    if C4Str(It, 'field') <> 'warnings' then
      Inc(NonWarn);
    if (C4Int(It, 'line') = 28) and C4Rx(C4Str(It, 'text'), 'value cast StripDB: non-literal assignment, check by hand') then  // dl:ok large-magic-number@6cd8, magic-literal@6cd8 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(L28);
    if (C4Int(It, 'line') = 29) and C4Rx(C4Str(It, 'text'), 'value cast StripDB: read of TableName, check by hand') then  // dl:ok large-magic-number@3297, magic-literal@3297 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(L29);
  end;
  FRec.Add('P2', (Length(Chk) = 2) and (L28 = 1) and (L29 = 1) and (NonWarn = 0), R.Out);
  var L30: Integer:= 0;
  for var It: TJSONObject in C4Objs(R.J, 'items') do
    if (C4Int(It, 'line') = 30) and C4Str(It, 'file').ToLowerInvariant.EndsWith('.pas') then  // dl:ok magic-literal@05e4 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
      Inc(L30);
  FRec.Add('P3', L30 = 0, R.Out);
  FRec.Add('R1', Length(C4Kinds(R.J, 'cast-not-applied')) = 0, R.Out);
  var Pu, PuBad: Integer;
  Pu:= 0;
  PuBad:= 0;
  for var It: TJSONObject in C4Objs(R.J, 'pas_uses') do
    if SameText(C4Str(It, 'member'), 'TableName') then
    begin
      Inc(Pu);
      if not SameText(C4Str(It, 'status'), 'mapped') then
        Inc(PuBad);
    end;
  FRec.Add('U1', (Pu >= 1) and (PuBad = 0), R.Out);
  R:= Run('main', []);
  FRec.Add('T1', C4Rx(R.Out, '(?m)^value casts: 5 value\(s\) changed \(\.dfm 2, \.pas 3\), 2 site\(s\) to check by hand\s*$'), R.Out);

  // ============================== --apply
  R:= Run('main', ['--apply', '--no-backup', '--no-reindex']);
  var Dfm: string:= TFile.ReadAllText(FFx.P('main\SForm.dfm'));
  var Pas: string:= TFile.ReadAllText(FFx.P('main\SForm.pas'));
  FRec.Add('A1', (R.Code = 0) and C4Rx(Dfm, 'object t1: TNewTable\r\n    TableName = ''MET1''\r\n') and C4Rx(Dfm, 'object t2: TNewTable\r\n    TableName = ''X''\r\n') and  // dl:ok boolean-expression-complexity@394a -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
    C4Rx(Dfm, 'TableName = ''A\.dbf''') and C4Rx(Dfm, 'TableName = ''A\.db\.bak''') and C4Rx(Dfm, 'object t5: TNewTable\r\n    TableName = ''MET1''\r\n') and
    C4Rx(Dfm, 'object t6: TNewTable\r\n    TableName = ''''\r\n'), R.Out + #10 + Dfm);
  FRec.Add('A2', Pas.Contains('  t1.TableName := ''MET1'';') and Pas.Contains('  t5.TableName := ''Q'';') and Pas.Contains('  t4.TableName := ''O''''Neil'';') and  // dl:ok boolean-expression-complexity@9785 -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
    Pas.Contains('  t2.TableName := ''Pre'' + ''X.db'';') and Pas.Contains('  S := t1.TableName;') and Pas.Contains('  t3.TableName := ''A.dbf'';'), Pas);
  // ---- idempotence: a second run changes nothing
  FFx.IndexProject(FFx.P('main\P.dpr'), FFx.P('main\fx.sqlite'));
  var H1: string:= TT2a1.HashOf(FFx.P('main\SForm.pas')) + TT2a1.HashOf(FFx.P('main\SForm.dfm'));
  R:= Run('main', ['--apply', '--no-backup', '--no-reindex']);
  FRec.Add('I1', H1 = TT2a1.HashOf(FFx.P('main\SForm.pas')) + TT2a1.HashOf(FFx.P('main\SForm.dfm')), R.Out);
  // ---- compile
  var Cl: string:= FFx.CompileProject(FFx.P('main'), 'P.dpr');
  var ErrTxt: string:= '';
  for var Ln: string in Cl.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(Ln, 'Error|Fatal') then
      ErrTxt:= ErrTxt + Ln + ' | ';
  FRec.Add('C1', Cl.Contains('BUILD_EXITCODE=0') and not C4Rx(Cl, '(?m)\bError\b'), ErrTxt);
  // ---- positive control: no ': StripDB' leaves MET1.db
  R:= Run('ctl', ['--apply', '--no-backup', '--no-reindex']);
  var CDfm: string:= TFile.ReadAllText(FFx.P('ctl\SForm.dfm'));
  var CPas: string:= TFile.ReadAllText(FFx.P('ctl\SForm.pas'));
  FRec.Add('PC', (R.Code = 0) and C4Rx(CDfm, 'object t1: TNewTable\r\n    TableName = ''MET1\.db''') and C4Rx(CDfm, 'TableName = ''X\.DB''') and
    CPas.Contains('  t1.TableName := ''MET1.db'';'), R.Out + #10 + CDfm);
  // ---- an unknown value keyword is a load error (exit 6)
  FFx.Put('bad.castlib', 'cast StripZip'#10'  value strip-zip'#10'end'#10);
  R:= Run('ctl', ['--format', 'json'], FFx.P('bad.castlib'));
  FRec.Add('L1', (R.Code = 6) and C4Rx(R.Out, 'bad\.castlib') and C4Rx(R.Out, 'line 2') and C4Rx(R.Out, 'strip-zip'), R.Out);  // dl:ok magic-literal@5300 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant

  // ---- 1.27.0 review fix wave: the .pas literal is rewritten ONLY when it is the whole value
  FFx.Put('edge\LibTbl.pas', LIB_TBL);
  FFx.Put('edge\EForm.pas', EFORM.Replace('<TAB>', #9));
  var Ed: string:= 'object EForm: TEForm'#10'  object e1: TOldTable'#10'    TableName = ''A'' +'#10'      ''B.db'''#10'  end'#10'  object e2: TOldTable'#10'    TableName = ''X.db''#0'#10'  end'#10;
  for var N: Integer:= 3 to 9 do  // dl:ok magic-literal@231f -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    Ed:= Ed + Format('  object e%d: TOldTable'#10'    TableName = ''Q%d.db'''#10'  end'#10, [N, N]);  // dl:ok concat-in-loop@8625 -- REVIEWED 2026-12-03 DTEST2c: builds the diagnostic text of a few lines for a failing Check, n is tiny
  FFx.Put('edge\EForm.dfm', Ed + 'end'#10);
  FFx.Put('edge\P.dpr', 'program P;'#10#10'uses'#10'  LibTbl, EForm;'#10#10'begin'#10'end.'#10);
  FFx.Put('edge\s.rules', '#convert TOldTable -> TNewTable'#10 + LINK_STRIP + #10);
  FFx.IndexProject(FFx.P('edge\P.dpr'), FFx.P('edge\fx.sqlite'));
  var Er: TC4Res:= FFx.Apply(FFx.P('edge\EForm.pas'), FFx.P('edge\s.rules'), ['--castlib', FCastlib, '--format', 'json'], FFx.P('edge\fx.sqlite'));
  var EPas: TArray<TJSONObject>:= ItemsOf(Er.J, 'value-cast-applied', '.pas');
  var EChk: TArray<TJSONObject>:= ItemsOf(Er.J, 'value-cast-check', '.pas');
  FRec.Add('E0', (Er.Code = 0) and (C4Len(Er.J, 'converted') = 9), Er.Out);  // dl:ok magic-literal@4627 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('E1', (AtLine(EChk, 28) = 1) and (AtLine(EPas, 28) = 0), Er.Out);  // dl:ok large-magic-number@850f, magic-literal@850f -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('E2', AtLine(EChk, 31) = 1, Er.Out);  // dl:ok large-magic-number@6ab9, magic-literal@6ab9 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('E3', AtLine(EChk, 32) = 1, Er.Out);  // dl:ok magic-literal@508a -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('E4', LineSet(EPas) = '34,35,36,38', Er.Out);
  FRec.Add('E5', AtLine(EChk, 40) = 1, Er.Out);  // dl:ok large-magic-number@f686, magic-literal@f686 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  var W37, W37Ok: Integer;
  W37:= 0;
  W37Ok:= 0;
  for var It: TJSONObject in EChk do
    if C4Int(It, 'line') = 37 then  // dl:ok large-magic-number@6a67, magic-literal@6a67 -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    begin
      Inc(W37);
      if C4Rx(C4Str(It, 'text'), 'EForm\.pas:37') and SameText(C4Str(It, 'field'), 'warnings') then
        Inc(W37Ok);
    end;
  FRec.Add('E6', (W37 = 1) and (W37Ok = 1) and (AtLine(EPas, 37) = 0), Er.Out);  // dl:ok large-magic-number@168b, magic-literal@168b -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
  FRec.Add('E7', LineSet(EChk) = '28,31,32,37,40', Er.Out);
  var EDfmChk: TArray<TJSONObject>:= ItemsOf(Er.J, 'value-cast-check', '.dfm');
  var EDfmApp: TArray<TJSONObject>:= ItemsOf(Er.J, 'value-cast-applied', '.dfm');
  FRec.Add('E8', (OfInstance(EDfmChk, 'e1') = 1) and (OfInstance(EDfmChk, 'e2') = 1) and (Length(EDfmChk) = 2) and (Length(EDfmApp) = 7) and  // dl:ok magic-literal@89ea -- REVIEWED 2026-12-03 DTEST2c: the literal is the expected count / line number / size of the twinned runner Check, not a tunable constant
    (OfInstance(EDfmApp, 'e1') + OfInstance(EDfmApp, 'e2') = 0), Er.Out);
  var Ea: TC4Res:= FFx.Apply(FFx.P('edge\EForm.pas'), FFx.P('edge\s.rules'), ['--castlib', FCastlib, '--apply', '--no-backup', '--no-reindex'], FFx.P('edge\fx.sqlite'));
  var EDfm: string:= TFile.ReadAllText(FFx.P('edge\EForm.dfm'));
  var EPasTxt: string:= TFile.ReadAllText(FFx.P('edge\EForm.pas'));
  // The re-emit re-indents a continuation line (6 -> 8 blanks) whatever the cast does; the VALUE is what is asserted.
  FRec.Add('E9', (Ea.Code = 0) and C4Rx(EDfm, '    TableName = ''A'' \+\r\n +''B\.db''\r\n') and EDfm.Contains('    TableName = ''X.db''#0'#13#10) and  // dl:ok boolean-expression-complexity@c61b -- REVIEWED 2026-12-03 DTEST2c: one Check expression of the twinned runner kept 1:1 with the ps1 so the doc-comment, the test and the runner agree
    EPasTxt.Contains('  e1.TableName := ''A.db'''#13#10'    // note'#13#10'    + ''x'';') and EPasTxt.Contains('  e2.TableName := ''B.db''#0;') and
    EPasTxt.Contains('  e3.TableName :='#13#10'    ''C.db'';') and EPasTxt.Contains('  with e7 do TableName := ''W.db'';') and
    EPasTxt.Contains('    e9.TableName := ''H.db'''#13#10) and EPasTxt.Contains('  e4.TableName {c} := ''D'';') and
    EPasTxt.Contains('  e5.TableName'#9':= ''E'';') and EPasTxt.Contains('  e6.TableName := ''F'' { c } ; // tail'), Ea.Out + #10 + EPasTxt);

  // ---- pas_uses rows never change an edit
  Fixture('ba', LINK_STRIP, '');
  Fixture('bb', LINK_STRIP, '  t6.OldOnly;');
  var Bj: TC4Res:= Run('bb', ['--format', 'json']);
  var B0: Integer:= 0;
  for var It: TJSONObject in C4Objs(Bj.J, 'pas_uses') do
    if SameText(C4Str(It, 'instance'), 't6') and SameText(C4Str(It, 'member'), 'OldOnly') and SameText(C4Str(It, 'status'), 'unmapped') and
      (string.Join(',', C4Strs(It, 'lines')) = '33') then
      Inc(B0);
  FRec.Add('B0', B0 = 1, Bj.Out);
  var BaR: TC4Res:= Run('ba', ['--apply', '--no-backup', '--no-reindex']);
  var BbR: TC4Res:= Run('bb', ['--apply', '--no-backup', '--no-reindex']);
  var BaPas: string:= TFile.ReadAllText(FFx.P('ba\SForm.pas'));
  var BbPas: string:= TFile.ReadAllText(FFx.P('bb\SForm.pas')).Replace('  t6.OldOnly;'#13#10, '');
  FRec.Add('B1', (BaR.Code = 0) and (BbR.Code = 0) and (BaPas = BbPas) and (TT2a1.HashOf(FFx.P('ba\SForm.dfm')) = TT2a1.HashOf(FFx.P('bb\SForm.dfm'))), BaR.Out + #10 + BbR.Out);
  // ---- capability
  R:= FFx.Run(['info', '--json']);
  FRec.Add('K', (R.J <> nil) and C4IsTrue(R.J, 'capabilities.value_cast_strip_db'));
end;

procedure TDLT2c4StripDbTest.TearDownFixture;
begin
  FFx.Free;
  FRec.Free;
end;

procedure TDLT2c4StripDbTest.StripDbCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('StripDbCheck', ['S0', 'S0b1', 'S0b2', 'S0b3', 'S0b4', 'V', 'D1', 'D2', 'D3', 'P1', 'P2', 'P3', 'R1', 'U1', 'T1', 'A1', 'A2', 'I1', 'C1',
    'PC', 'L1', 'E0', 'E1', 'E2', 'E3', 'E4', 'E5', 'E6', 'E7', 'E8', 'E9', 'B0', 'B1', 'K']);
  TDUnitX.RegisterTestFixture(TDLT2c4StripDbTest);

end.