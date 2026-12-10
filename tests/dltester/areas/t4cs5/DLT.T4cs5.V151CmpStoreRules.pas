unit DLT.T4cs5.V151CmpStoreRules;

/// <summary>Twin of run_v151_CMP_store_rules.ps1 (v151 lane CMP): the rules that need an index or a compiled resource, on the committed fixtures v151-CMP\store (interface-holder-of-non-refcounted, hides-ancestor-virtual, component-missing-free-notification, component-palette-icon with a .dcr the test writes). The expectations are the markers in the fixtures: a line ending in { (+) } must carry the finding, { (-) } must not, and each (+) line is re-run with the rule disabled and must then be absent (positive control).</summary>
/// <remarks>14 runner checks (the count follows the markers) -> 14 tests; the test ids are read from the fixture folder when the unit initialises, so a new marker is a new test. The runner's "(got: ...)" suffix is left out of the ids. Spawned engine; fixtures copied to a scratch folder and indexed there. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_CMP_store_rules.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5V151CmpStoreRulesTest = class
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
    procedure T1CmpStoreCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

type
  /// <summary>One unit / rule pair of the runner's $cases.</summary>
  TS5Case = record
    UnitName: string;
    Rule: string;
  end;

const
  ID_INDEX = 'fixture folder indexed into a temp DB';
  FIXTURES = 'tests\autotest\fixtures\v151-CMP\store';

function Cases: TArray<TS5Case>;
begin
  SetLength(Result, 4);  // dl:ok magic-literal@022c -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Result[0].UnitName:= 'USupports.pas';
  Result[0].Rule:= 'interface-holder-of-non-refcounted';
  Result[1].UnitName:= 'UCtor.pas';
  Result[1].Rule:= 'hides-ancestor-virtual';
  Result[2].UnitName:= 'UFreeNotify.pas';
  Result[2].Rule:= 'component-missing-free-notification';
  Result[3].UnitName:= 'UPalette.pas';
  Result[3].Rule:= 'component-palette-icon';
end;

/// <summary>The line numbers of the `{ (+) }` and `{ (-) }` markers of a fixture unit.</summary>
procedure Markers(const pFile: string; out pMust, pMustNot: TArray<Integer>);
begin
  pMust:= nil;
  pMustNot:= nil;
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  for var I: Integer:= 0 to High(Ls) do
    if TRegEx.IsMatch(Ls[I], '\{ \(\+\) \}\s*$') then
      pMust:= pMust + [I + 1]
    else if TRegEx.IsMatch(Ls[I], '\{ \(-\) \}\s*$') then
      pMustNot:= pMustNot + [I + 1];
end;

function IdFires(const pC: TS5Case; pLine: Integer): string;
begin
  Result:= pC.UnitName + ': ' + pC.Rule + ' fires at line ' + IntToStr(pLine);
end;

function IdSilent(const pC: TS5Case; pLine: Integer): string;
begin
  Result:= pC.UnitName + ': ' + pC.Rule + ' silent at line ' + IntToStr(pLine);
end;

function IdControl(const pC: TS5Case; pLine: Integer): string;
begin
  Result:= pC.UnitName + ': positive control -- with --disable ' + pC.Rule + ' line ' + IntToStr(pLine) + ' is gone';
end;

/// <summary>All check ids in the runner's order, from the markers of the committed fixtures.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_INDEX];
  for var C: TS5Case in Cases do
  begin
    var Must, MustNot: TArray<Integer>;
    Markers(TDLPaths.Repo(FIXTURES + '\' + C.UnitName), Must, MustNot);
    for var L: Integer in Must do
      Result:= Result + [IdFires(C, L)];
    for var L: Integer in MustNot do
      Result:= Result + [IdSilent(C, L)];
    for var L: Integer in Must do
      Result:= Result + [IdControl(C, L)];
  end;
end;

function InList(const pList: TArray<Integer>; pV: Integer): Boolean;
begin
  Result:= False;
  for var X: Integer in pList do
    if X = pV then
      Exit(True);
end;

/// <summary>Appends a little-endian 32-bit value.</summary>
procedure Put32(var pB: TBytes; pV: Cardinal);
begin
  pB:= pB + [Byte(pV), Byte(pV shr 8), Byte(pV shr 16), Byte(pV shr 24)];  // dl:ok magic-literal@ec80 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
end;

/// <summary>Appends a little-endian 16-bit value.</summary>
procedure Put16(var pB: TBytes; pV: Word);
begin
  pB:= pB + [Byte(pV), Byte(pV shr 8)];  // dl:ok magic-literal@04cf -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
end;

/// <summary>The runner's New-ResEntry: one resource entry of the given type, name and data.</summary>
function ResEntry(pType: Word; const pName: string; const pData: TBytes): TBytes;
begin
  var NameBytes: TBytes:= TEncoding.Unicode.GetBytes(pName + #0);
  var Hdr: Integer:= 8 + 4 + Length(NameBytes);  // dl:ok magic-literal@7817 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  if Hdr mod 4 <> 0 then  // dl:ok magic-literal@88b6 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Hdr:= Hdr + 4 - Hdr mod 4;  // dl:ok magic-literal@8c58 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Hdr:= Hdr + 16;  // dl:ok magic-literal@1465 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Result:= nil;
  Put32(Result, Length(pData));
  Put32(Result, Hdr);
  Put16(Result, $FFFF);  // dl:ok magic-literal@1030 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Put16(Result, pType);
  Result:= Result + NameBytes;
  while Length(Result) mod 4 <> 0 do  // dl:ok magic-literal@d76b -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Result:= Result + [0];
  Put32(Result, 0);
  Put16(Result, $1030);  // dl:ok magic-literal@424f -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Put16(Result, $0409);  // dl:ok magic-literal@c7c6 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Put32(Result, 0);
  Put32(Result, 0);
  Result:= Result + pData;
  while Length(Result) mod 4 <> 0 do  // dl:ok magic-literal@d76b -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Result:= Result + [0];
end;

procedure TDLT4cs5V151CmpStoreRulesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5cmpstore');
  try
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURES), '*.pas') do
      TFile.Copy(F, Fx.P(ExtractFileName(F)));
    var Empty: TBytes:= [0, 0, 0, 0, 32, 0, 0, 0, $FF, $FF, 0, 0, $FF, $FF, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];  // dl:ok magic-literal@eabe -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    S5PutBytes(Fx.P('UPalette.dcr'), Empty + ResEntry(2, 'TPALOK', [1, 2, 3, 4]));  // dl:ok magic-literal@dc50 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    var Db: string:= Fx.P('store.sqlite');
    var Ix: TDLProcResult:= S5Go(Fx, Fx.Work, ['index', Fx.Work, '--db', Db]);
    FRec.Add(ID_INDEX, (Ix.ExitCode = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.ExitCode));
    for var C: TS5Case in Cases do
    begin
      var Must, MustNot: TArray<Integer>;
      Markers(Fx.P(C.UnitName), Must, MustNot);
      var LintLines: TFunc<Boolean, TArray<Integer>>:= function(pDisable: Boolean): TArray<Integer>
        begin
          Result:= nil;
          var A: TArray<string>:= ['lint', Fx.P(C.UnitName), '--db', Db, '--rule', C.Rule];
          if pDisable then
            A:= A + ['--disable', C.Rule];
          for var F: TTwinFind in TT3.Finds(Fx, A) do
            if SameText(F.Rule, C.Rule) then
              Result:= Result + [F.Line];
        end;
      var Got: TArray<Integer>:= LintLines(False);
      var GotText: string:= '';
      for var G: Integer in Got do
        GotText:= GotText + IntToStr(G) + ',';
      for var L: Integer in Must do
        FRec.Add(IdFires(C, L), InList(Got, L), 'got: ' + GotText);
      for var L: Integer in MustNot do
        FRec.Add(IdSilent(C, L), not InList(Got, L), 'got: ' + GotText);
      var Off: TArray<Integer>:= LintLines(True);
      for var L: Integer in Must do
        FRec.Add(IdControl(C, L), not InList(Off, L), '');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs5V151CmpStoreRulesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5V151CmpStoreRulesTest.T1CmpStoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CmpStoreCheck', AllIds);  // dl:ok heavy-initialization@4f20 -- REVIEWED 2026-12-07 LINT168: DUnitX fixture registration: the initialization section reads the runner fixture once to build the expected-result registry, this is test code that only the DLTester1 runner links
  TDUnitX.RegisterTestFixture(TDLT4cs5V151CmpStoreRulesTest);

end.
