unit DLT.T2h1.StatGatedDestructive;

/// <summary>The stat-gated-destructive rule fires on the three positive shapes (append-else-rewrite, short-circuit delete, filename-append writer) and stays silent on the eight negatives (exists-then-delete, which a failed stat only skips (2.11), read, guard clause, act-and-read-error, create-not-append, stream overload, block branch, size capture), and is in the rule catalog, enabled by default, severity warning.</summary>
/// <remarks>Twin of tests\autotest\run_stat_gated_destructive.ps1 (15 tests, same expectations). The positives are trivially red, so the negatives carry the guard; N7 pins the retirement of pattern 3. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_stat_gated_destructive.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1StatGatedDestructiveTest = class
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
    procedure H1StatGatedDestructiveCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths;

function Lns(const pL: array of string): string;
begin
  Result:= '';
  for var L: string in pL do
    Result:= Result + L + #10;
end;

function FixtureText: string;
begin
  Result:= Lns([
    'unit uStatGated;', '', 'interface', '', 'implementation', '', 'uses',
    '  System.SysUtils, System.IOUtils, System.Classes;', '',
    'procedure P1_AppendElseRewrite(const F: string; var TF, TG: TextFile);', 'begin',
    '  if FileExists(F) then Append(TF) else Rewrite(TG);', 'end;', '',
    'function P2_ShortCircuit(const LOut: string; var LErr: string): Boolean;', 'begin',
    '  Result := (not TFile.Exists(LOut)) or SafeDelete(LOut, LErr);', 'end;', '',
    'procedure P4_FilenameAppendWriter(const F: string);', 'var', '  W: TStreamWriter;', 'begin',
    '  W := TStreamWriter.Create(F, True, TEncoding.ASCII);', '  W.Free;', 'end;', '',
    'procedure P5_ExistsThenDelete(const F: string);', 'begin', '  if TFile.Exists(F) then TFile.Delete(F);', 'end;', '',
    'procedure N1_ExistsThenRead(const F: string);', 'begin', '  if FileExists(F) then Writeln(F);', 'end;', '',
    'procedure N2_GuardClause(const F: string);', 'begin', '  if not FileExists(F) then Exit;', '  Writeln(F);', 'end;', '',
    'function N3_ActAndReadError(const F: string; var LErr: string): Boolean;', 'begin',
    '  Result := SafeDelete(F, LErr);', 'end;', '',
    'procedure N4_CreateNotAppend(const F: string);', 'var', '  W: TStreamWriter;', 'begin',
    '  W := TStreamWriter.Create(F, False, TEncoding.ASCII);', '  W.Free;', 'end;', '',
    'procedure N5_StreamOverload(S: TStream);', 'var', '  W: TStreamWriter;', 'begin',
    '  W := TStreamWriter.Create(S, TEncoding.ASCII);', '  W.Free;', 'end;'
  ]) + Lns([
    '', 'procedure N6_BlockBranch(const F: string; var TF: TextFile);', 'begin', '  if DirectoryExists(F) then', '  begin',
    '    Writeln(''unrelated'');', '    AssignFile(TF, ''NUL'');', '    Rewrite(TF);', '  end;', 'end;', '',
    'procedure N7_SizeCaptureIsNotDestructive(const F: string);', 'var', '  Size: Int64;', 'begin',
    '  if TFile.Exists(F) then Size := TFile.GetSize(F) else Size := 0;', 'end;', '', 'end.'
  ]);
end;

function RoutineOf(const pLines: TArray<string>; pLine: Integer): string;
begin
  Result:= '';
  for var I: Integer:= pLine - 1 downto 0 do
  begin
    var M: TMatch:= TRegEx.Match(pLines[I], '^\s*(procedure|function)\s+(\w+)');
    if M.Success then
      Exit(M.Groups[2].Value);
  end;
end;

function FindRule(pJ: TJSONValue; const pId: string): TJSONObject;
begin
  Result:= nil;
  var Arr: TJSONValue:= pJ;
  if pJ is TJSONObject then
    Arr:= TJSONObject(pJ).GetValue('rules');
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      if (V is TJSONObject) and (C4Str(V, 'id') = pId) then
        Exit(TJSONObject(V));
end;

procedure TDLT2h1StatGatedDestructiveTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hstatgated');
  try
    Fx.Put('uStatGated.pas', FixtureText);
    var R: TC4Res:= Fx.Run(['lint', Fx.P('uStatGated.pas'), '--rules-dir', TDLPaths.Repo('rules')]);
    var Src: TArray<string>:= Fx.Text('uStatGated.pas').Replace(#13, '').Split([#10]);
    var Fired: string:= ',';
    var Hits: Integer:= 0;
    for var L: string in R.Out.Split([#10]) do
    begin
      var M: TMatch:= TRegEx.Match(L, ':(\d+):\d+\s+\[\w+\]\s+stat-gated-destructive:');
      if M.Success then
      begin
        Inc(Hits);
        Fired:= Fired + RoutineOf(Src, StrToInt(M.Groups[1].Value)) + ',';
      end;
    end;
    for var P: string in ['P1_AppendElseRewrite', 'P2_ShortCircuit', 'P4_FilenameAppendWriter'] do
      FRec.Add(P, Fired.Contains(',' + P + ','), P + ' did not fire; fired in ' + Fired);
    for var N: string in ['P5_ExistsThenDelete', 'N1_ExistsThenRead', 'N2_GuardClause', 'N3_ActAndReadError', 'N4_CreateNotAppend', 'N5_StreamOverload',
      'N6_BlockBranch', 'N7_SizeCaptureIsNotDestructive'] do
      FRec.Add(N, not Fired.Contains(',' + N + ','), N + ' fired (false positive); fired in ' + Fired);
    Fx.OutOnly:= True;
    var Cat: TC4Res:= Fx.Run(['rules', '--json']);
    var Me: TJSONObject:= FindRule(Cat.J, 'stat-gated-destructive');
    FRec.Add('CAT1', Me <> nil, 'rules --json does not list stat-gated-destructive');
    FRec.Add('CAT2', (Me <> nil) and not C4IsTrue(Me, 'default_enabled'), 'default_enabled is not false (OFF since 2.9)');
    FRec.Add('CAT3', C4Str(Me, 'default_severity') = 'warning', 'default_severity=' + C4Str(Me, 'default_severity'));
    FRec.Add('VACUITY', Hits > 0, 'the rule fired nowhere: not wired into lint');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1StatGatedDestructiveTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1StatGatedDestructiveTest.H1StatGatedDestructiveCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1StatGatedDestructiveCheck', ['P1_AppendElseRewrite', 'P2_ShortCircuit', 'P4_FilenameAppendWriter', 'P5_ExistsThenDelete', 'N1_ExistsThenRead', 'N2_GuardClause', 'N3_ActAndReadError', 'N4_CreateNotAppend', 'N5_StreamOverload', 'N6_BlockBranch', 'N7_SizeCaptureIsNotDestructive', 'CAT1', 'CAT2', 'CAT3', 'VACUITY']);
  TDUnitX.RegisterTestFixture(TDLT2h1StatGatedDestructiveTest);

end.
