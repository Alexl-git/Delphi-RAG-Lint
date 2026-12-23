unit DLT.V240idxsubrebuild24.SubdirRebuild;

/// <summary>2.4 IDXSUBREBUILD24: `index <subdir> --rebuild --db <db>` must not empty a database that holds files
/// outside &lt;subdir&gt;. --rebuild clears EVERY indexed file before the walk, so a target narrower than what the
/// database holds is refused (exit 2, before any write) and the rows outside the target stay byte-identical.
/// `index --project X.dproj --rebuild` still clears the whole project database.</summary>
/// <remarks>Self-contained fixture: a library folder lib\ with two subfolders (a\ two units, b\ one unit) and a
/// one-member project. Every DB is a private copy under the fixture's work folder. Comparisons are by path and
/// sha / name, never by row id.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>Scope of --rebuild: a narrower folder / file target is refused; the whole root and a project rebuild.</summary>
  [TestFixture]
  [Category('v240idxsubrebuild24')]
  TDLV240SubdirRebuildTest = class
  strict private
    FFx  : TC4Fx;
    FLib : string;
    FBase: string;
    function Eng(const pArgs: array of string): TDLProcResult;
    function CopyOfBase(const pName: string): string;
    function FilesDump(const pDb: string): string;
    function RowsUnder(const pDb: string; pSub: Char): TArray<Integer>;
    function OutsideRows(const pDb: string): string;
  public
    /// <summary>Writes the fixture and builds the library index of lib\.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the library index holds three files, one of them (with symbols) under lib\b.</summary>
    [Test] procedure C1_LibraryHoldsBothSubfolders;
    /// <summary>`index lib\a --rebuild` is refused with exit 2 and leaves lib\b's rows and the files table unchanged.</summary>
    [Test] procedure R1_SubfolderRebuildIsRefusedAndKeepsRowsOutside;
    /// <summary>A single FILE target with --rebuild is refused the same way.</summary>
    [Test] procedure R2_FileRebuildIsRefused;
    /// <summary>The refusal names the alternative (--force-reparse) and the files it protects.</summary>
    [Test] procedure R3_RefusalNamesTheAlternative;
    /// <summary>Positive control: `index lib --rebuild` (the whole root) clears and rebuilds all three files.</summary>
    [Test] procedure G1_WholeRootRebuildStillRuns;
    /// <summary>The advised alternative: `index lib\a --force-reparse` re-parses a\ and keeps lib\b.</summary>
    [Test] procedure G2_ForceReparseKeepsRowsOutside;
    /// <summary>A subfolder --rebuild into a NEW database has nothing to protect and runs.</summary>
    [Test] procedure G3_SubfolderRebuildIntoNewDbRuns;
    /// <summary>`index --project X.dproj --rebuild` still clears the WHOLE project DB, an out-of-root file included.</summary>
    [Test] procedure P1_ProjectRebuildStillClearsEverything;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T4f.Common,
  DLT.T4fS10.Common;

const
  ALPHA_ONE = '''
    unit AlphaOne;
    interface
    procedure AlphaOneRun;
    implementation
    procedure AlphaOneRun;
    begin
    end;
    end.
    ''';
  ALPHA_TWO = '''
    unit AlphaTwo;
    interface
    procedure AlphaTwoRun;
    implementation
    procedure AlphaTwoRun;
    begin
    end;
    end.
    ''';
  BETA_ONE = '''
    unit BetaOne;
    interface
    type
      TBetaThing = class
      public
        procedure Go;
      end;
    procedure BetaOneRun;
    implementation
    procedure TBetaThing.Go;
    begin
    end;
    procedure BetaOneRun;
    begin
    end;
    end.
    ''';
  APP_DPR = '''
    program App;
    uses
      Member1 in 'Member1.pas';
    begin
      Member1.MemberRun;
    end.
    ''';
  MEMBER1 = '''
    unit Member1;
    interface
    procedure MemberRun;
    implementation
    procedure MemberRun;
    begin
    end;
    end.
    ''';
  APP_DPROJ = '''
    <Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">
        <PropertyGroup>
            <MainSource>App.dpr</MainSource>
            <ProjectVersion>20.3</ProjectVersion>
            <Platform>Win64</Platform>
        </PropertyGroup>
        <ItemGroup>
            <DelphiCompile Include="App.dpr">
                <MainSource>MainSource</MainSource>
            </DelphiCompile>
            <DCCReference Include="Member1.pas"/>
        </ItemGroup>
    </Project>
    ''';
  FILES_SQL = 'SELECT lower(path), sha256 FROM files ORDER BY 1';
  { [files, symbols] under lib\a\ and lib\b\ -- fixed text, no concatenation }
  ROWS_UNDER_A = 'SELECT COUNT(DISTINCT f.id), COUNT(s.id) FROM files f LEFT JOIN symbols s ON s.file_id = f.id ' +
    'WHERE lower(f.path) LIKE ''%\lib\a\%''';  // dl:ok sql-like-leading-wildcard@4e62 -- REVIEWED 2026-12-23 IDXSUBREBUILD24: test query over a 3-row fixture DB; the leading % is the subfolder match
  ROWS_UNDER_B = 'SELECT COUNT(DISTINCT f.id), COUNT(s.id) FROM files f LEFT JOIN symbols s ON s.file_id = f.id ' +
    'WHERE lower(f.path) LIKE ''%\lib\b\%''';  // dl:ok sql-like-leading-wildcard@10b9 -- REVIEWED 2026-12-23 IDXSUBREBUILD24: test query over a 3-row fixture DB; the leading % is the subfolder match
  LIB_FILES   = 3; { AlphaOne, AlphaTwo, BetaOne }
  LIB_A_FILES = 2;
  LIB_B_FILES = 1;

procedure TDLV240SubdirRebuildTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v240-idxsubrebuild');
  FFx.Put('lib\a\AlphaOne.pas', ALPHA_ONE);
  FFx.Put('lib\a\AlphaTwo.pas', ALPHA_TWO);
  FFx.Put('lib\b\BetaOne.pas', BETA_ONE);
  FFx.Put('proj\App.dpr', APP_DPR);
  FFx.Put('proj\Member1.pas', MEMBER1);
  FFx.Put('proj\App.dproj', APP_DPROJ);
  FLib := FFx.P('lib');
  FBase:= TT4fDb.Guard(FFx.P('library-base.sqlite'));
  var R: TDLProcResult:= Eng(['index', FLib, '--db', FBase, '--platform', 'Win64']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
end;

procedure TDLV240SubdirRebuildTest.TearDownFixture;
begin
  FFx.Free;
end;

function TDLV240SubdirRebuildTest.Eng(const pArgs: array of string): TDLProcResult;
begin
  Result:= TT4S10.Eng(pArgs, FFx.Work);
end;

function TDLV240SubdirRebuildTest.CopyOfBase(const pName: string): string;
begin
  Result:= TT4fDb.Guard(FFx.P(pName));
  TFile.Copy(FBase, Result, True);
end;

function TDLV240SubdirRebuildTest.FilesDump(const pDb: string): string;
begin
  var Lines: TArray<string>:= nil;
  for var Row: TArray<string> in TT4S10.SqlRows(pDb, FILES_SQL, FFx.Work) do
  begin
    Lines:= Lines + [string.Join('|', Row)];
  end;
  Result:= string.Join(#10, Lines);
end;

{ [files, symbols] whose path sits under lib\<pSub>\ -- the rows a narrower rebuild must not touch. }
function TDLV240SubdirRebuildTest.RowsUnder(const pDb: string; pSub: Char): TArray<Integer>;
begin
  var Row: TArray<string>:= TT4S10.SqlRows(pDb, if pSub = 'a' then ROWS_UNDER_A else ROWS_UNDER_B, FFx.Work)[0];
  Result:= [Row[0].ToInteger, Row[1].ToInteger];
end;

{ lib\b's [files, symbols] as one comparable text. }
function TDLV240SubdirRebuildTest.OutsideRows(const pDb: string): string;
begin
  var B: TArray<Integer>:= RowsUnder(pDb, 'b');
  Result:= Format('files=%d symbols=%d', [B[0], B[1]]);
end;

procedure TDLV240SubdirRebuildTest.C1_LibraryHoldsBothSubfolders;
begin
  Assert.AreEqual(LIB_FILES, Integer(Length(TT4S10.SqlRows(FBase, FILES_SQL, FFx.Work))), FilesDump(FBase));
  var B: TArray<Integer>:= RowsUnder(FBase, 'b');
  Assert.AreEqual(LIB_B_FILES, B[0], 'lib\b must hold one file');
  Assert.IsTrue(B[1] > 0, 'lib\b must hold symbols, or "unchanged" proves nothing');
end;

procedure TDLV240SubdirRebuildTest.R1_SubfolderRebuildIsRefusedAndKeepsRowsOutside;
begin
  var Db: string:= CopyOfBase('r1.sqlite');
  var Before: string:= FilesDump(Db);
  var BBefore: string:= OutsideRows(Db);
  var R: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'a'), '--rebuild', '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(2, R.ExitCode, 'a subfolder --rebuild over a wider DB must be refused: ' + R.Both);
  Assert.AreEqual(BBefore, OutsideRows(Db), 'lib\b rows must be unchanged');
  Assert.AreEqual(Before, FilesDump(Db), 'the refusal must come before any write');
  Assert.IsFalse(R.Both.Contains('--rebuild: cleared'), 'nothing may be cleared: ' + R.Both);
end;

procedure TDLV240SubdirRebuildTest.R2_FileRebuildIsRefused;
begin
  var Db: string:= CopyOfBase('r2.sqlite');
  var Before: string:= FilesDump(Db);
  var R: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'a\AlphaOne.pas'), '--rebuild', '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(2, R.ExitCode, 'a file --rebuild over a wider DB must be refused: ' + R.Both);
  Assert.AreEqual(Before, FilesDump(Db), 'the refusal must come before any write');
end;

procedure TDLV240SubdirRebuildTest.R3_RefusalNamesTheAlternative;
begin
  var Db: string:= CopyOfBase('r3.sqlite');
  var R: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'a'), '--rebuild', '--db', Db, '--platform', 'Win64']);
  Assert.Contains(R.Both, '--force-reparse', 'the refusal must name the alternative');
  Assert.Contains(R.Both.ToLower, 'betaone.pas', 'the refusal must name a protected file');
  Assert.Contains(R.Both, '1 indexed file(s) outside', R.Both);
end;

procedure TDLV240SubdirRebuildTest.G1_WholeRootRebuildStillRuns;
begin
  var Db: string:= CopyOfBase('g1.sqlite');
  var Before: string:= FilesDump(Db);
  var R: TDLProcResult:= Eng(['index', FLib, '--rebuild', '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.Both, Format('--rebuild: cleared %d indexed file(s)', [LIB_FILES]), R.Both);
  Assert.AreEqual(Before, FilesDump(Db), 'the rebuild must converge on the same files');
end;

procedure TDLV240SubdirRebuildTest.G2_ForceReparseKeepsRowsOutside;
begin
  var Db: string:= CopyOfBase('g2.sqlite');
  var BBefore: string:= OutsideRows(Db);
  var R: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'a'), '--force-reparse', '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(BBefore, OutsideRows(Db), 'lib\b rows must survive the advised alternative');
  Assert.AreEqual(LIB_A_FILES, RowsUnder(Db, 'a')[0], 'lib\a still indexed');
end;

procedure TDLV240SubdirRebuildTest.G3_SubfolderRebuildIntoNewDbRuns;
begin
  var Db: string:= TT4fDb.Guard(FFx.P('g3-new.sqlite'));
  var R: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'a'), '--rebuild', '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.AreEqual(LIB_A_FILES, RowsUnder(Db, 'a')[0], R.Both);
end;

procedure TDLV240SubdirRebuildTest.P1_ProjectRebuildStillClearsEverything;
begin
  var Dproj: string:= FFx.P('proj\App.dproj');
  var Db: string:= TT4fDb.Guard(FFx.P('p1.sqlite'));
  var RFirst: TDLProcResult:= Eng(['index', '--project', Dproj, '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(0, RFirst.ExitCode, RFirst.Both);
  var Clean: string:= FilesDump(Db);
  { pollute: one file outside the project's root }
  var RPollute: TDLProcResult:= Eng(['index', TPath.Combine(FLib, 'b\BetaOne.pas'), '--db', Db, '--platform', 'Win64']);
  Assert.AreEqual(0, RPollute.ExitCode, RPollute.Both);
  Assert.Contains(FilesDump(Db), 'betaone.pas', 'control: the pollution landed');
  var R: TDLProcResult:= Eng(['index', '--project', Dproj, '--db', Db, '--platform', 'Win64', '--rebuild']);
  Assert.AreEqual(0, R.ExitCode, R.Both);
  Assert.Contains(R.Both, '--rebuild: cleared', R.Both);
  Assert.IsFalse(FilesDump(Db).Contains('betaone.pas'), 'a project --rebuild must clear the WHOLE DB');
  Assert.AreEqual(Clean, FilesDump(Db), 'the project rebuild converges on the clean project');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV240SubdirRebuildTest);

end.
