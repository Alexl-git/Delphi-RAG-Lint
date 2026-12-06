unit DLT.T4cs1.CliNarrowingIsReported;

/// <summary>Twin of run_cli_narrowing_is_reported.ps1 (INBOX 2026-08-16): a command that could not do what was asked must SAY SO and exit non-zero. `index --all --only` with a selector matching no section exits non-zero, names the selector and lists what IS selectable (each name once, the count = distinct names, library once with both platforms, "for this platform" only when --platform was given), says nothing was indexed; a valid + a typo selector still fails and names only the typo; a valid selector exits 0 with no error (positive control), also the listed library name.</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1 (ids = the runner's Check names; where the runner skips 4b-4d when no selectable list was parsed, the twin records them red instead). A PRIVATE engine copy with its own drag-lint.json (three sections: a project, a folder, a two-platform library) runs --dry-run only, cwd = the scratch root, merged stdout+stderr (2&gt;&amp;1). Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cli_narrowing_is_reported.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1CliNarrowingIsReportedTest = class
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
    procedure T1NarrowingCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4cs1.Common;

const
  ID_NZ = 'a non-matching --only exits non-zero';
  ID_NAMES = 'it names the selector that matched nothing';
  ID_LISTS = 'it lists what IS selectable';
  ID_NODUP = 'no section name appears twice in the selectable list';
  ID_DISTINCT = 'the selectable count is the number of distinct names';
  ID_NOTHING = 'it states that nothing was indexed';
  ID_PART_NZ = 'a partially-matching --only still exits non-zero';
  ID_TYPO = 'it names the typo';
  ID_NOT_ACCUSE = 'it does NOT accuse the valid selector';
  ID_VALID0 = 'a VALID --only still exits 0';
  ID_VALID_NOERR = 'a valid --only reports no error';
  ID_4A = '4a (no --platform) still exits non-zero and lists the selectable names';
  ID_4B = '4b ... worded "selectable", NOT "for this platform" (no platform was chosen)';
  ID_4C = '4c ... three DISTINCT names, counted as three';
  ID_4D = '4d ... the library is listed ONCE, with both platforms';
  ID_4E = '4e (--platform Win64) is worded "selectable for this platform"';
  ID_4F = '4f ... and lists the library once, as plain "Library" (one platform)';
  ID_4G = '4g positive control: --only Library (the listed name) exits 0';
  BAD = 'NoSuchSectionXYZ';
  SELECTABLE_RX = 'selectable( for this platform)? \((\d+)\): ([^\r\n]*)';
  SECTION_COUNT = 3;
  MANIFEST = '{"settings":{"defaultPlatform":"Win64","maxJobs":1},"indexes":{"sections":['
    + '{"name":"P-Foo","include":["..\\proj\\Foo.dpr"]},'
    + '{"name":"FolderSec","include":["..\\fold"]},'
    + '{"name":"Library","db":"library-{platform}.sqlite","source":"registry-libraries","platforms":["Win32","Win64"]}]}}';

type
  /// <summary>The parsed "selectable (N): a, b (x, y)" line.</summary>
  TSelectable = record
    Found, ForPlatform: Boolean;
    Count: Integer;
    Items, Names: TArray<string>;
  end;

/// <summary>Get-Selectable of the runner: split the list on commas outside parentheses, names without the "(platforms)" suffix.</summary>
function GetSelectable(const pText: string): TSelectable;
begin
  Result:= Default(TSelectable);
  var M: TMatch:= TRegEx.Match(pText, SELECTABLE_RX, [roIgnoreCase]);
  if not M.Success then
    Exit;
  Result.Found:= True;
  Result.ForPlatform:= M.Groups[1].Success and (M.Groups[1].Value <> '');
  Result.Count:= StrToInt(M.Groups[2].Value);
  for var It: string in TRegEx.Split(M.Groups[3].Value, ',\s*(?![^()]*\))') do
    if Trim(It) <> '' then
    begin
      Result.Items:= Result.Items + [It];
      Result.Names:= Result.Names + [Trim(TRegEx.Replace(It, '\s*\(.*\)$', ''))];
    end;
end;

/// <summary>Number of distinct names.</summary>
function DistinctCount(const pNames: TArray<string>): Integer;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupIgnore;
    for var N: string in pNames do
      L.Add(N);
    Result:= L.Count;
  finally
    L.Free;
  end;
end;

/// <summary>Number of items equal to pItem.</summary>
function CountOf(const pItems: TArray<string>; const pItem: string): Integer;
begin
  Result:= 0;
  for var I: string in pItems do
    if I = pItem then
      Inc(Result);
end;

procedure TDLT4cs1CliNarrowingIsReportedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1narrowing');
  try
    var Exe4: string:= TT4cs1.EngineCopy(Fx, 'eng');
    TDirectory.CreateDirectory(Fx.P('proj'));
    TDirectory.CreateDirectory(Fx.P('fold'));
    TFile.WriteAllText(ExtractFileDir(Exe4) + '\drag-lint.json', MANIFEST, TEncoding.ASCII);
    TFile.WriteAllText(Fx.P('proj\Foo.dpr'), 'program Foo;'#13#10#13#10'begin'#13#10'end.'#13#10, TEncoding.ASCII);

    var Run: TFunc<string, TDLProcResult>:=
      function(pArgs: string): TDLProcResult
      begin
        var A: TArray<string>:= ['index', '--all'];
        for var S: string in pArgs.Split([' ']) do
          A:= A + [S];
        Result:= TDLProcess.Run(Exe4, A + ['--dry-run'], Fx.Work);
      end;

    // 1. a selector matching nothing
    var R1: TDLProcResult:= Run('--only ' + BAD);
    var O: string:= R1.Both;
    FRec.Add(ID_NZ, R1.ExitCode <> 0, 'exit=' + IntToStr(R1.ExitCode));
    FRec.Add(ID_NAMES, TT4cs1.Rx(O, BAD));
    FRec.Add(ID_LISTS, TT4cs1.Rx(O, 'selectable( for this platform)? \(\d+\)'));
    var Sel: TSelectable:= GetSelectable(O);
    var Dups: Integer:= 0;
    if Sel.Found then
      for var N: string in Sel.Names do
        if CountOf(Sel.Names, N) > 1 then
          Inc(Dups);
    FRec.Add(ID_NODUP, Sel.Found and (Dups = 0), 'dups=' + IntToStr(Dups));
    FRec.Add(ID_DISTINCT, Sel.Found and (Sel.Count = DistinctCount(Sel.Names)), 'count=' + IntToStr(Sel.Count) + ' names=' + IntToStr(Length(Sel.Names)));
    FRec.Add(ID_NOTHING, TT4cs1.Rx(O, 'nothing was indexed'));

    // 2. one valid selector + one typo
    var R2: TDLProcResult:= Run('--only P-Foo,' + BAD);
    FRec.Add(ID_PART_NZ, R2.ExitCode <> 0, 'exit=' + IntToStr(R2.ExitCode));
    FRec.Add(ID_TYPO, TT4cs1.Rx(R2.Both, BAD));
    FRec.Add(ID_NOT_ACCUSE, not TT4cs1.Rx(R2.Both, 'section:[^\r\n]*P-Foo'));

    // 3. POSITIVE CONTROL
    var R3: TDLProcResult:= Run('--only P-Foo');
    FRec.Add(ID_VALID0, R3.ExitCode = 0, 'exit=' + IntToStr(R3.ExitCode));
    FRec.Add(ID_VALID_NOERR, not TT4cs1.Rx(R3.Both, 'matched no configured section'));

    // 4. the selectable list on the controlled manifest
    var R4: TDLProcResult:= Run('--only ' + BAD);
    var S4: TSelectable:= GetSelectable(R4.Both);
    FRec.Add(ID_4A, (R4.ExitCode <> 0) and S4.Found, 'exit=' + IntToStr(R4.ExitCode) + ' out=[' + Trim(R4.Both) + ']');
    FRec.Add(ID_4B, S4.Found and not S4.ForPlatform, Trim(R4.Both));
    FRec.Add(ID_4C, S4.Found and (S4.Count = SECTION_COUNT) and (Length(S4.Names) = SECTION_COUNT) and (DistinctCount(S4.Names) = SECTION_COUNT),
      'count=' + IntToStr(S4.Count) + ' items=' + string.Join(' | ', S4.Items));
    FRec.Add(ID_4D, S4.Found and (CountOf(S4.Items, 'Library (Win32, Win64)') = 1), string.Join(' | ', S4.Items));

    var R5: TDLProcResult:= Run('--only ' + BAD + ' --platform Win64');
    var S5: TSelectable:= GetSelectable(R5.Both);
    FRec.Add(ID_4E, S5.Found and S5.ForPlatform, Trim(R5.Both));
    FRec.Add(ID_4F, S5.Found and (CountOf(S5.Items, 'Library') = 1) and (S5.Count = SECTION_COUNT), string.Join(' | ', S5.Items));

    var R6: TDLProcResult:= Run('--only Library');
    FRec.Add(ID_4G, R6.ExitCode = 0, 'exit=' + IntToStr(R6.ExitCode) + ' out=[' + Trim(R6.Both) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1CliNarrowingIsReportedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1CliNarrowingIsReportedTest.T1NarrowingCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NarrowingCheck', [ID_NZ, ID_NAMES, ID_LISTS, ID_NODUP, ID_DISTINCT, ID_NOTHING, ID_PART_NZ, ID_TYPO, ID_NOT_ACCUSE,
    ID_VALID0, ID_VALID_NOERR, ID_4A, ID_4B, ID_4C, ID_4D, ID_4E, ID_4F, ID_4G]);
  TDUnitX.RegisterTestFixture(TDLT4cs1CliNarrowingIsReportedTest);

end.
