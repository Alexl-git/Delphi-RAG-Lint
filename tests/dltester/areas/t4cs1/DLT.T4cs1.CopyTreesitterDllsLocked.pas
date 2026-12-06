unit DLT.T4cs1.CopyTreesitterDllsLocked;

/// <summary>Twin of run_copy_treesitter_dlls_locked.ps1: Copy-TreeSitterDlls (lib\CliBuildPaths.ps1) must not throw on a DLL that is already in place, identical, and held open (a loaded image under the parallel battery); must throw when the DLL in place DIFFERS and is held (a stale DLL is never silently kept); and must copy a different DLL that is not held. The twin holds the destination open with a share-deny-write handle, as the runner does with FileShare.Read.</summary>
/// <remarks>3 runner checks -> 3 tests, 1:1 (ids = the runner's Check names). The function under test runs in a pwsh child that dot-sources the tree's lib\CliBuildPaths.ps1 (one child per arm; it reports the exception text, empty = no throw). Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_copy_treesitter_dlls_locked.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1CopyTreesitterDllsLockedTest = class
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
    procedure T1CopyLockedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  DLT.Paths,
  DLT.T4cs1.Common;

const
  ID_A1 = 'A1 no throw';
  ID_B1 = 'B1 throws (a stale DLL is not kept silently)';
  ID_C1 = 'C1 copied';
  DLL_SIZE = 64;

/// <summary>The runner's Try-Copy: the exception text of Copy-TreeSitterDlls, '' when it did not throw.</summary>
function TryCopy(pFx: TC4Fx): string;
begin
  var Cmd: string:= '$ErrorActionPreference = ''Stop''; . ''' + TDLPaths.Repo('tests\autotest\lib\CliBuildPaths.ps1') + ''';'
    + ' try { Copy-TreeSitterDlls -Dest ''' + pFx.P('dest') + ''' -SourceDir ''' + pFx.P('src') + ''' | Out-Null; ''R[]'' }'
    + ' catch { ''R['' + $_.Exception.Message + '']'' }';
  var O: string:= TT4cs1.Pwsh(pFx, ['-Command', Cmd]).StdOut;
  var P: Integer:= O.LastIndexOf('R[');
  Result:= (if P < 0 then 'NO-ANSWER ' + O else Trim(O.Substring(P + 2).Replace(']', '')));
end;

/// <summary>64 bytes, counting up (pUp) or down.</summary>
function Pattern(pUp: Boolean): TBytes;
begin
  SetLength(Result, DLL_SIZE);
  for var I: Integer:= 0 to DLL_SIZE - 1 do
    Result[I]:= (if pUp then I + 1 else DLL_SIZE - I);
end;

procedure TDLT4cs1CopyTreesitterDllsLockedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1copyts');
  try
    TDirectory.CreateDirectory(Fx.P('src'));
    TDirectory.CreateDirectory(Fx.P('dest'));
    var SrcF: string:= Fx.P('src\tree-sitter-fake.dll');
    var DstF: string:= Fx.P('dest\tree-sitter-fake.dll');
    TFile.WriteAllBytes(SrcF, Pattern(True));
    TryCopy(Fx);  // first copy: the DLL is in place now

    // A. identical DLL in place, held open (as a loaded image is)
    var H: TFileStream:= TFileStream.Create(DstF, fmOpenRead or fmShareDenyWrite);
    var Ea: string;
    try
      Ea:= TryCopy(Fx);
    finally
      H.Free;
    end;
    FRec.Add(ID_A1, Ea = '', '[' + Ea + ']');

    // B. CONTROL: a DIFFERENT DLL in place, held open
    TFile.WriteAllBytes(SrcF, Pattern(False));
    H:= TFileStream.Create(DstF, fmOpenRead or fmShareDenyWrite);
    var Eb: string;
    try
      Eb:= TryCopy(Fx);
    finally
      H.Free;
    end;
    FRec.Add(ID_B1, Eb <> '', '[' + Eb + ']');

    // C. a different DLL in place, not held
    var Ec: string:= TryCopy(Fx);
    var Same: Boolean:= C4SameBytes(TFile.ReadAllBytes(SrcF), TFile.ReadAllBytes(DstF));
    FRec.Add(ID_C1, (Ec = '') and Same, '[' + Ec + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1CopyTreesitterDllsLockedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1CopyTreesitterDllsLockedTest.T1CopyLockedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1CopyLockedCheck', [ID_A1, ID_B1, ID_C1]);
  TDUnitX.RegisterTestFixture(TDLT4cs1CopyTreesitterDllsLockedTest);

end.
