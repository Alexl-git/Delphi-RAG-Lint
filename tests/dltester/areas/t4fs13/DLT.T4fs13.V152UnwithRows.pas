unit DLT.T4fs13.V152UnwithRows;

/// <summary>Twin of run_v152_UNWITH_rows.ps1 (1.52 UNWITH): `lint --fix --fix-rule with-statement` is `unwith` (same summary as `unwith --plan`, exit 0); `unwith --plan --exclude-under <dir>` leaves out every file under the folder (positive control: the plain plan holds the gen\ sites), an explicit --in is never excluded, a non-matching folder is a no-op.</summary>
/// <remarks>Twin of run_v152_UNWITH_rows.ps1; 9 checks as the runner (1:1, same labels). The runner's -LibraryDb is a scratch COPY of the platform library DB (DLT.T3s5b.Common TT3s5bLib: one copy per process, never the real file); the runner's SKIP without the library is the twin's Assert.Pass. Fixture tests\fixtures\refactor\unwith copied to a scratch folder with UwRefused.pas moved into gen\. Category t4fs13.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_UNWITH_rows.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs13')]
  TDLT4fs13V152UnwithRowsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S13UnwithRowsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

const
  IdCtlGen = 'control: the plain plan holds gen\ sites';
  IdCtlCase = 'control: the plain plan holds UwCases sites';
  IdB1 = '(b) --exclude-under drops every gen\ site';
  IdB2 = '(b) ... and keeps the UwCases sites';
  IdB3 = '(b) forward slashes and case are accepted';
  IdC = '(c) --in under an excluded folder is still planned';
  IdD = '(d) a non-matching --exclude-under is a no-op';
  IdA1 = '(a) lint --fix --fix-rule with-statement (no --apply) exits 0';
  IdA2 = '(a) it prints the unwith summary, equal to `unwith --plan`';
  GenRx = '\\gen\\';  // dl:ok hardcoded-absolute-path@6ef8 -- REVIEWED 2026-12-09 DTEST4F: a regex fragment matching the gen folder inside a reported file path, never opened
  MinGenSites = 20;
  MinCaseSites = 11;

{ The runner's Last-Json: the last stdout line that starts with '{', parsed (nil when none). }
function LastJson(const pOut: string): TJSONValue;
begin
  var Json: string:= '';
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if L.StartsWith('{') then
      Json:= L;
  Result:= TJSONObject.ParseJSONValue(Json);
end;

{ Sites of a plan whose file matches the pattern (case-insensitive, as -like). }
function SiteCount(pPlan: TJSONValue; const pFileRx: string): Integer;
begin
  Result:= 0;
  if pPlan is TJSONObject then  // dl:ok collapsible-if@1e69 -- REVIEWED 2026-12-09 DTEST4F: nested if keeps the runner's two separate arms
    if TJSONObject(pPlan).GetValue('sites') is TJSONArray then
      for var S: TJSONValue in TJSONArray(TJSONObject(pPlan).GetValue('sites')) do
        if (S is TJSONObject) and (TJSONObject(S).GetValue('file') <> nil) and
           TRegEx.IsMatch(TJSONObject(S).GetValue('file').Value, pFileRx, [roIgnoreCase]) then
          Inc(Result);
end;

function UnwithSummaries(const pOut: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pOut.Replace(#13#10, #10).Split([#10]) do
    if TRegEx.IsMatch(L, '^unwith: \d+ with statement') then
      Result:= Result + [L];
end;

procedure TDLT4fs13V152UnwithRowsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  if not TT3s5bLib.Available then
    Exit;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs13-unwith');
  var SavedHidden: string:= GetEnvironmentVariable('UW_HIDDEN');
  Winapi.Windows.SetEnvironmentVariable('UW_HIDDEN', nil);
  try
    var Eng: string:= TT3.Exe;
    var Work: string:= Fx.Work;
    var Lib: string:= TT3s5bLib.Path;
    TDirectory.CreateDirectory(Fx.P('gen'));
    Fx.CopyFixture('tests\fixtures\refactor\unwith');
    TFile.Move(Fx.P('UwRefused.pas'), Fx.P('gen\UwRefused.pas'));
    for var F: string in ['UwDemo.dpr', 'UwDemo.dproj'] do
      TFile.WriteAllText(Fx.P(F), TFile.ReadAllText(Fx.P(F), TEncoding.ASCII).Replace('UwRefused.pas', 'gen\UwRefused.pas'), TEncoding.ASCII);
    var Db: string:= TT4fDb.Guard(Fx.P('uw.sqlite'));
    var Ix: TDLProcResult:= TDLProcess.Run(Eng, ['index', '--project', Fx.P('UwDemo.dproj'), '--db', Db], Work);
    if Ix.ExitCode <> 0 then
      raise EInvalidOpException.Create('FATAL: index failed');

    var All: TJSONValue:= LastJson(TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--json', '--library-db', Lib], Work).StdOut);
    var GenSites: Integer:= SiteCount(All, GenRx);
    var CaseSites: Integer:= SiteCount(All, 'UwCases\.pas$');
    FRec.Add(IdCtlGen, GenSites >= MinGenSites, 'gen sites ' + IntToStr(GenSites));
    FRec.Add(IdCtlCase, CaseSites >= MinCaseSites, 'case sites ' + IntToStr(CaseSites));

    var Ex: TJSONValue:= LastJson(TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--json', '--library-db', Lib, '--exclude-under', Fx.P('gen')], Work).StdOut);
    FRec.Add(IdB1, (Ex <> nil) and (SiteCount(Ex, GenRx) = 0), 'left ' + IntToStr(SiteCount(Ex, GenRx)));
    FRec.Add(IdB2, (Ex <> nil) and (SiteCount(Ex, 'UwCases\.pas$') = CaseSites));
    var Ex2: TJSONValue:= LastJson(TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--json', '--library-db', Lib, '--exclude-under', Work.Replace('\', '/') + '/GEN/'], Work).StdOut);
    FRec.Add(IdB3, (Ex2 <> nil) and (SiteCount(Ex2, GenRx) = 0));

    var InP: TJSONValue:= LastJson(TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--json', '--library-db', Lib, '--in', Fx.P('gen\UwRefused.pas'), '--exclude-under', Fx.P('gen')], Work).StdOut);
    FRec.Add(IdC, (InP <> nil) and (SiteCount(InP, '.') >= MinGenSites), 'sites ' + IntToStr(SiteCount(InP, '.')));

    var No: TJSONValue:= LastJson(TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--json', '--library-db', Lib, '--exclude-under', Fx.P('nothing-here')], Work).StdOut);
    FRec.Add(IdD, (No <> nil) and (SiteCount(No, '.') = SiteCount(All, '.')), IntToStr(SiteCount(No, '.')) + ' vs ' + IntToStr(SiteCount(All, '.')));

    var L: TDLProcResult:= TDLProcess.Run(Eng, ['lint', '--fix', '--fix-rule', 'with-statement', '--db', Db, '--in', Fx.P('UwCases.pas'), '--library-db', Lib], Work);
    var U: TDLProcResult:= TDLProcess.Run(Eng, ['unwith', '--db', Db, '--plan', '--in', Fx.P('UwCases.pas'), '--library-db', Lib], Work);
    var LSum: TArray<string>:= UnwithSummaries(L.StdOut);
    var USum: TArray<string>:= UnwithSummaries(U.StdOut);
    FRec.Add(IdA1, L.ExitCode = 0, 'exit ' + IntToStr(L.ExitCode));
    FRec.Add(IdA2, (Length(LSum) = 1) and (Length(USum) = 1) and (LSum[0] = USum[0]), 'lint ' + string.Join('|', LSum) + ' unwith ' + string.Join('|', USum));
    All.Free;
    Ex.Free;
    Ex2.Free;
    InP.Free;
    No.Free;
  finally
    if SavedHidden <> '' then
      Winapi.Windows.SetEnvironmentVariable('UW_HIDDEN', PChar(SavedHidden));
    Fx.Free;
  end;
end;

procedure TDLT4fs13V152UnwithRowsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs13V152UnwithRowsTest.T1S13UnwithRowsCheck(const pId: string);
begin
  if not TT3s5bLib.Available then
  begin
    Assert.Pass('SKIP: no platform library ' + TT3s5bLib.Source);
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S13UnwithRowsCheck', [IdCtlGen, IdCtlCase, IdB1, IdB2, IdB3, IdC, IdD, IdA1, IdA2]);
  TDUnitX.RegisterTestFixture(TDLT4fs13V152UnwithRowsTest);

end.
