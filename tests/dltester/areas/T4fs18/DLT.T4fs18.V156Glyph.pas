unit DLT.T4fs18.V156Glyph;

/// <summary>Twin of run_v156_GLYPH.ps1: `--glyph-stitch` is a documented switch, not a hidden one. info --json advertises capabilities.glyph_stitch, --help describes the flag on convert-apply AND convert-validate (not only in the usage line), README.md and docs\AI-USAGE.md say the same, the registry entry convert-glyph-stitch and its wiki page exist, the description matcher rejects the usage-line-only text of 1.55, and run_convert_glyph_strip.ps1 (the behaviour control) has no [FAIL].</summary>
/// <remarks>9 checks as the runner (G1..G9, 1:1). G9 SPAWNS the runner's own control script (pwsh running tests\autotest\run_convert_glyph_strip.ps1 -Exe &lt;engine&gt;), as the runner does; its subject lives under tests\, so no PWSH-ALLOW row (listed in h3-STATE.txt). The runner's -SkipBehaviour switch is the environment variable DLTESTER_V156_GLYPH_SKIP_BEHAVIOUR=1 (G9 then passes with a SKIP note). Category T4fs18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_GLYPH.ps1 twin.</summary>
  [TestFixture]
  [Category('T4fs18')]
  TDLT4fs18V156GlyphTest = class
  strict private
    FRec: TC4Rec;
    FSkipBehaviour: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S18GlyphCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4fs18.H3Common;

const
  DescPattern = '--glyph-stitch\s*\(OFF by default[^)]*G\[I/N\]';
  G9Id = 'G9 behaviour control: run_convert_glyph_strip.ps1 has no [FAIL]';
  SkipEnv = 'DLTESTER_V156_GLYPH_SKIP_BEHAVIOUR';
  StripPassFloor = 20;
  StripTimeoutMs = 900000;  { 15 min: hard limit of the spawned control runner }

function HasDescription(const pText: string): Boolean;
begin
  Result:= TH3.Rx(pText, DescPattern);
end;

function VerbBlock(const pHelp, pVerb: string): string;
begin
  Result:= TRegEx.Match(pHelp, '^\s*drag-lint ' + TRegEx.Escape(pVerb) + ' .*?(?=^\s*drag-lint \S|\z)', [roMultiLine, roSingleLine]).Value;
end;

procedure TDLT4fs18V156GlyphTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkipBehaviour:= GetEnvironmentVariable(SkipEnv) = '1';
  var Fx: TC4Fx:= TC4Fx.Create('t4fs18-glyph');
  try
    var Exe: string:= TT3.Exe;
    var Repo: string:= TDLPaths.RepoRoot;

    var R: TDLProcResult:= TH3.Go(Fx, Exe, ['info', '--json']);
    var Ij: TJSONValue:= TH3.ParseJson(R.StdOut);
    try
      var Cap: TJSONValue:= TH3.Path(Ij, ['capabilities', 'glyph_stitch']);
      FRec.Add('G1 info capability glyph_stitch is true', TH3.IsTrue(Cap), 'capabilities.glyph_stitch = [' + TH3.StrOf(Cap) + ']');
    finally
      Ij.Free;
    end;

    R:= TH3.Go(Fx, Exe, ['--help']);
    var Help: string:= TH3.LfJoin(R.Both);
    FRec.Add('G2 --help: convert-apply describes --glyph-stitch', HasDescription(VerbBlock(Help, 'convert-apply')));
    FRec.Add('G3 --help: convert-validate describes --glyph-stitch', HasDescription(VerbBlock(Help, 'convert-validate')));

    var Readme: string:= TFile.ReadAllText(TPath.Combine(Repo, 'README.md'));
    var AiUse: string:= TFile.ReadAllText(TPath.Combine(Repo, 'docs\AI-USAGE.md'));
    FRec.Add('G4 README.md describes the flag', TH3.Rx(Readme, '--glyph-stitch` \(OFF by default'));
    FRec.Add('G5 AI-USAGE.md describes the flag', TH3.Rx(AiUse, '--glyph-stitch` \(OFF by default'));

    var EntryPath: string:= TPath.Combine(Repo, 'features\entries\convert-glyph-stitch.json');
    var Entry: TJSONValue:= nil;
    if TFile.Exists(EntryPath) then
      Entry:= TH3.ParseJson(TFile.ReadAllText(EntryPath, TEncoding.UTF8));
    try
      var Workflows: Integer:= 0;
      var Surfaces: TJSONValue:= TH3.Get(Entry, 'surfaces');
      if Surfaces is TJSONArray then
        for var S: TJSONValue in TJSONArray(Surfaces) do
          if TH3.Eq(TH3.StrOf(TH3.Get(S, 'type')), 'workflow') then
            Inc(Workflows);
      var Questions: Integer:= 0;
      var Qs: TJSONValue:= TH3.Get(Entry, 'questions');
      if Qs is TJSONArray then
        for var Q: TJSONValue in TJSONArray(Qs) do
          if TH3.Rx(TH3.StrOf(TH3.Get(Q, 'command')), '--glyph-stitch') then
            Inc(Questions);
      FRec.Add('G6 registry entry convert-glyph-stitch: exists, a workflow surface, a question names the flag',
        (Entry <> nil) and TH3.Eq(TH3.StrOf(TH3.Get(Entry, 'id')), 'convert-glyph-stitch') and (Workflows = 1) and (Questions >= 1));

      var WikiOk: Boolean:= False;
      if (Entry <> nil) and (Surfaces is TJSONArray) and (TJSONArray(Surfaces).Count > 0) then
      begin
        var Wiki: string:= TH3.StrOf(TH3.Get(Entry, 'wikiPage'));
        var Doc: string:= TH3.StrOf(TH3.Get(TJSONArray(Surfaces).Items[0], 'doc'));
        WikiOk:= TFile.Exists(TPath.Combine(Repo, 'docs\wiki\' + Wiki + '.md')) and (Doc <> H3_NULL) and TFile.Exists(TPath.Combine(Repo, Doc));
      end;
      FRec.Add('G7 wiki page named by the entry exists', WikiOk);
    finally
      Entry.Free;
    end;

    var UsageOnly: string:= '  drag-lint convert-apply --unit <F.pas> --rules <file> [--glyph-stitch] [--apply]   (rewrites the five surfaces)';
    FRec.Add('G8 positive control: matcher rejects the usage-line-only help (the 1.55 shape)', not HasDescription(UsageOnly));

    if not FSkipBehaviour then
    begin
      // run_convert_glyph_strip.ps1 is the behaviour control: no [FAIL] line and at least 20 [PASS] lines.
      var Strip: TDLProcResult:= TDLProcess.Run('pwsh.exe', ['-NoProfile', '-File', TDLPaths.Repo('tests\autotest\run_convert_glyph_strip.ps1'), '-Exe', Exe],
        Fx.Work, StripTimeoutMs);
      var Bad: string:= '';
      var BadN: Integer:= 0;
      var PassN: Integer:= 0;
      for var L: string in TH3.Lines(Strip.Both) do
      begin
        if L.StartsWith('[FAIL]', True) then
        begin
          Inc(BadN);
          Bad:= Bad + (if Bad = '' then '' else ' | ') + L;
        end;
        if L.StartsWith('[PASS]', True) then
          Inc(PassN);
      end;
      FRec.Add(G9Id, (BadN = 0) and (PassN >= StripPassFloor), 'failing: ' + Bad + '; passes=' + IntToStr(PassN));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs18V156GlyphTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs18V156GlyphTest.T1S18GlyphCheck(const pId: string);
begin
  if FSkipBehaviour and (pId = G9Id) then
  begin
    Assert.Pass('SKIP G9 (' + SkipEnv + '=1: the runner''s -SkipBehaviour)');
    Exit;
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S18GlyphCheck', ['G1 info capability glyph_stitch is true', 'G2 --help: convert-apply describes --glyph-stitch',
    'G3 --help: convert-validate describes --glyph-stitch', 'G4 README.md describes the flag', 'G5 AI-USAGE.md describes the flag',
    'G6 registry entry convert-glyph-stitch: exists, a workflow surface, a question names the flag', 'G7 wiki page named by the entry exists',
    'G8 positive control: matcher rejects the usage-line-only help (the 1.55 shape)', G9Id]);
  TDUnitX.RegisterTestFixture(TDLT4fs18V156GlyphTest);

end.
