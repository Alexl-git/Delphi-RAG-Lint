unit DLT.T4bs2.Qcli142Guard;

/// <summary>Twin of run_qcli_142_guard.ps1 (DTEST4B slice 2, 1.68): the 1.42 query-CLI guard: the plain find-callers hint for a qualified name, property-reader semantics of find-callers (plain vs --resolved), the usages refusal without --db beside a manifest, and one usage per call site.</summary>
/// <remarks>Spawned HERMETIC engine (no drag-lint.json) on the uQ fixture; arm 3 runs a private copy of that engine with a manifest beside it, cwd in the scratch folder. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_qcli_142_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2Qcli142GuardTest = class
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
    procedure T1Qcli142GuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.T4bs2.Common;

function SitesOf(const pJson: string; out pCalls, pReads: Integer): TArray<string>;
begin
  var R: TArray<string>:= nil;
  pCalls:= 0;
  pReads:= 0;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    if J = nil then
      Exit(nil);
    for var Kind: string in ['calls', 'reads'] do
    begin
      var Arr: TJSONValue:= J.FindValue(Kind);
      if Arr is TJSONArray then
        for var E: TJSONValue in TJSONArray(Arr) do
        begin
          R:= R + [IntToStr(E.GetValue<Integer>('line', 0)) + ':' + IntToStr(E.GetValue<Integer>('col', 0))];
          if Kind = 'calls' then
            Inc(pCalls)
          else
            Inc(pReads);
        end;
    end;
  finally
    J.Free;
  end;
  Result:= R;
end;

procedure TDLT4bs2Qcli142GuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2qcli');
  try
    TT4.PutFix(Fx, 'qcli_uQ.pas', 'src\uQ.pas');
    var Src: string:= Fx.Text('src\uQ.pas');
    var Db: string:= Fx.P('q.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db], True);
    FRec.Add('fixture index built', (Ix.ExitCode = 0) and TFile.Exists(Db), 'exit=' + IntToStr(Ix.ExitCode));
    var R: TDLProcResult:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'THost.Feed', '--db', Db], True);
    FRec.Add('1 qualified plain find-callers still answers 0 (exit 1)', R.ExitCode = 1, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('1 the hint says the plain form wants the BARE name and names it', C4Rx(R.Both, 'hint:.*bare.*Feed'), R.Both);
    FRec.Add('1 the hint does not recommend usages with the dotted name', not C4Rx(R.Both, 'usages --name THost\.Feed'), R.Both);
    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'Feed', '--db', Db], True);
    FRec.Add('1 CONTROL bare name finds the calls', (R.ExitCode = 0) and C4Rx(R.Both, '[1-9]\d* caller\(s\)'), R.Both);
    FRec.Add('1 CONTROL a bare-name hit prints no hint', not C4Rx(R.Both, 'hint:'), R.Both);
    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'GetActive', '--db', Db], True);
    FRec.Add('2 plain find-callers on a getter answers only the property''s read specifier', (R.ExitCode = 0) and C4Rx(R.Both, '1 caller') and C4Rx(R.Both, 'read GetActive'), R.Both);
    FRec.Add('2 plain does not follow the property readers (owner default)', not C4Rx(R.Both, 'uQ\.Go'), R.Both);
    R:= TT3.Go(Fx, ['query', 'find-callers', '--name', 'GetActive', '--resolved', '--db', Db], True);
    FRec.Add('2 CONTROL --resolved finds the getter caller', (R.ExitCode = 0) and C4Rx(R.Both, 'uQ\.Go'), R.Both);
    // 3: a manifest beside a copy of the engine and no --db
    var Bare: string:= Fx.P('bare');
    TDirectory.CreateDirectory(Bare);
    var HermDir: string:= ExtractFileDir(TT3.HermeticExe);
    TFile.Copy(TT3.HermeticExe, TPath.Combine(Bare, 'drag-lint.exe'), True);
    for var Dll: string in TDirectory.GetFiles(HermDir, '*.dll') do
      TFile.Copy(Dll, TPath.Combine(Bare, ExtractFileName(Dll)), True);
    Fx.Put('bare\drag-lint.json', '{"indexes":{"sections":[{"name":"Fix","include":["' + StringReplace(Fx.P('src'), '\', '\\', [rfReplaceAll]) + '"],"db":"' + StringReplace(Db, '\', '\\', [rfReplaceAll]) + '"}]}}');
    var Cwd: string:= Fx.P('cwd');
    TDirectory.CreateDirectory(Cwd);
    var BareExe: string:= TPath.Combine(Bare, 'drag-lint.exe');
    var U: TDLProcResult:= TDLProcess.Run(BareExe, ['usages', '--name', 'Feed'], Cwd, 180000);  // dl:ok large-magic-number@0e6b, magic-literal@0e6b -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('3 usages with a manifest beside the exe and no --db exits 2', U.ExitCode = 2, 'exit=' + IntToStr(U.ExitCode));
    FRec.Add('3 the message says usages does not read the manifest and asks for --db', C4Rx(U.Both, 'does not read the manifest') and C4Rx(U.Both, '--db'), U.Both);
    U:= TDLProcess.Run(BareExe, ['query', 'find-callers', '--name', 'Feed'], Cwd, 180000);  // dl:ok large-magic-number@4cfa, magic-literal@4cfa -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('3 CONTROL find-callers with the same manifest answers without --db', (U.ExitCode = 0) and C4Rx(U.Both, '[1-9]\d* caller\(s\)'), 'exit=' + IntToStr(U.ExitCode) + ' ' + U.Both);
    // 4: one usage per call site
    var Calls, Reads: Integer;
    var Sites: TArray<string>:= SitesOf(TT3.Go(Fx, ['usages', '--name', 'Feed', '--db', Db, '--json'], True).StdOut, Calls, Reads);
    FRec.Add('4 four H.Feed(..) call sites are four usages, not eight', Calls + Reads = 4, Format('calls=%d reads=%d', [Calls, Reads]));  // dl:ok magic-literal@c4a6 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    FRec.Add('4 no position is listed twice', Length(TTwinKit.Dups(Sites)) = 0, string.Join(',', Sites));
    var LnTwo: Integer:= TT4.LineRx(Src, TRegEx.Escape('H.Feed(3); H.Feed(4);'));
    var OnLine: Integer:= 0;
    for var S: string in Sites do
      if S.StartsWith(IntToStr(LnTwo) + ':') then
        Inc(OnLine);
    FRec.Add('4 POSITIVE CONTROL two calls on one line (line 43) stay two usages', OnLine = 2, string.Join(',', Sites));
    var C2, R2: Integer;
    SitesOf(TT3.Go(Fx, ['usages', '--name', 'Raw', '--db', Db, '--json'], True).StdOut, C2, R2);
    FRec.Add('4 POSITIVE CONTROL a plain property read still counts', C2 + R2 >= 1, Format('calls=%d reads=%d', [C2, R2]));
    var LnOne: Integer:= TT4.LineRx(Src, '^  H\.Feed\(1\);');
    var Q: TDLProcResult:= TT3.Go(Fx, ['sql', '--query', 'SELECT kind FROM refs WHERE name_text=''Feed'' AND start_line=' + IntToStr(LnOne), '--db', Db, '--json'], True);
    FRec.Add('4 CONTROL the store still holds BOTH refs at the qualified site (read-time fix, no store change)', TRegEx.Matches(Q.Both, 'member-access|"call"').Count >= 2, Q.Both);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2Qcli142GuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2Qcli142GuardTest.T1Qcli142GuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1Qcli142GuardCheck', [
    'fixture index built', '1 qualified plain find-callers still answers 0 (exit 1)', '1 the hint says the plain form wants the BARE name and names it',
    '1 the hint does not recommend usages with the dotted name', '1 CONTROL bare name finds the calls', '1 CONTROL a bare-name hit prints no hint',
    '2 plain find-callers on a getter answers only the property''s read specifier', '2 plain does not follow the property readers (owner default)',
    '2 CONTROL --resolved finds the getter caller', '3 usages with a manifest beside the exe and no --db exits 2',
    '3 the message says usages does not read the manifest and asks for --db', '3 CONTROL find-callers with the same manifest answers without --db',
    '4 four H.Feed(..) call sites are four usages, not eight', '4 no position is listed twice', '4 POSITIVE CONTROL two calls on one line (line 43) stay two usages',
    '4 POSITIVE CONTROL a plain property read still counts', '4 CONTROL the store still holds BOTH refs at the qualified site (read-time fix, no store change)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2Qcli142GuardTest);

end.
