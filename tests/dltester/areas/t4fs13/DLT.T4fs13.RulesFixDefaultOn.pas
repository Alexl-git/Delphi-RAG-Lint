unit DLT.T4fs13.RulesFixDefaultOn;

/// <summary>Twin of run_rules_fix_default_on.ps1 (lane A7, 1.37.0): every autofix is ON by default. `rules --json` still emits fix_opt_in but false for every rule and the eight naming fixes stay fixable; a batch `lint --fix --apply` recases a constant (declaration and use) with no config and no flag; "autofix_off" is the only brake; a legacy "autofix" key is ignored with one note; a rename whose symbol a .dfm names is skipped and counted (dfm-unindexed, dfm-referenced); a field read bare inside a `with` is skipped and counted (with-block); a bare read in the class's own method is renamed.</summary>
/// <remarks>Twin of run_rules_fix_default_on.ps1, check for check: 23 labels in the runner's order, every project built and indexed with the private engine in a scratch folder. The runner's -LibraryDb default (library-Win32-D13.sqlite) is passed to the lint calls as ONE scratch copy (TT4fDb.ScratchCopy); a missing library is a fatal setup error as in the runner (FATAL, exit 2). DRAGLINT_RENAME_TEST_UNGATED=1 is set for the engine calls and cleared afterwards, as the runner sets it. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rules_fix_default_on.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13RulesFixDefaultOnTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1RulesFixDefaultOnCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.Math,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.WorkDir,
  DLT.T4fs12.H2Common;

const
  LibrarySource = 'C:\Projects\.drag-lint\library-Win32-D13.sqlite';  // dl:ok hardcoded-absolute-path@19ec -- REVIEWED 2026-12-09 DTEST4F: the runner's own -LibraryDb default; only copied (TT4fDb.ScratchCopy), never given to an engine
  MinRules = 100;
  UngatedVar = 'DRAGLINT_RENAME_TEST_UNGATED';
  LabCatalog = 'catalog read';
  LabO1 = 'O1 every rule still carries the field';
  LabO2 = 'O2 no rule is opt-in';
  LabO3 = 'O3 CONTROL: the eight naming rules stay fixable';
  LabD1 = 'D1 batch --fix --apply with a --db recases wrStr (decl AND use), no config, no flag';
  LabD2 = 'D2 CONTROL: the old opt-out note is gone';
  LabD3 = 'D3 "autofix_off": ["const-casing"] leaves wrStr alone';
  LabD3b = 'D3b ... and the file really still says wrStr';
  LabD4 = 'D4 legacy "autofix" does not gate: const-casing still applied';
  LabD5 = 'D5 ... one stderr note names "autofix_off"';
  LabA1 = 'A1 own text .dfm binds the handler through a non-On* row: .pas AND .dfm are left unchanged';
  LabA1b = 'A1b ... and the skip is counted: "skipped (dfm-unindexed): 1"';
  { A2 and U1 count on ONE rule, method-pascalcase. If either one is red with changed files, look first at which rules the run names: naming
    param-name-prefix (--rule, --enable, --fix-rule) asks for its fix too, so it renames parameters of the same unit. That is right and no
    fault of the product; TDLProcess.WithRulesBefore28 leaves that rule out of --fix runs for this reason. }
  LabA2 = 'A2 binary .dfm referencing the handler: .pas AND .dfm are left unchanged';
  LabA3 = 'A3 ... and the skip is counted: "skipped (dfm-referenced): 1"';
  LabB1 = 'B1 the field read bare inside `with` is NOT renamed';
  LabB2 = 'B2 ... the skip is counted: "skipped (with-block): 1"';
  LabB3 = 'B3 CONTROL: the field with no `with` read IS renamed';
  LabU1 = 'U1 an unindexed text form names the handler: .pas, own .dfm and the other .dfm are all unchanged';
  LabU2 = 'U2 ... and the skip is counted: "skipped (dfm-unindexed): 1"';
  LabU3 = 'U3 CONTROL: a neighbouring form that does not name the handler does not block the rename (.pas renamed, own .dfm untouched)';
  LabC1 = 'C1 the bare read in the class''s own method is renamed with the declaration';
  LabC2 = 'C2 ... and the stale "may leave a bare field read" warning is gone';
  LabC3 = 'C3 CONTROL: the matcher sees that warning text when present';
  OptInUnit = '''
    unit uOptIn;

    interface

    const
      wrStr = 'x';

    function Get: string;

    implementation

    function Get: string;
    begin
      Result:= wrStr;
    end;

    end.
    ''';
  FormUnit = '''
    unit uForm;

    interface

    uses
      Vcl.Forms, Data.DB;

    type
      TfrmMain = class(TForm)
        Query1: TDataSet;
      public
        procedure queryAfterScroll(DataSet: TDataSet);
      end;

    implementation

    {$R *.dfm}

    procedure TfrmMain.queryAfterScroll(DataSet: TDataSet);
    begin
      Tag:= 1;
    end;

    end.
    ''';
  WithUnit = '''
    unit uWith;

    interface

    type
      TFoo = class
      private
        client: Integer;
        other: Integer;
      public
        function GetOther: Integer;
      end;

    function Use(O: TFoo): Integer;

    implementation

    function TFoo.GetOther: Integer;
    begin
      Result:= Self.other;
    end;

    function Use(O: TFoo): Integer;
    begin
      with O do
        Result:= client + 1;
    end;

    end.
    ''';
  BareUnit = '''
    unit uBare;

    interface

    type
      TFoo = class
      private
        client: Integer;
      public
        function Get: Integer;
      end;

    implementation

    function TFoo.Get: Integer;
    begin
      Result:= client + 1;
    end;

    end.
    ''';
  DfmText = 'object frmMain: TfrmMain'#10'  Left = 0'#10'  object Query1: TDataSet'#10'    Handler = queryAfterScroll'#10'  end'#10'end'#10;
  DfmPlain = 'object frmMain: TfrmMain'#10'  Left = 0'#10'  object Query1: TDataSet'#10'  end'#10'end'#10;
  DfmChild = 'inherited frmChild: TfrmMain'#10'  Left = 0'#10'  object Query2: TDataSet'#10'    AfterScroll = queryAfterScroll'#10'  end'#10'end'#10;
  DfmOther = 'inherited frmChild: TfrmMain'#10'  object Query2: TDataSet'#10'    AfterScroll = SomethingElse'#10'  end'#10'end'#10;
  NamingCfg = '{ "naming": { "field_prefix": "F" } }';

type
  /// <summary>The run: engine, library copy, project root and the unit shorthands the runner's helpers had.</summary>
  TRun = record
    Exe: string;
    Lib: string;
    Work: string;
  end;

/// <summary>PowerShell -cmatch: a case-sensitive regular-expression search.</summary>
function CM(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern);
end;

/// <summary>The runners' Say: the lines of the output that match, joined with ' | '.</summary>
function Say(const pOut, pPattern: string): string;
begin
  Result:= '';
  for var L: string in TH12.Lines(pOut) do
    if TH12.Match(L, pPattern) then
      Result:= Result + (if Result = '' then '' else ' | ') + L;
end;

/// <summary>The runners' NewProject: writes name.dpr (uses every .pas), the files, and indexes the project into name.sqlite.</summary>
function NewProject(const pRun: TRun; const pName: string; const pTexts, pBinNames: array of string; const pBins: array of TBytes): string;
begin
  Result:= TPath.Combine(pRun.Work, pName);
  TDirectory.CreateDirectory(Result);
  var UsesText: string:= '';
  var I: Integer:= 0;
  while I < Length(pTexts) do
  begin
    if pTexts[I].EndsWith('.pas') then
      UsesText:= UsesText + (if UsesText = '' then '' else ',' + #10) + '  ' + TPath.GetFileNameWithoutExtension(pTexts[I]) + ' in ''' + pTexts[I] + '''';
    TH12.Ascii(TPath.Combine(Result, pTexts[I]), pTexts[I + 1]);
    Inc(I, 2);
  end;
  for var K: Integer:= 0 to Min(High(pBins), High(pBinNames)) do
    TFile.WriteAllBytes(TPath.Combine(Result, pBinNames[K]), pBins[K]);
  TH12.Ascii(TPath.Combine(Result, pName + '.dpr'), 'program ' + pName + ';'#10'uses'#10 + UsesText + ';'#10'begin'#10'end.'#10);
  var Code: Integer;
  TH12.Both(pRun.Exe, ['index', '--project', TPath.Combine(Result, pName + '.dpr'), '--db', TT4fDb.Guard(TPath.Combine(Result, pName + '.sqlite'))], pRun.Work, Code);
end;

/// <summary>Runs `lint --library-db &lt;copy&gt; --file f --db d` plus the extra arguments; stdout and stderr merged.</summary>
function Lint(const pRun: TRun; const pFile, pDb: string; const pExtra: array of string): string;
begin
  var Args: TArray<string>:= ['lint', '--library-db', pRun.Lib, '--file', pFile, '--db', TT4fDb.Guard(pDb)];
  for var A: string in pExtra do
    Args:= Args + [A];
  if not MatchStr('--rule', Args) then
    Args:= Args + ['--enable', 'const-casing,local-var-casing'];  // OFF since 2.8; the checks are about their fix
  var Code: Integer;
  Result:= TH12.Both(pRun.Exe, Args, pRun.Work, Code);
end;

function Txt(const pPath: string): string;
begin
  Result:= TFile.ReadAllText(pPath);
end;

function SameBytes(const pA, pB: TBytes): Boolean;
begin
  Result:= (Length(pA) = Length(pB)) and CompareMem(pA, pB, Length(pA));
end;

/// <summary>The runners' binary .dfm: TPF0 header then the handler name as a length-prefixed string.</summary>
/// <remarks>The property is no event (On*): the rule leaves the case of a bound handler alone, since 2.7 in a binary form too.</remarks>
function BinaryDfm: TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes('TPF0') + [$08] + TEncoding.ASCII.GetBytes('TfrmMain') + [$00, $07] + TEncoding.ASCII.GetBytes('Handler') +
    [$06, $10] + TEncoding.ASCII.GetBytes('queryAfterScroll') + [$00, $00];  // dl:ok magic-literal@65f7 -- REVIEWED 2026-12-09 DTEST4F: literal copied from the runner check or fixture
end;

procedure RulesChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var Json: TJSONValue:= TJSONObject.ParseJSONValue(TH12.Out(pRun.Exe, ['rules', '--json'], pRun.Work));
  try
    var Arr: TJSONArray:= nil;
    if (Json <> nil) and (Json.FindValue('rules') is TJSONArray) then
      Arr:= TJSONArray(Json.FindValue('rules'));
    var Count: Integer:= (if Arr = nil then 0 else Arr.Count);
    pRec.Add(LabCatalog, Count > MinRules, 'rules=' + Count.ToString);
    var Missing: Integer:= 0;
    var OptIn: Integer:= 0;
    var Fixable: TArray<string>:= nil;
    for var I: Integer:= 0 to Count - 1 do
    begin
      var R: TJSONObject:= Arr.Items[I] as TJSONObject;
      if R.GetValue('fix_opt_in') = nil then
        Inc(Missing)
      else if R.GetValue('fix_opt_in') is TJSONTrue then
        Inc(OptIn);
      if R.GetValue('fixable') is TJSONTrue then
        Fixable:= Fixable + [R.GetValue<string>('id', '')];
    end;
    pRec.Add(LabO1, Missing = 0, '');
    pRec.Add(LabO2, OptIn = 0, '');
    var Absent: Integer:= 0;
    for var N: string in ['const-casing', 'field-name-prefix', 'local-field-prefix', 'local-var-casing', 'method-pascalcase', 'param-name-prefix', 'property-accessor-name', 'type-name-prefix'] do
    begin
      var Found: Boolean:= False;
      for var F: string in Fixable do
        Found:= Found or SameText(F, N);
      if not Found then
        Inc(Absent);
    end;
    pRec.Add(LabO3, Absent = 0, '');
  finally
    Json.Free;
  end;
end;

procedure DChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var D1: string:= NewProject(pRun, 'OptIn', ['uOptIn.pas', OptInUnit], [], []);
  var U1: string:= TPath.Combine(D1, 'uOptIn.pas');
  var O: string:= Lint(pRun, U1, TPath.Combine(D1, 'OptIn.sqlite'), ['--fix', '--apply']);
  var A: string:= Txt(U1);
  pRec.Add(LabD1, CM(A, '(?m)^\s*WrStr = ') and CM(A, 'Result:= WrStr;') and (not CM(A, '\bwrStr\b')), Say(O, 'autofix'));
  pRec.Add(LabD2, not TH12.Match(O, 'NOT opted in'), '');

  var D3: string:= NewProject(pRun, 'OffCfg', ['uOptIn.pas', OptInUnit], [], []);
  var U3: string:= TPath.Combine(D3, 'uOptIn.pas');
  var Cfg3: string:= TPath.Combine(D3, 'drag-lint-lint.json');
  var Pre3: string:= Txt(U3);
  TH12.Ascii(Cfg3, '{ "autofix_off": ["const-casing"] }');
  Lint(pRun, U3, TPath.Combine(D3, 'OffCfg.sqlite'), ['--config', Cfg3, '--fix', '--apply']);
  pRec.Add(LabD3, Txt(U3) = Pre3, '');
  pRec.Add(LabD3b, CM(Txt(U3), '\bwrStr\b'), '');

  var D4: string:= NewProject(pRun, 'Legacy', ['uOptIn.pas', OptInUnit], [], []);
  var U4: string:= TPath.Combine(D4, 'uOptIn.pas');
  var Cfg4: string:= TPath.Combine(D4, 'drag-lint-lint.json');
  TH12.Ascii(Cfg4, '{ "autofix": ["method-pascalcase"] }');
  O:= Lint(pRun, U4, TPath.Combine(D4, 'Legacy.sqlite'), ['--config', Cfg4, '--fix', '--fix-naming', '--apply']);
  pRec.Add(LabD4, CM(Txt(U4), 'WrStr'), '');
  pRec.Add(LabD5, TH12.Match(O, '"autofix" no longer gates fixes') and TH12.Match(O, 'autofix_off'), '');
end;

procedure AChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var D6: string:= NewProject(pRun, 'FormText', ['uForm.pas', FormUnit, 'uForm.dfm', DfmText], [], []);
  var O: string:= Lint(pRun, TPath.Combine(D6, 'uForm.pas'), TPath.Combine(D6, 'FormText.sqlite'), ['--fix', '--apply']);
  pRec.Add(LabA1, CM(Txt(TPath.Combine(D6, 'uForm.pas')), 'procedure queryAfterScroll') and CM(Txt(TPath.Combine(D6, 'uForm.dfm')), 'Handler = queryAfterScroll'), Say(O, 'skipped|autofix'));
  pRec.Add(LabA1b, TH12.Match(O, 'skipped \(dfm-unindexed\): 1'), Say(O, 'skipped|autofix'));

  var D7: string:= NewProject(pRun, 'FormBin', ['uForm.pas', FormUnit], ['uForm.dfm'], [BinaryDfm]);
  var P7: string:= TPath.Combine(D7, 'uForm.pas');
  var B7: string:= TPath.Combine(D7, 'uForm.dfm');
  var Pre: string:= Txt(P7);
  var Hb: TBytes:= TFile.ReadAllBytes(B7);
  O:= Lint(pRun, P7, TPath.Combine(D7, 'FormBin.sqlite'), ['--fix', '--apply']);
  pRec.Add(LabA2, (Txt(P7) = Pre) and SameBytes(TFile.ReadAllBytes(B7), Hb), '');
  pRec.Add(LabA3, TH12.Match(O, 'skipped \(dfm-referenced\): 1'), Say(O, 'skipped|autofix'));
end;

procedure BChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var D8: string:= NewProject(pRun, 'WithRead', ['uWith.pas', WithUnit], [], []);
  var Cfg8: string:= TPath.Combine(D8, 'drag-lint-lint.json');
  TH12.Ascii(Cfg8, NamingCfg);
  var U8: string:= TPath.Combine(D8, 'uWith.pas');
  var O: string:= Lint(pRun, U8, TPath.Combine(D8, 'WithRead.sqlite'), ['--config', Cfg8, '--rule', 'field-name-prefix', '--fix', '--apply']);
  var A: string:= Txt(U8);
  pRec.Add(LabB1, CM(A, '\bclient: Integer') and TH12.Match(A, 'Result:= client \+ 1'), '');
  pRec.Add(LabB2, TH12.Match(O, 'skipped \(with-block\): 1'), Say(O, 'skipped|autofix'));
  pRec.Add(LabB3, CM(A, '\bFOther: Integer') and (not CM(A, '\bother: Integer')), '');
end;

procedure UChecks(pRec: TC4Rec; const pRun: TRun);
begin
  var D9: string:= NewProject(pRun, 'FormUnidx', ['uForm.pas', FormUnit, 'uForm.dfm', DfmPlain, 'uChild.dfm', DfmChild], [], []);
  var P9: string:= TPath.Combine(D9, 'uForm.pas');
  var C9: string:= TPath.Combine(D9, 'uChild.dfm');
  var Pre9: string:= Txt(P9);
  var PreC9: string:= Txt(C9);
  var PreD9: string:= Txt(TPath.Combine(D9, 'uForm.dfm'));
  var O: string:= Lint(pRun, P9, TPath.Combine(D9, 'FormUnidx.sqlite'), ['--fix', '--apply']);
  pRec.Add(LabU1, (Txt(P9) = Pre9) and (Txt(C9) = PreC9) and (Txt(TPath.Combine(D9, 'uForm.dfm')) = PreD9), Say(O, 'skipped|autofix'));
  pRec.Add(LabU2, TH12.Match(O, 'skipped \(dfm-unindexed\): 1'), Say(O, 'skipped|autofix'));

  var D10: string:= NewProject(pRun, 'FormUnidxCtl', ['uForm.pas', FormUnit, 'uForm.dfm', DfmPlain, 'uChild.dfm', DfmOther], [], []);
  O:= Lint(pRun, TPath.Combine(D10, 'uForm.pas'), TPath.Combine(D10, 'FormUnidxCtl.sqlite'), ['--fix', '--apply']);
  pRec.Add(LabU3, CM(Txt(TPath.Combine(D10, 'uForm.pas')), 'procedure QueryAfterScroll') and
    (Txt(TPath.Combine(D10, 'uForm.dfm')) = DfmPlain.Replace(#10, #13#10)) and (not TH12.Match(O, 'dfm-unindexed')), Say(O, 'skipped|autofix'));
end;

procedure CChecks(pRec: TC4Rec; const pRun: TRun);  // dl:ok duplicate-code@5270 -- REVIEWED 2026-12-09 DTEST4F: repeated check block mirrors the runner's repeated block; one twin per runner
begin
  var D11: string:= NewProject(pRun, 'BareRead', ['uBare.pas', BareUnit], [], []);
  var Cfg11: string:= TPath.Combine(D11, 'drag-lint-lint.json');
  TH12.Ascii(Cfg11, NamingCfg);
  var U11: string:= TPath.Combine(D11, 'uBare.pas');
  var O: string:= Lint(pRun, U11, TPath.Combine(D11, 'BareRead.sqlite'), ['--config', Cfg11, '--rule', 'field-name-prefix', '--fix', '--apply']);
  var A: string:= Txt(U11);
  pRec.Add(LabC1, CM(A, '\bFClient: Integer') and CM(A, 'Result:= FClient \+ 1;'), Say(O, 'autofix'));
  pRec.Add(LabC2, not TH12.Match(O, 'bare field read'), '');
  pRec.Add(LabC3, TH12.Match('drag-lint: warning: field-name-prefix autofix may leave a bare field read', 'bare field read'), '');
end;

procedure TDLT4fs13RulesFixDefaultOnTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Root: string:= TDLWorkDir.New('t4fs13-fixon');
  try
    var Run: TRun;
    Run.Work:= TPath.Combine(Root, 'work');
    TDirectory.CreateDirectory(Run.Work);
    TDirectory.CreateDirectory(TPath.Combine(Root, 'lib'));
    Run.Lib:= TT4fDb.ScratchCopy(LibrarySource, TPath.Combine(Root, 'lib'));
    if Run.Lib = '' then
      raise EFileNotFoundException.Create('FATAL: platform library not found: ' + LibrarySource);
    Run.Exe:= TH12.NewEngine(TT3.Exe, TPath.Combine(Root, 'eng'), '');
    SetEnvironmentVariable(UngatedVar, '1');
    try
      RulesChecks(FRec, Run);
      DChecks(FRec, Run);
      AChecks(FRec, Run);
      BChecks(FRec, Run);
      UChecks(FRec, Run);
      CChecks(FRec, Run);
    finally
      SetEnvironmentVariable(UngatedVar, nil);
    end;
  finally
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLT4fs13RulesFixDefaultOnTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13RulesFixDefaultOnTest.T1RulesFixDefaultOnCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RulesFixDefaultOnCheck', [LabCatalog, LabO1, LabO2, LabO3, LabD1, LabD2, LabD3, LabD3b, LabD4, LabD5,
    LabA1, LabA1b, LabA2, LabA3, LabB1, LabB2, LabB3, LabU1, LabU2, LabU3, LabC1, LabC2, LabC3]);
  TDUnitX.RegisterTestFixture(TDLT4fs13RulesFixDefaultOnTest);

end.
