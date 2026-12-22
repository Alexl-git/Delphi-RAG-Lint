unit DLT.T2f1.IndexCwdConfigDbAnchor;

/// <summary>A `.drag-lint.json {"db": ...}` in the directory the operator stands in never redirects an `index` WRITE:
/// `index &lt;dir&gt; --db X` writes X, `index --project` (no --db) writes the project-owned _D-RAG DB, the config DB stays
/// byte-identical; a config DB in the target folder itself is still honoured.</summary>
/// <remarks>Twin of tests\autotest\run_index_cwd_config_db_anchor.ps1 (6 checks -> 6 tests, same expectations; the -Inject
/// positive-control switch of the runner is not part of the default run and is not twinned). The runs happen once, in the
/// fixture set-up, each from its own working directory; category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_cwd_config_db_anchor.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexCwdConfigDbAnchorTest = class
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
    procedure F1CwdAnchorCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Hash,
  DLT.T2f1.Common,
  DLT.T4e4.Common;

function Stamp(const pPath: string): string;
begin
  if not TFile.Exists(pPath) then
    Exit('absent');
  Result:= Format('%d|%s|%s', [TFile.GetSize(pPath), FormatDateTime('yyyymmddhhnnsszzz', TFile.GetLastWriteTimeUtc(pPath)),
    THashSHA2.GetHashStringFromFile(pPath)]);
end;

procedure TDLT2f1IndexCwdConfigDbAnchorTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1cwdanchor');
  try
    var Unit1: string:= 'unit uAnchor;'#10'interface'#10'function Twice(pN: Integer): Integer;'#10'implementation'#10 +
      'function Twice(pN: Integer): Integer;'#10'begin'#10'  Result:= pN * 2;'#10'end;'#10'end.'#10;
    Fx.Put('src\uAnchor.pas', Unit1);
    Fx.Put('proj\uAnchor.pas', Unit1);
    Fx.Put('proj\Anchor.dpr', 'program Anchor;'#10'uses uAnchor in ''uAnchor.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('proj\Anchor.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10 +
      '  <PropertyGroup><MainSource>Anchor.dpr</MainSource></PropertyGroup>'#10 +
      '  <ItemGroup><DCCReference Include="uAnchor.pas"/></ItemGroup>'#10'</Project>'#10);
    TDirectory.CreateDirectory(Fx.P('cwd'));
    var Other: string:= Fx.P('other.sqlite');
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Other]);
    FRec.Add('setup', TFile.Exists(Other), 'other.sqlite not made');
    var Before: string:= Stamp(Other);
    TT2f.Settle;
    Fx.Put('cwd\.drag-lint.json', '{"db": "' + Other.Replace('\', '/') + '"}');
    var Scratch: string:= Fx.P('scratch.sqlite');
    TT2f.Eng(Fx, ['index', Fx.P('src'), '--db', Scratch], Fx.P('cwd'));
    FRec.Add('A1a', TFile.Exists(Scratch), 'the write did not land in the named db');
    FRec.Add('A1b', Stamp(Other) = Before, Stamp(Other));
    var Owned: string:= Fx.P('proj\_D-RAG\Anchor.sqlite');
    TT2f.Eng(Fx, ['index', '--project', Fx.P('proj\Anchor.dproj')], Fx.P('cwd'));
    FRec.Add('A2a', TFile.Exists(Owned), 'the write did not land in the project-owned db ' + Owned);
    FRec.Add('A2b', Stamp(Other) = Before, Stamp(Other));
    var Honoured: string:= Fx.P('honoured.sqlite');
    Fx.Put('src\.drag-lint.json', '{"db": "' + Honoured.Replace('\', '/') + '"}');
    { 2.2 ISOGUARD: a db a defaults file chose is written only by a DEPLOYED (or isolated) engine, and the in-process
      engine is the tester exe, so this one runs a spawned copy laid out like third_party\dll-win64. }
    var Deployed: string:= TT4.PrivateEngine(Fx, 'repo\third_party\dll-win64');
    TT4.OutOf(Deployed, Fx.P('src'), ['index', Fx.P('src')]);
    FRec.Add('A3', TFile.Exists(Honoured), 'the config db of the target folder was not honoured');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexCwdConfigDbAnchorTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexCwdConfigDbAnchorTest.F1CwdAnchorCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1CwdAnchorCheck', ['setup', 'A1a', 'A1b', 'A2a', 'A2b', 'A3']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexCwdConfigDbAnchorTest);

end.
