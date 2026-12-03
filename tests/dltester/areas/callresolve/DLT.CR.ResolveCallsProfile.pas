unit DLT.CR.ResolveCallsProfile;

/// <summary>`DRAGLINT_PROFILE_CALLS=1` adds per-stream profile lines to the resolve pass and
/// changes NOTHING in the resolved tables; the accessor_kind of var/out arguments is stored the
/// same with the switch on and off.</summary>
/// <remarks>Twin of tests\callresolve\run_resolve_calls_profile.ps1 (5 checks -> 5 tests, same
/// expectations and fixture). The switch is a process environment variable, set around each
/// in-process `index --resolve-only` call and restored afterwards. Category callresolve.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_resolve_calls_profile.ps1 twin.</summary>
  [TestFixture]
  [Category('callresolve')]
  TDLCrResolveCallsProfileTest = class
  strict private
    FWork: string;
    FLogOn: string;
    FLogOff: string;
    FDiff: string;
    FRowsTotal: Integer;
    FKindsOn: string;
    FKindsOff: string;
    function ResolveArm(const pTag, pDb, pDpr: string; pOn: Boolean; out pLog: string): string;
    function KindsOk(const pText: string): string;
  public
    /// <summary>Indexes the fixture and resolves it twice (switch on / off).</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1: with the switch ON the log has the main stream, arg-uses and TypeReceiverCore profile lines.</summary>
    [Test] procedure P1ProfileLinesPresent;
    /// <summary>P2: with the switch OFF there are no profile lines.</summary>
    [Test] procedure P2NoProfileLinesWhenOff;
    /// <summary>I1: the five resolved tables are identical with the switch on and off.</summary>
    [Test] procedure I1TablesIdentical;
    /// <summary>A1-on: accessor_kind of FCount at lines 17/18/19 is var-arg / out-arg / NULL (switch on).</summary>
    [Test] procedure A1AccessorKindsOn;
    /// <summary>A1-off: the same with the switch off.</summary>
    [Test] procedure A1AccessorKindsOff;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.CR,
  DLT.Engine,
  DLT.WorkDir;

const
  SWITCH = 'DRAGLINT_PROFILE_CALLS';
  QUERIES: array[0..4] of string = (
    'SELECT ref_id, target_symbol_id, confidence, receiver_type_symbol_id FROM call_edges ORDER BY ref_id',
    'SELECT ref_id, member_symbol_id, mode, accessor_symbol_id, accessor_kind, receiver_type_symbol_id FROM member_accesses ORDER BY ref_id',
    'SELECT id, symbol_id, receiver_text, external_target FROM refs ORDER BY id',
    'SELECT ref_id, type_symbol_id, type_qname, via FROM ref_types ORDER BY ref_id',
    'SELECT ref_id, receiver_ref_id FROM ref_receivers ORDER BY ref_id');
  TABLES: array[0..4] of string = ('call_edges', 'member_accesses', 'refs', 'ref_types', 'ref_receivers');

function TDLCrResolveCallsProfileTest.ResolveArm(const pTag, pDb, pDpr: string; pOn: Boolean; out pLog: string): string;
begin
  Result:= TPath.Combine(FWork, pTag + '.sqlite');
  TFile.Copy(pDb, Result, True);
  SetEnvironmentVariable(PChar(SWITCH), if pOn then PChar('1') else nil);
  try
    pLog:= TDLEngine.Run(['index', '--project', pDpr, '--db', Result, '--resolve-only'], FWork).Both;
  finally
    SetEnvironmentVariable(PChar(SWITCH), nil);
  end;
end;

function TDLCrResolveCallsProfileTest.KindsOk(const pText: string): string;
begin
  var V: Boolean:= TRegEx.IsMatch(pText, '(?m)^17\s+var-arg\s*$');
  var O: Boolean:= TRegEx.IsMatch(pText, '(?m)^18\s+out-arg\s*$');
  var N: Boolean:= TRegEx.IsMatch(pText, '(?m)^19\s+NULL\s*$');
  Result:= if V and O and N then '' else Format('line 17 var-arg %s, line 18 out-arg %s, line 19 NULL %s', [BoolToStr(V, True), BoolToStr(O, True), BoolToStr(N, True)]);
end;

procedure TDLCrResolveCallsProfileTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('calls-profile');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uVals.pas'), '''
      unit uVals;

      interface

      uses
        System.Classes;

      type
        TBox = class
        public
          FCount: Integer;
          FList: TStringList;
        end;

      procedure SetIt(var A: Integer);
      procedure GetIt(out A: Integer);
      procedure ByVal(A: Integer);

      implementation

      procedure SetIt(var A: Integer);
      begin
        A := A + 1;
      end;

      procedure GetIt(out A: Integer);
      begin
        A := 1;
      end;

      procedure ByVal(A: Integer);
      begin
      end;

      end.
      ''');
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'uUser.pas'), '''
      unit uUser;

      interface

      procedure Run;

      implementation

      uses
        uVals;

      procedure Run;
      var
        B: TBox;
      begin
        B := TBox.Create;
        SetIt(B.FCount);
        GetIt(B.FCount);
        ByVal(B.FCount);
        B.FList.Add('x');
        B.Free;
      end;

      end.
      ''');
  var Dpr: string:= TPath.Combine(FWork, 'ProfApp.dpr');
  TDLWorkDir.WriteAsciiCrlf(Dpr, '''
      program ProfApp;

      uses
        uVals in 'uVals.pas',
        uUser in 'uUser.pas';

      begin
        Run;
      end.
      ''');
  var Db: string:= TPath.Combine(FWork, 'p.sqlite');
  SetEnvironmentVariable(PChar(SWITCH), nil);
  Assert.AreEqual(0, TDLEngine.Run(['index', '--project', Dpr, '--db', Db], FWork).ExitCode, 'initial index exit');
  var DbOn: string:= ResolveArm('on', Db, Dpr, True, FLogOn);
  var DbOff: string:= ResolveArm('off', Db, Dpr, False, FLogOff);
  FDiff:= '';
  FRowsTotal:= 0;
  for var K: Integer:= 0 to High(QUERIES) do
  begin
    var A: string:= TPath.Combine(FWork, 'on.' + TABLES[K] + '.txt');
    var B: string:= TPath.Combine(FWork, 'off.' + TABLES[K] + '.txt');
    TDLEngine.Run(['sql', '--db', DbOn, '--query', QUERIES[K], '--limit', '100000000', '--output', A], FWork);
    TDLEngine.Run(['sql', '--db', DbOff, '--query', QUERIES[K], '--limit', '100000000', '--output', B], FWork);
    // The trailing "N row(s) in M ms" line carries a timing: compare the rows only.
    var RA: string:= '';
    var RB: string:= '';
    for var L: string in TFile.ReadAllText(A).Replace(#13#10, #10).Split([#10]) do
      if not TRegEx.IsMatch(L, '^\d+ row\(s\) in ') then
      begin
        RA:= RA + L + #10;
        Inc(FRowsTotal);
      end;
    for var L: string in TFile.ReadAllText(B).Replace(#13#10, #10).Split([#10]) do
      if not TRegEx.IsMatch(L, '^\d+ row\(s\) in ') then
        RB:= RB + L + #10;
    if RA <> RB then
      FDiff:= FDiff + TABLES[K] + ',';
  end;
  var Q: string:= 'SELECT r.start_line, ma.accessor_kind FROM member_accesses ma JOIN refs r ON r.id = ma.ref_id ' +
    'JOIN files f ON f.id = r.file_id WHERE f.path LIKE ''%uUser.pas'' AND r.name_text = ''FCount'' ORDER BY r.start_line';
  var KA: string:= TPath.Combine(FWork, 'on.kinds.txt');
  var KB: string:= TPath.Combine(FWork, 'off.kinds.txt');
  TDLEngine.Run(['sql', '--db', DbOn, '--query', Q, '--limit', '1000', '--output', KA], FWork);
  TDLEngine.Run(['sql', '--db', DbOff, '--query', Q, '--limit', '1000', '--output', KB], FWork);
  FKindsOn:= TFile.ReadAllText(KA);
  FKindsOff:= TFile.ReadAllText(KB);
end;

procedure TDLCrResolveCallsProfileTest.TearDownFixture;
begin
  SetEnvironmentVariable(PChar(SWITCH), nil);
  TDLWorkDir.Drop(FWork);
end;

procedure TDLCrResolveCallsProfileTest.P1ProfileLinesPresent;
begin
  var Main: Integer:= TRegEx.Matches(FLogOn, 'calls      profile: stream main\s+[\d.]+ s\s+1 entries').Count;
  var Argu: Integer:= TRegEx.Matches(FLogOn, 'calls      profile: stream arg-uses\s').Count;
  var Trc: TMatchCollection:= TRegEx.Matches(FLogOn, 'calls      profile: TypeReceiverCore\s+[\d.]+ s\s+(\d+) entries');
  var TrcN: Int64:= 0;
  if Trc.Count = 1 then
    TrcN:= StrToInt64Def(Trc[0].Groups[1].Value, 0);
  Assert.IsTrue((Main = 1) and (Argu = 1) and (TrcN > 0), Format('main %d, arg-uses %d, TypeReceiverCore entries %d', [Main, Argu, TrcN]));
end;

procedure TDLCrResolveCallsProfileTest.P2NoProfileLinesWhenOff;
begin
  Assert.IsTrue(FLogOn <> '', 'positive control: the ON arm produced a log');
  Assert.AreEqual(0, TRegEx.Matches(FLogOff, 'profile:').Count, 'profile lines with the switch off');
end;

procedure TDLCrResolveCallsProfileTest.I1TablesIdentical;
begin
  Assert.IsTrue((FDiff = '') and (FRowsTotal > 10), 'tables differing: ' + FDiff + ' ; dumped lines ' + IntToStr(FRowsTotal));  // dl:ok magic-literal@d56e -- REVIEWED 2026-12-03 DTEST1a: minimum dump size from the old runner check
end;

procedure TDLCrResolveCallsProfileTest.A1AccessorKindsOn;
begin
  Assert.AreEqual('', KindsOk(FKindsOn), FKindsOn);
end;

procedure TDLCrResolveCallsProfileTest.A1AccessorKindsOff;
begin
  Assert.AreEqual('', KindsOk(FKindsOff), FKindsOff);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLCrResolveCallsProfileTest);

end.
