unit DLT.T4as1.InfoDbUnreadable;

/// <summary>Twin of run_info_db_unreadable.ps1: `info --json` over a garbage DB file plus a missing one reports both without FATAL (garbage = unreadable and present, missing = missing), exit 0; a missing DB alone is verdict missing.</summary>
/// <remarks>Same 5 checks as the runner (B1, A1-A4). The engine is SPAWNED in the scratch folder. Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_info_db_unreadable.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1InfoDbUnreadableTest = class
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
    procedure T1InfoUnreadableCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T4as1.Common;

/// <summary>The "indexes" entries of the info JSON as path|verdict|present.</summary>
function Verdicts(const pText: string): TArray<string>;
begin
  Result:= nil;
  var I: Integer:= pText.IndexOf('{"schema"');
  if I < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pText.Substring(I));
  try
    var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('indexes'));
    if Arr is TJSONArray then
      for var E: TJSONValue in TJSONArray(Arr) do
        Result:= Result + [C4Str(E, 'path') + '|' + C4Str(E, 'verdict') + '|' + (if E.FindValue('present') is TJSONTrue then 'true' else 'false')];
  finally
    J.Free;
  end;
end;

/// <summary>The verdict (and present flag) recorded for a path.</summary>
function VerdictOf(const pAll: TArray<string>; const pPath: string): string;
begin
  Result:= '';
  for var S: string in pAll do
    if S.StartsWith(pPath + '|') then
      Exit(S.Substring(pPath.Length + 1));
end;

procedure TDLT4as1InfoDbUnreadableTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1infodb');
  try
    var Garbage: string:= Fx.P('garbage.sqlite');
    var Missing: string:= Fx.P('missing.sqlite');
    var Bytes: TBytes:= nil;
    SetLength(Bytes, 200);  // dl:ok large-magic-number@84e9, magic-literal@84e9 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    for var I: Integer:= 0 to 199 do  // dl:ok large-magic-number@bc3c, magic-literal@bc3c -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
      Bytes[I]:= I + 1;
    TFile.WriteAllBytes(Garbage, Bytes);

    var B: TDLProcResult:= TT4.Go(Fx, ['info', '--json', '--db', Missing]);
    var Bv: TArray<string>:= Verdicts(B.StdOut);
    FRec.Add('B1 one index, verdict missing', (Length(Bv) = 1) and VerdictOf(Bv, Missing).StartsWith('missing|'), 'exit=' + IntToStr(B.ExitCode));
    var A: TDLProcResult:= TT4.Go(Fx, ['info', '--json', '--db', Garbage, '--db', Missing]);
    var Av: TArray<string>:= Verdicts(A.StdOut);
    FRec.Add('A1 no FATAL, exit 0', (not A.Both.Contains('FATAL')) and (A.ExitCode = 0), 'exit=' + IntToStr(A.ExitCode));
    FRec.Add('A2 both indexes reported', Length(Av) = 2, 'n=' + IntToStr(Length(Av)));
    FRec.Add('A3 garbage -> unreadable, present', VerdictOf(Av, Garbage) = 'unreadable|true', VerdictOf(Av, Garbage));
    FRec.Add('A4 missing still -> missing', VerdictOf(Av, Missing).StartsWith('missing|'), VerdictOf(Av, Missing));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1InfoDbUnreadableTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1InfoDbUnreadableTest.T1InfoUnreadableCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1InfoUnreadableCheck', ['B1 one index, verdict missing', 'A1 no FATAL, exit 0', 'A2 both indexes reported', 'A3 garbage -> unreadable, present', 'A4 missing still -> missing']);
  TDUnitX.RegisterTestFixture(TDLT4as1InfoDbUnreadableTest);

end.
