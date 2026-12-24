unit DLT.V240fpfix245b.DesktopProfile;

/// <summary>2.4 FPFIX24-5B: the opt-in "desktop" taint source profile. Fixture
/// tests\lint-project\taint-desktop-profile\uDesktopProfile.pas: a `// LOCAL rule` line (command line, environment,
/// own registry / INI, file dialog) carries ONE finding of that rule under the default strict profile and NONE under
/// desktop; a `// FIRES rule` line (Edit text, a socket read) carries one under both. The profile is selected by
/// `--taint-profile` or by `taint.profile` of the lint config; the flag wins. An unknown profile and a source row
/// that is both "local" and "remote" are config errors. Category v240fpfix245b.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One test per check: index, marker counts, one check per marker line and run, the override and error checks.</summary>
  [TestFixture]
  [Category('v240fpfix245b')]
  TDLTV240DesktopProfileTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it under each profile selection and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V240DesktopProfileCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  CFixture = 'tests\lint-project\taint-desktop-profile\uDesktopProfile.pas';
  CRules = 'taint-command-injection,taint-path-traversal';
  CMarkRx = '//\s*(LOCAL|FIRES)\s+(taint-[a-z-]+)';
  CLocalCount = 8;
  CFiresCount = 3;
  CRunStrict = 'strict (default)';
  CRunFlag = '--taint-profile desktop';
  CRunConfig = 'config taint.profile desktop';
  CIdOverride = 'config desktop + --taint-profile strict: every LOCAL line fires again (the flag wins)';
  CIdBogus = '--taint-profile bogus: exit <> 0 and the error names the profile';
  CIdBoth = 'config source row local + remote: exit <> 0 and the error names the row';
  /// <summary>Time limit of a run whose configuration is refused.</summary>
  CRefusalMs = 180000;
  /// <summary>Characters of stderr a failed check quotes.</summary>
  CErrHead = 300;

type
  /// <summary>One marker line of the fixture.</summary>
  TMark = record
    Line: Integer;
    Local: Boolean;
    Rule: string;
  end;

/// <summary>The marker lines of the fixture, in file order.</summary>
/// <param name="pLines">The fixture lines.</param>
/// <returns>One entry per marker line.</returns>
function Marks(const pLines: TArray<string>): TArray<TMark>;
begin
  Result:= nil;
  var Rx: TRegEx:= TRegEx.Create(CMarkRx);
  for var I: Integer:= 0 to High(pLines) do
  begin
    var M: TMatch:= Rx.Match(pLines[I]);
    if not M.Success then Continue;
    var K: TMark;
    K.Line:= I + 1;
    K.Local:= SameText(M.Groups[1].Value, 'LOCAL');
    K.Rule:= M.Groups[2].Value;
    Result:= Result + [K];
  end;
end;

/// <summary>The check id of one marker line under one run.</summary>
function LineId(const pRun: string; const pK: TMark): string;
begin
  var Want: Integer:= if pK.Local and (pRun <> CRunStrict) then 0 else 1;
  Result:= Format('%s: line %d (%s) has %d %s', [pRun, pK.Line, if pK.Local then 'LOCAL' else 'FIRES', Want, pK.Rule]);
end;

/// <summary>The check ids, built from the fixture's marker lines.</summary>
/// <returns>The ids.</returns>
function CheckIds: TArray<string>;
begin
  Result:= ['fixture index built', Format('fixture names %d LOCAL and %d FIRES lines', [CLocalCount, CFiresCount])];
  var All: TArray<TMark>:= Marks(TFile.ReadAllLines(TDLPaths.Repo(CFixture)));
  for var Run: string in [CRunStrict, CRunFlag, CRunConfig] do
  begin
    for var K: TMark in All do
    begin
      Result:= Result + [LineId(Run, K)];
    end;
  end;
  Result:= Result + [CIdOverride, CIdBogus, CIdBoth];
end;

/// <summary>The findings of rule pRule on one line.</summary>
function At(const pAll: TArray<TTwinFind>; const pRule: string; pLine: Integer): Integer;
begin
  Result:= 0;
  for var F: TTwinFind in pAll do
  begin
    if SameText(F.Rule, pRule) and (F.Line = pLine) then
    begin
      Inc(Result);
    end;
  end;
end;

procedure TDLTV240DesktopProfileTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240fpfix245b');
  try
    var Unit1: string:= TDLPaths.Repo(CFixture);
    Fx.Put('src\uDesktopProfile.pas', TFile.ReadAllText(Unit1, TEncoding.ASCII));
    var Db: string:= Fx.P('dp.sqlite');
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add('fixture index built', TFile.Exists(Db), 'no db');
    Fx.Put('empty.json', '{}');
    Fx.Put('desktop.json', '{"taint":{"profile":"desktop"}}');
    Fx.Put('both.json', '{"taint":{"sources":[{"id":"x-both","name":"MyRead","kind":"call","local":true,"remote":true}]}}');
    var Base: TArray<string>:= ['lint-all', '--db', Db, '--library-db', 'none', '--rule', CRules, '--json', '--quiet', '--config'];
    var All: TArray<TMark>:= Marks(TFile.ReadAllLines(Unit1));
    var Loc: Integer:= 0;
    for var K: TMark in All do
    begin
      if K.Local then
      begin
        Inc(Loc);
      end;
    end;
    FRec.Add(Format('fixture names %d LOCAL and %d FIRES lines', [CLocalCount, CFiresCount]),
      (Loc = CLocalCount) and (Length(All) - Loc = CFiresCount), Format('local=%d fires=%d', [Loc, Length(All) - Loc]));
    var Runs: TArray<TArray<string>>:= [Base + [Fx.P('empty.json')], Base + [Fx.P('empty.json'), '--taint-profile', 'desktop'],
      Base + [Fx.P('desktop.json')]];
    var Names: TArray<string>:= [CRunStrict, CRunFlag, CRunConfig];
    for var R: Integer:= 0 to High(Runs) do
    begin
      var Found: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, Runs[R]).StdOut);
      for var K: TMark in All do
      begin
        var N: Integer:= At(Found, K.Rule, K.Line);
        var Want: Integer:= if K.Local and (Names[R] <> CRunStrict) then 0 else 1;
        FRec.Add(LineId(Names[R], K), N = Want, Format('count=%d', [N]));
      end;
    end;
    var Over: TArray<TTwinFind>:= TTwinKit.FindsOf(TT3.Go(Fx, Base + [Fx.P('desktop.json'), '--taint-profile', 'strict']).StdOut);
    var Fired: Integer:= 0;
    for var K: TMark in All do
    begin
      if K.Local and (At(Over, K.Rule, K.Line) = 1) then
      begin
        Inc(Fired);
      end;
    end;
    FRec.Add(CIdOverride, Fired = CLocalCount, Format('local lines firing=%d', [Fired]));
    var Bad: TDLProcResult:= TDLProcess.Run(TT3.Exe, Base + [Fx.P('empty.json'), '--taint-profile', 'bogus'], Fx.Work, CRefusalMs, True); { refused on purpose }
    FRec.Add(CIdBogus, (Bad.ExitCode <> 0) and (Bad.StdOut + Bad.StdErr).Contains('profile "bogus"'),
      Format('exit=%d err=%s', [Bad.ExitCode, Copy(Bad.StdErr, 1, CErrHead)]));
    var Both: TDLProcResult:= TDLProcess.Run(TT3.Exe, Base + [Fx.P('both.json')], Fx.Work, CRefusalMs, True); { refused on purpose }
    FRec.Add(CIdBoth, (Both.ExitCode <> 0) and (Both.StdOut + Both.StdErr).Contains('"x-both"'),
      Format('exit=%d err=%s', [Both.ExitCode, Copy(Both.StdErr, 1, CErrHead)]));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240DesktopProfileTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240DesktopProfileTest.T1V240DesktopProfileCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V240DesktopProfileCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV240DesktopProfileTest);

end.
