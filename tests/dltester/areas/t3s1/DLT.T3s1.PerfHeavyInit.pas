unit DLT.T3s1.PerfHeavyInit;

/// <summary>Twin of run_v161_perf_heavy_init.ps1: heavy-initialization reads each library name once, not once per (calling file, receiver, name) key; under DRAGLINT_PROFILE it prints "heavy-initialization: n library name read(s) for m lookup(s)" on stderr.</summary>
/// <remarks>Same five checks as the runner (5 checks -> 5 tests). Fixture: library unit uLibReg (LibOpen creates a TRegistry), 10 project units whose initialization calls LibOpen, and the quiet unit uQuiet. The engine is SPAWNED (TDLProcess, DLTESTER_ENGINE_EXE as the runner's -Exe, manifest and all); DRAGLINT_PROFILE and DRAGLINT_RULE_CACHE are set around the lint-all call only. Category t3s1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_perf_heavy_init.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s1')]
  TDLT3s1PerfHeavyInitTest = class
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
    procedure T1PerfHeavyInitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  UnitCount = 10;
  LibCall = 10;
  LibCol = 3;

procedure TDLT3s1PerfHeavyInitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s1heavyinit');
  try
    Fx.Put('lib\uLibReg.pas', 'unit uLibReg;'#10#10'interface'#10#10'procedure LibOpen;'#10#10'implementation'#10#10 +
      'procedure LibOpen;'#10'var'#10'  R: TObject;'#10'begin'#10'  R:= TRegistry.Create;'#10'end;'#10#10'end.'#10);
    for var I: Integer:= 1 to UnitCount do
      Fx.Put('src\uInit' + IntToStr(I) + '.pas', 'unit uInit' + IntToStr(I) + ';'#10#10'interface'#10#10'implementation'#10#10 +
        'uses uLibReg;'#10#10'initialization'#10'  LibOpen;'#10'end.'#10);
    Fx.Put('src\uQuiet.pas', 'unit uQuiet;'#10#10'interface'#10#10'implementation'#10#10'var'#10'  N: Integer;'#10#10'initialization'#10'  N:= 1;'#10'end.'#10);
    var Db: string:= Fx.P('hi.sqlite');
    var LibDb: string:= Fx.P('lib.sqlite');
    var LibIx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('lib'), '--db', LibDb]);
    var PrjIx: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('both indexes exit 0', (LibIx.ExitCode = 0) and (PrjIx.ExitCode = 0), 'lib=' + IntToStr(LibIx.ExitCode) + ' project=' + IntToStr(PrjIx.ExitCode));

    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    SetEnvironmentVariable('DRAGLINT_RULE_CACHE', '0');
    var Lr: TDLProcResult;
    try
      Lr:= TT3.Go(Fx, ['lint-all', '--db', Db, '--db', LibDb, '--rule', 'heavy-initialization', '--json']);
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
      SetEnvironmentVariable('DRAGLINT_RULE_CACHE', nil);
    end;
    var M: TMatch:= TRegEx.Match(Lr.StdErr, 'heavy-initialization: (\d+) library name read\(s\) for (\d+) lookup\(s\)');
    FRec.Add('profile line printed', M.Success, 'no line');
    FRec.Add('each library name read once: 1 read for 10 lookups', M.Success and (M.Groups[1].Value = '1') and (M.Groups[2].Value = '10'),
      (if M.Success then M.Groups[1].Value + ' read(s) for ' + M.Groups[2].Value + ' lookup(s)' else 'no line'));

    var Heavy: Integer:= 0;
    var Good: Integer:= 0;
    var Quiet: Integer:= 0;
    var Units: TArray<string>:= nil;
    var B: Integer:= Lr.StdOut.IndexOf('[');
    var J: TJSONValue:= (if B >= 0 then TJSONObject.ParseJSONValue(Lr.StdOut.Substring(B)) else nil);
    try
      if J is TJSONArray then
        for var V: TJSONValue in TJSONArray(J) do
        begin
          var Rule: string:= C4Str(V, 'rule_id');
          if Rule = '' then
            Rule:= C4Str(V, 'rule');
          if Rule <> 'heavy-initialization' then
            Continue;
          Inc(Heavy);
          var Name: string:= ExtractFileName(C4Str(V, 'file_path').Replace('/', '\'));
          if TRegEx.IsMatch(Name, '^uInit\d+\.pas$') then
          begin
            if TRegEx.IsMatch(C4Str(V, 'message'), 'registry \(uLibReg\.LibOpen\)') and (C4Int(V, 'start_line') = LibCall) and (C4Int(V, 'start_col') = LibCol) then
              Inc(Good);
            if not TTwinKit.Has(Units, Name) then
              Units:= Units + [Name];
          end;
          if SameText(Name, 'uQuiet.pas') then
            Inc(Quiet);
        end;
    finally
      J.Free;
    end;
    FRec.Add('positive control: 10 findings, one per uInit unit, registry via uLibReg.LibOpen at the own call (10:3)',
      (Heavy = UnitCount) and (Good = UnitCount) and (Length(Units) = UnitCount),
      'findings=' + IntToStr(Heavy) + ' good=' + IntToStr(Good) + ' units=' + IntToStr(Length(Units)));
    FRec.Add('negative control: uQuiet has no finding', Quiet = 0, 'got=' + IntToStr(Quiet));
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s1PerfHeavyInitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s1PerfHeavyInitTest.T1PerfHeavyInitCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PerfHeavyInitCheck', ['both indexes exit 0', 'profile line printed', 'each library name read once: 1 read for 10 lookups',
    'positive control: 10 findings, one per uInit unit, registry via uLibReg.LibOpen at the own call (10:3)', 'negative control: uQuiet has no finding']);
  TDUnitX.RegisterTestFixture(TDLT3s1PerfHeavyInitTest);

end.
