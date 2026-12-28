unit DLT.T220psfhelp.EncodingGuardBareCr;

/// <summary>The control of the bare-CR clause of the byte guard: a CR inside a line and a CR as the last byte are found, on a tree with and
/// without git, with and without a backslash at the end of its root.</summary>
/// <remarks>Took the place of run_encoding_guard_barecr_control.ps1 (9 checks, 1:1). Since 2.11 the guard itself is Delphi (DLT.V311nops.Bytes),
/// so nothing here starts PowerShell. Category t220psfhelp.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_encoding_guard_barecr_control.ps1 twin.</summary>
  [TestFixture]
  [Category('t220psfhelp')]
  TDLT220psfhelpEncodingGuardBareCrTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole control once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure BareCrCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.StrUtils,
  DLT.Process,
  DLT.Paths,
  DLT.V311nops.Bytes;

const
  ID_A1 = 'A: clean CRLF tree has a bare-CR check';
  ID_A2 = 'A: ... and it PASSES';
  ID_A3 = 'A: guard exit 0 on the clean tree';
  ID_B1 = 'B: bare CR mid-line -> the check FAILS';
  ID_B2 = 'B: guard exit 1';
  ID_B3 = 'B: the offender is named';
  ID_C1 = 'C: trailing bare CR (last byte) -> the check FAILS';
  ID_D1 = 'D: tracked offender, -Repo without a trailing backslash -> FAILS';
  ID_E1 = 'E: the same tree given WITH a trailing backslash -> FAILS too';

function Bytes(const pText: string): TBytes;
begin
  Result:= TEncoding.ASCII.GetBytes(pText);
end;

procedure ReleaseGit(const pGitDir: string);
begin
  if not TDirectory.Exists(pGitDir) then Exit;
  for var F: string in TDirectory.GetFiles(pGitDir, '*', TSearchOption.soAllDirectories) do
    TFile.SetAttributes(F, []);
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('psfbarecr');
  try
    var Tmp: string:= Fx.Work;
    TDirectory.CreateDirectory(TPath.Combine(Tmp, 'tests'));
    TFile.Copy(TDLPaths.Repo('.gitattributes'), TPath.Combine(Tmp, '.gitattributes'), True);
    { the guard asks for the fixtures it exempts }
    for var I: Integer:= 0 to High(EXEMPT_FILES) do
    begin
      var Rel: string:= EXEMPT_FILES[I, 0].Replace('/', '\');
      TDirectory.CreateDirectory(ExtractFilePath(TPath.Combine(Tmp, Rel)));
      TFile.Copy(TDLPaths.Repo(Rel), TPath.Combine(Tmp, Rel), True);
    end;
    TFile.WriteAllBytes(TPath.Combine(Tmp, 'tests\Good.pas'), Bytes('unit Good;'#13#10'interface'#13#10'implementation'#13#10'end.'#13#10));

    var Failed: string;
    var Run: TFunc<string, TByteCheck>:=
      function(pRoot: string): TByteCheck
      begin
        var G: TByteGuard:= TByteGuard.Create(pRoot);
        try
          Failed:= G.Failed;
          Result:= G.Find(CHECK_CR);
        finally
          G.Free;
        end;
      end;

    var A: TByteCheck:= Run(Tmp);
    FRec.Add(ID_A1, MatchText(CHECK_CR, TByteGuard.Names), A.Detail);
    FRec.Add(ID_A2, A.Ok, A.Detail);
    FRec.Add(ID_A3, Failed = '', Failed);

    var Bad: string:= TPath.Combine(Tmp, 'tests\Bad.pas');
    TFile.WriteAllBytes(Bad, Bytes('unit Bad;'#13#10'var a: Integer;'#13'var b: Integer;'#13#10'end.'#13#10));
    var B: TByteCheck:= Run(Tmp);
    FRec.Add(ID_B1, not B.Ok, B.Detail);
    FRec.Add(ID_B2, Failed = CHECK_CR, Failed);
    FRec.Add(ID_B3, B.Detail.Contains('Bad.pas'), B.Detail);

    TFile.WriteAllBytes(Bad, Bytes('unit Bad;'#13#10'end.'#13#10#13));
    FRec.Add(ID_C1, not Run(Tmp).Ok, Failed);

    { 1.69 RULES-TAIL: a root with a backslash at its end cut one character too many off every relative path, so no file matched
      git's list, every fault became a warning and the guard passed on a bad tree. }
    var Git: string:= FileSearch('git.exe', GetEnvironmentVariable('PATH'));
    TDLProcess.Run(Git, ['-C', Tmp, 'init', '-q']);
    TDLProcess.Run(Git, ['-C', Tmp, '-c', 'core.autocrlf=false', '-c', 'core.safecrlf=false', 'add', '-A']);
    FRec.Add(ID_D1, not Run(Tmp).Ok, Failed);
    FRec.Add(ID_E1, not Run(Tmp + '\').Ok, Failed);
    ReleaseGit(TPath.Combine(Tmp, '.git'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT220psfhelpEncodingGuardBareCrTest.BareCrCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('BareCrCheck', [ID_A1, ID_A2, ID_A3, ID_B1, ID_B2, ID_B3, ID_C1, ID_D1, ID_E1]);
  TDUnitX.RegisterTestFixture(TDLT220psfhelpEncodingGuardBareCrTest);

end.
