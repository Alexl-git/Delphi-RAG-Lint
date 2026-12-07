unit DLT.T4cs1.FixUtf8Uses;

/// <summary>Twin of run_fixutf8_uses.ps1 (lane CLIFIX C3 #18): the uses fixers read a source through the applier's decoder, not as ANSI. A UTF-8 file whose uses line carries a non-ASCII comment must be FIXED (the unused unit entry removed), not declined: the rule reports the helper unit in the ASCII twin and the UTF-8 file (positive control), the ASCII twin is fixed (the fixture is removable), the UTF-8 file is fixed, stays valid UTF-8 and keeps the non-ASCII bytes of its comments, and only the helper line(s) left it.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1 (ids = the runner's Check names). The fixture tests\autotest\fixtures\fixutf8 is ASCII; {{AE}} / {{UE}} become UTF-8 at run time. Every engine call is a spawned hermetic engine (DLT.T3s1.Common TT3.Go); the fix runs with the case folder as cwd and --no-compile-gate --no-backup, as the runner does. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_fixutf8_uses.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1FixUtf8UsesTest = class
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
    procedure T1FixUtf8Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Math,
  DLT.Paths,
  DLT.T3s1.Common,
  DLT.TwinKit;

const
  ID_ASCII_INDEX = 'ascii index';
  ID_UTF8_INDEX = 'utf8 index';
  ID_U1A = 'U1 positive control: rule reports uUtf8Helper (ASCII twin)';
  ID_U1U = 'U1 positive control: rule reports uUtf8Helper (UTF-8 file)';
  ID_U2 = 'U2 ASCII twin: unit entry removed';
  ID_U3 = 'U3 UTF-8 file: unit entry removed';
  ID_U4 = 'U4 still valid UTF-8 with both non-ASCII comments';
  ID_U5 = 'U5 only the helper line(s) left the file; all others byte-identical';
  AE = $E4;
  UE = $FC;
  MAX_DROPPED = 2;

type
  /// <summary>One planted case folder.</summary>
  TFuCase = record
    Dir, Db, FileName: string;
    IndexExit: Integer;
  end;

/// <summary>New-Case of the runner: the fixture units with {{AE}}/{{UE}} substituted, UTF-8 without BOM, indexed.</summary>
function NewCase(pFx: TC4Fx; const pName, pAe, pUe: string): TFuCase;
begin
  Result.Dir:= pFx.P(pName);
  TDirectory.CreateDirectory(Result.Dir);
  var Enc: TEncoding:= TUTF8Encoding.Create(False);
  try
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\autotest\fixtures\fixutf8'), '*.pas') do
    begin
      var T: string:= TFile.ReadAllText(F).Replace('{{AE}}', pAe).Replace('{{UE}}', pUe);
      TFile.WriteAllBytes(Result.Dir + '\' + ExtractFileName(F), Enc.GetBytes(T));
    end;
  finally
    Enc.Free;
  end;
  Result.Db:= Result.Dir + '\_case.sqlite';
  Result.FileName:= Result.Dir + '\uUtf8Uses.pas';
  Result.IndexExit:= TT3.Go(pFx, ['index', Result.Dir, '--db', Result.Db], True).ExitCode;
end;

/// <summary>Fire-Count: unused-unit-in-uses findings naming uUtf8Helper in uUtf8Uses.pas.</summary>
function FireCount(pFx: TC4Fx; const pC: TFuCase): Integer;
begin
  Result:= 0;
  var Txt: string:= TT3.Go(pFx, ['lint-all', '--db', pC.Db, '--rule', 'unused-unit-in-uses', '--format', 'json'], True).StdOut;
  var B: Integer:= Txt.IndexOf('[');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    if J is TJSONArray then
      for var V: TJSONValue in TJSONArray(J) do
        if (V is TJSONObject)
          and (TJSONObject(V).GetValue<string>('rule', '') = 'unused-unit-in-uses')
          and TJSONObject(V).GetValue<string>('file_path', '').EndsWith('uUtf8Uses.pas', True)
          and TJSONObject(V).GetValue<string>('message', '').Contains('''uUtf8Helper''') then
          Inc(Result);
  finally
    J.Free;
  end;
end;

/// <summary>Apply-Fix: lint-all --fix --fix-rule unused-unit-in-uses --apply in the case folder.</summary>
procedure ApplyFix(pFx: TC4Fx; const pC: TFuCase);
begin
  var Old: string:= pFx.Cwd;
  pFx.Cwd:= pC.Dir;
  try
    TT3.Go(pFx, ['lint-all', '--db', pC.Db, '--fix', '--fix-rule', 'unused-unit-in-uses', '--apply', '--no-compile-gate', '--no-backup'], True);
  finally
    pFx.Cwd:= Old;
  end;
end;

procedure TDLT4cs1FixUtf8UsesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1fixutf8');
  try
    var Ascii: TFuCase:= NewCase(Fx, 'ascii', 'ae', 'ue');
    FRec.Add(ID_ASCII_INDEX, Ascii.IndexExit = 0);
    var U8: TFuCase:= NewCase(Fx, 'utf8', string(Char(AE)), string(Char(UE)));
    FRec.Add(ID_UTF8_INDEX, U8.IndexExit = 0);
    var OrigBytes: TBytes:= TFile.ReadAllBytes(U8.FileName);
    var OrigLines: TArray<string>:= TFile.ReadAllText(U8.FileName, TEncoding.UTF8).Split([#13#10]);

    FRec.Add(ID_U1A, FireCount(Fx, Ascii) = 1);
    FRec.Add(ID_U1U, FireCount(Fx, U8) = 1);
    ApplyFix(Fx, Ascii);
    FRec.Add(ID_U2, not TFile.ReadAllText(Ascii.FileName).Contains('uUtf8Helper'));
    ApplyFix(Fx, U8);
    var NewBytes: TBytes:= TFile.ReadAllBytes(U8.FileName);
    var NewText: string:= TEncoding.UTF8.GetString(NewBytes);
    var Valid: Boolean:= C4SameBytes(TEncoding.UTF8.GetBytes(NewText), NewBytes);  // a strict decode: a bad sequence would round-trip as U+FFFD
    FRec.Add(ID_U3, Valid and not NewText.Contains('uUtf8Helper'), 'declined');
    FRec.Add(ID_U4, Valid and NewText.Contains('Gr' + Char(UE) + 'sse') and (Length(NewBytes) <> Length(OrigBytes)));
    if Valid then
    begin
      var NewLines: TArray<string>:= NewText.Split([#13#10]);
      var Kept, Other: Integer;
      Kept:= 0;
      Other:= 0;
      for var L: string in OrigLines do
      begin
        if TTwinKit.Has(NewLines, L) then
          Inc(Kept);
        if not L.Contains('uUtf8Helper') then
          Inc(Other);
      end;
      var Dropped: Integer:= Length(OrigLines) - Kept;
      FRec.Add(ID_U5, InRange(Dropped, 1, MAX_DROPPED) and (Other = Kept));
    end
    else
      FRec.Add(ID_U5, False, 'file not decodable');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1FixUtf8UsesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1FixUtf8UsesTest.T1FixUtf8Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1FixUtf8Check', [ID_ASCII_INDEX, ID_UTF8_INDEX, ID_U1A, ID_U1U, ID_U2, ID_U3, ID_U4, ID_U5]);
  TDUnitX.RegisterTestFixture(TDLT4cs1FixUtf8UsesTest);

end.
