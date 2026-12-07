unit DLT.T4as5.V166DtestHygNoBareTemp;

/// <summary>Twin of run_v166_DTEST_HYG_no_bare_temp.ps1 (1.66 lane DTEST-HYG, plan section 1): no DLTester unit under tests\dltester\areas or tests\dltester\common (DLT.Temp.pas excepted) writes to a bare TEMP path -- no literal C:\TEMP, no GetTempPath, GetTempFileName or TEMP/TMP environment read outside a comment or a `dl-hyg:ok &lt;reason&gt;` line -- and the same scanner over a planted unit finds all four shapes (positive control).</summary>
/// <remarks>Same 2 checks as the runner (tree clean, control RED), no engine involved: a pure source scan. The forbidden words are spelled by concatenation below so that this unit does not trip its own scan. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_DTEST_HYG_no_bare_temp.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166DtestHygNoBareTempTest = class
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
    procedure T5NoBareTempCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths;

// The scan of the runner: every non-comment, non-exempted line of the files that holds a forbidden shape.
function FindBareTemp(const pFiles: TArray<string>): TArray<string>;
begin
  Result:= nil;
  var Patterns: TArray<string>:= [
    '''C:\\TE' + 'MP',
    '\bGet' + 'TempPath\b',
    '\bGet' + 'TempFileName\b',
    'GetEnvironmentVariable\(\s*''(TE' + 'MP|TM' + 'P)''\s*\)'];
  for var F: string in pFiles do
  begin
    var N: Integer:= 0;
    for var Line: string in TFile.ReadAllLines(F) do
    begin
      Inc(N);
      var Code: string:= Line.Trim;
      if TRegEx.IsMatch(Code, '^(//|\{|\(\*)') then
        Continue;
      if TRegEx.IsMatch(Code, 'dl-hyg:ok\s+\S') then
        Continue;
      Code:= TRegEx.Replace(Code, '//.*$', '');
      for var P: string in Patterns do
        if TRegEx.IsMatch(Code, P, [roIgnoreCase]) then
          Result:= Result + [F + ':' + IntToStr(N) + '  ' + Line.Trim];
    end;
  end;
end;

procedure TDLT4as5V166DtestHygNoBareTempTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5nobaretemp');
  try
    var Files: TArray<string>:= TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\areas'), '*.pas', TSearchOption.soAllDirectories);
    for var F: string in TDirectory.GetFiles(TDLPaths.Repo('tests\dltester\common'), '*.pas') do
      if not SameText(ExtractFileName(F), 'DLT.Temp.pas') then
        Files:= Files + [F];
    var Hits: TArray<string>;
    if Length(Files) < 50 then  // dl:ok ifthen-to-if-expression@dd64, magic-literal@dd64 -- REVIEWED 2026-12-07 DTEST4A: array literal branches cannot use the if expression; REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
      Hits:= ['only ' + IntToStr(Length(Files)) + ' unit(s) found -- wrong tree?']
    else
      Hits:= FindBareTemp(Files);
    FRec.Add('tree clean: no bare TEMP write', Length(Hits) = 0, string.Join(' | ', Hits));
    var Shapes: TArray<string>:= [
      '  P:= ''C:\TE' + 'MP\dl-legacy-pure-'' + Tag;',
      '  P:= TPath.Combine(TPath.Get' + 'TempPath, X);',
      '  P:= TPath.Get' + 'TempFileName;',
      '  P:= GetEnvironmentVariable(''TE' + 'MP'');',
      '  // P:= TPath.Get' + 'TempPath;  a comment must not count',
      '  P:= TPath.Get' + 'TempPath;  // dl-hyg:ok an exemption with a reason must not count'];
    Fx.Put('plant.pas', string.Join(#10, Shapes) + #10);
    var Ctrl: TArray<string>:= FindBareTemp([Fx.P('plant.pas')]);
    FRec.Add('control RED: all 4 planted shapes found, the comment and the exemption ignored', Length(Ctrl) = 4, 'found ' + IntToStr(Length(Ctrl)) + ' of 4: ' + string.Join(' | ', Ctrl));  // dl:ok magic-literal@74fc -- REVIEWED 2026-12-07 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166DtestHygNoBareTempTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166DtestHygNoBareTempTest.T5NoBareTempCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5NoBareTempCheck', ['tree clean: no bare TEMP write', 'control RED: all 4 planted shapes found, the comment and the exemption ignored']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166DtestHygNoBareTempTest);

end.
