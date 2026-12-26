unit DLT.T2e2.EnumReadInsideWith;

/// <summary>enum-read-inside-with fires once on a bare enum value read inside `with U, <function result> do` (U of a type that is in no index: an undecidable target list), stays silent where the index binds the with-member (record / class / two-declaration target) or no member shadows, and honours a disabling config and the per-file --rule path.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (19 Checks -> 19 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_enum_read_inside_with.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fEnumReadInsideWithTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Line 15 cmdDelta is bound to the field TEwRec.cmdDelta, not the enum value.</summary>
    [Test] procedure R7RecordFieldBoundToField;
    /// <summary>Line 56 cmdPlain binds uEwTypes2.TEwDup.cmdPlain.</summary>
    [Test] procedure B5TieBreakBindsLastUnit;
    /// <summary>Line 63 cmdOther (with U, GetEwObj do; the type of U is in no index) is still bound to the enum value.</summary>
    [Test] procedure ResidualFunctionResultBoundToEnum;
    /// <summary>with U, GetEwObj do X := cmdOther fires once.</summary>
    [Test] procedure UndecidableTargetFiresOnce;
    /// <summary>The finding names the with-target member TEwObj.cmdOther.</summary>
    [Test] procedure NamesWithMember;
    /// <summary>The finding names the enum value TEwCmd.cmdOther.</summary>
    [Test] procedure NamesEnumValue;
    /// <summary>The finding is a warning.</summary>
    [Test] procedure IsWarning;
    /// <summary>The record site (15) is silent.</summary>
    [Test] procedure RecordSiteSilent;
    /// <summary>The class site (22) is silent.</summary>
    [Test] procedure ClassSiteSilent;
    /// <summary>An enum read in a with body with no same-named member is silent.</summary>
    [Test] procedure NoMemberSilent;
    /// <summary>TEwCmd.cmdDelta inside the with is silent.</summary>
    [Test] procedure QualifiedSilent;
    /// <summary>A with-member read that names no enum value is silent.</summary>
    [Test] procedure NotEnumSilent;
    /// <summary>A bare enum read outside any with is silent.</summary>
    [Test] procedure NoWithSilent;
    /// <summary>The two-declaration target (56) is silent.</summary>
    [Test] procedure TwoDeclarationTargetSilent;
    /// <summary>Exactly the one positive, nothing else.</summary>
    [Test] procedure ExactlyOnePositive;
    /// <summary>with-hides-outer-symbol is silent on the positive and the R7-closed sites.</summary>
    [Test] procedure OlderRuleSilentOnSites;
    /// <summary>lint <file> --rule enum-read-inside-with reports the positive.</summary>
    [Test] procedure PerFileRulePathReports;
    /// <summary>A disabling config reports no enum-read-inside-with.</summary>
    [Test] procedure DisablingConfigReportsNothing;
    /// <summary>The off run still produced other findings.</summary>
    [Test] procedure PositiveControlOffRunHasFindings;
  end;

implementation

// positive-control: enum-read-inside-with

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.WorkDir;

function HitAt(const pText: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var L: string in pText.Split([#10]) do
    if L.Contains('enum-read-inside-with') and L.Contains('uEwUse.pas:' + IntToStr(pLine) + ':') then
      Inc(Result);
end;

function Bind(const pDb, pName: string; pLine: Integer): string;
begin
  Result:= TT2e.Eng(['sql', '--db', pDb, '--query', 'select s.kind || '':'' || s.qualified_name from refs r join symbols s on s.id = r.symbol_id ' +
    'where r.name_text = ''' + pName + ''' and r.start_line = ' + IntToStr(pLine)]).Both.Trim;
end;

procedure TDLT2fEnumReadInsideWithTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('enumwith');
  var Src: string:= TPath.Combine(FWork, 'src');
  TT2e.Put(TPath.Combine(Src, 'uEwTypes.pas'), '''
    unit uEwTypes;
    interface
    type
      TEwCmd = (cmdDelta, cmdOther, cmdPlain);
      TEwDup = record
        cmdPlain: Integer;
      end;
      TEwRec = record
        cmdDelta: Integer;
        Caption : string;
      end;
      TEwObj = class
      public
        cmdOther: Integer;
        Caption : string;
      end;
    function GetEwObj: TEwObj;
    implementation
    function GetEwObj: TEwObj; begin Result := nil; end;
    end.
    ''');
  TT2e.Put(TPath.Combine(Src, 'uEwTypes2.pas'), '''
    unit uEwTypes2;
    interface
    type
      TEwDup = record
        cmdPlain: Integer;
        Tag     : Integer;
      end;
    implementation
    end.
    ''');
  var UseSrc: string:= TPath.Combine(Src, 'uEwUse.pas');
  TT2e.Put(UseSrc, '''
    unit uEwUse;
    interface
    uses uEwTypes, uEwTypes2, uEwMissing;
    procedure RecPositive(var R: TEwRec);
    procedure ObjPositive(const O: TEwObj);
    procedure NoMember(var R: TEwRec);
    procedure Qualified(var R: TEwRec);
    procedure NotEnum(var R: TEwRec);
    procedure NoWith;
    implementation
    procedure RecPositive(var R: TEwRec);
    var X: Integer;
    begin
      with R do
        X := cmdDelta;
      if X > 0 then R.Caption := 'a';
    end;
    procedure ObjPositive(const O: TEwObj);
    var X: Integer;
    begin
      with O do
        X := cmdOther;
      if X > 0 then O.Caption := 'b';
    end;
    procedure NoMember(var R: TEwRec);
    var C: TEwCmd;
    begin
      with R do
        C := cmdPlain;
      if C = cmdOther then R.Caption := 'c';
    end;
    procedure Qualified(var R: TEwRec);
    var C: TEwCmd;
    begin
      with R do
        C := TEwCmd.cmdDelta;
      if C = cmdOther then R.Caption := 'd';
    end;
    procedure NotEnum(var R: TEwRec);
    var S: string;
    begin
      with R do
        S := Caption;
      if S <> '' then R.cmdDelta := 1;
    end;
    procedure NoWith;
    var C: TEwCmd;
    begin
      C := cmdDelta;
      if C = cmdOther then Exit;
    end;
    procedure DupTarget(var D: TEwDup);
    var C: TEwCmd;
    begin
      with D do
        C := cmdPlain;
      if C = cmdOther then Exit;
    end;
    procedure FnTarget(const U: TEwUnindexed);
    var X: Integer;
    begin
      with U, GetEwObj do
        X := cmdOther;
      if X > 0 then Exit;
    end;
    end.
    ''');
  var Manifest: string:= TPath.Combine(FWork, 'manifest.drag-lint.json');
  TT2e.Put(Manifest, '{' + #10 +
    '  "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 },' + #10 +
    '  "indexes": { "outDir": "out", "sections": [ { "name": "SecEw", "db": "ew.sqlite", "include": ["src"] } ] }' + #10 + '}');
  var Db: string:= TPath.Combine(FWork, 'out\ew.sqlite');
  var CfgOff: string:= TPath.Combine(FWork, 'off.json');
  TT2e.Put(CfgOff, '{ "disabled": [ "enum-read-inside-with" ] }');
  TT2e.Eng(['index', '--all', '--config', Manifest, '--only', 'SecEw', '--jobs', '1'], FWork);
  Assert.IsTrue(TFile.Exists(Db), 'manifest index did not create ' + Db);
  var OnOut: string:= TT2e.Eng(['lint-all', '--db', Db, '--quiet'], FWork).Both;
  var OffOut: string:= TT2e.Eng(['lint-all', '--db', Db, '--config', CfgOff, '--quiet'], FWork).Both;
  var FileOut: string:= TT2e.Eng(['lint', UseSrc, '--db', Db, '--rule', 'enum-read-inside-with', '--quiet'], FWork).Both;
  var B15: string:= Bind(Db, 'cmdDelta', 15);
  var B56: string:= Bind(Db, 'cmdPlain', 56);  // dl:ok large-magic-number@bd46 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var B63: string:= Bind(Db, 'cmdOther', 63);  // dl:ok large-magic-number@6e02 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  var Total: Integer:= 0;
  var Hit63: string:= '';
  for var L: string in OnOut.Split([#10]) do
    if L.Contains('enum-read-inside-with') then
      begin
        Inc(Total);
        if L.Contains('uEwUse.pas:63:') then
          Hit63:= Hit63 + L;  // dl:ok concat-in-loop@da91 -- REVIEWED 2026-12-03 DTEST2e-B: two-iteration test accumulator
      end;
  FO.Rec('R7RecordFieldBoundToField', B15.Contains('field:uEwTypes.TEwRec.cmdDelta') and not B15.Contains('enum_value'), B15);
  FO.Rec('B5TieBreakBindsLastUnit', B56.Contains('field:uEwTypes2.TEwDup.cmdPlain') and not B56.Contains('enum_value'), B56);
  FO.Rec('ResidualFunctionResultBoundToEnum', B63.Contains('enum_value:uEwTypes.TEwCmd.cmdOther'), B63);
  FO.Rec('UndecidableTargetFiresOnce', HitAt(OnOut, 63) = 1, 'got ' + IntToStr(HitAt(OnOut, 63)) + ' of ' + IntToStr(Total) + ' total');  // dl:ok large-magic-number@d3ae, magic-literal@d3ae -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('NamesWithMember', Hit63.Contains('TEwObj.cmdOther'), Hit63);
  FO.Rec('NamesEnumValue', Hit63.Contains('TEwCmd.cmdOther'), Hit63);
  FO.Rec('IsWarning', Hit63.Contains('[warning]'), Hit63);
  FO.Rec('RecordSiteSilent', HitAt(OnOut, 15) = 0, 'line 15 fired');  // dl:ok magic-literal@f64b -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('ClassSiteSilent', HitAt(OnOut, 22) = 0, 'line 22 fired');  // dl:ok large-magic-number@4e44, magic-literal@4e44 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('NoMemberSilent', HitAt(OnOut, 29) = 0, 'line 29 fired: the rule fires on the population, not on shadowing');  // dl:ok large-magic-number@1522, magic-literal@1522 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('QualifiedSilent', HitAt(OnOut, 36) = 0, 'line 36 fired');  // dl:ok large-magic-number@db93, magic-literal@db93 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('NotEnumSilent', HitAt(OnOut, 43) = 0, 'line 43 fired');  // dl:ok large-magic-number@e5a5, magic-literal@e5a5 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('NoWithSilent', HitAt(OnOut, 49) = 0, 'line 49 fired');  // dl:ok large-magic-number@48e0, magic-literal@48e0 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('TwoDeclarationTargetSilent', HitAt(OnOut, 56) = 0, 'line 56 fired');  // dl:ok large-magic-number@87a7, magic-literal@87a7 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('ExactlyOnePositive', Total = 1, 'got ' + IntToStr(Total));
  var Overlap: Integer:= 0;
  for var L: string in OnOut.Split([#10]) do
    if L.Contains('with-hides-outer-symbol') and TRegEx.IsMatch(L, 'uEwUse\.pas:(15|22|56|63):') then
      Inc(Overlap);
  FO.Rec('OlderRuleSilentOnSites', Overlap = 0, 'with-hides-outer-symbol now covers the case: ' + IntToStr(Overlap));
  FO.Rec('PerFileRulePathReports', HitAt(FileOut, 63) = 1, 'per-file --rule path did not report line 63: ' + FileOut);  // dl:ok large-magic-number@dc15, magic-literal@dc15 -- REVIEWED 2026-12-03 DTEST2e-B: fixture line / column / count expectation copied from the twinned PowerShell runner
  FO.Rec('DisablingConfigReportsNothing', not OffOut.Contains('enum-read-inside-with'), 'still reported under the disabling config');
  FO.Rec('PositiveControlOffRunHasFindings', TRegEx.IsMatch(OffOut, ':\d+:\d+'), 'the off run was silent');
end;

procedure TDLT2fEnumReadInsideWithTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fEnumReadInsideWithTest.R7RecordFieldBoundToField;
begin
  FO.Expect('R7RecordFieldBoundToField');
end;

procedure TDLT2fEnumReadInsideWithTest.B5TieBreakBindsLastUnit;
begin
  FO.Expect('B5TieBreakBindsLastUnit');
end;

procedure TDLT2fEnumReadInsideWithTest.ResidualFunctionResultBoundToEnum;
begin
  FO.Expect('ResidualFunctionResultBoundToEnum');
end;

procedure TDLT2fEnumReadInsideWithTest.UndecidableTargetFiresOnce;
begin
  FO.Expect('UndecidableTargetFiresOnce');
end;

procedure TDLT2fEnumReadInsideWithTest.NamesWithMember;
begin
  FO.Expect('NamesWithMember');
end;

procedure TDLT2fEnumReadInsideWithTest.NamesEnumValue;
begin
  FO.Expect('NamesEnumValue');
end;

procedure TDLT2fEnumReadInsideWithTest.IsWarning;
begin
  FO.Expect('IsWarning');
end;

procedure TDLT2fEnumReadInsideWithTest.RecordSiteSilent;
begin
  FO.Expect('RecordSiteSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.ClassSiteSilent;
begin
  FO.Expect('ClassSiteSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.NoMemberSilent;
begin
  FO.Expect('NoMemberSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.QualifiedSilent;
begin
  FO.Expect('QualifiedSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.NotEnumSilent;
begin
  FO.Expect('NotEnumSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.NoWithSilent;
begin
  FO.Expect('NoWithSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.TwoDeclarationTargetSilent;
begin
  FO.Expect('TwoDeclarationTargetSilent');
end;

procedure TDLT2fEnumReadInsideWithTest.ExactlyOnePositive;
begin
  FO.Expect('ExactlyOnePositive');
end;

procedure TDLT2fEnumReadInsideWithTest.OlderRuleSilentOnSites;
begin
  FO.Expect('OlderRuleSilentOnSites');
end;

procedure TDLT2fEnumReadInsideWithTest.PerFileRulePathReports;
begin
  FO.Expect('PerFileRulePathReports');
end;

procedure TDLT2fEnumReadInsideWithTest.DisablingConfigReportsNothing;
begin
  FO.Expect('DisablingConfigReportsNothing');
end;

procedure TDLT2fEnumReadInsideWithTest.PositiveControlOffRunHasFindings;
begin
  FO.Expect('PositiveControlOffRunHasFindings');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fEnumReadInsideWithTest);

end.
