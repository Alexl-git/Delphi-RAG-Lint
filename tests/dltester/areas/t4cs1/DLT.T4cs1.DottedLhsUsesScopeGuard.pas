unit DLT.T4cs1.DottedLhsUsesScopeGuard;

/// <summary>Twin of run_dotted_lhs_uses_scope_guard.ps1 (owner, live IDE, 2026-08-19): the LHS of a MEMBER ACCESS must be resolved with the hovering file's own uses clause, as a bare identifier already is. `typeat` on GetDirectoryNameX of TPathX.GetDirectoryNameX(Fnm) must resolve on zzzIoLike.TPathX (the used unit), not the same-named decoy type in the never-used aaaDecoyGui; CONTROL A: the file's OWN field type beats a same-named field in a used unit; CONTROL B: an uncontested member from an unused unit still resolves (the filter narrows, never blanks); CONTROL C: hovering the LHS token names the same unit as the member.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner's Check names). Fixture units are written at run time (ASCII, CRLF) into a lib and an app folder, indexed with two spawned engine calls, probed with `typeat file:line:col --db app --db lib`. Category t4cs1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_dotted_lhs_uses_scope_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs1')]
  TDLT4cs1DottedLhsUsesScopeGuardTest = class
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
    procedure T1DottedLhsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4cs1.Common;

const
  ID_BUILT = 'both indexes built';
  ID_USED = 'member resolves on the USED unit type';
  ID_NOT_DECOY = 'it is NOT the decoy the file never uses';
  ID_A = 'CONTROL A: the file OWN field beats a same-named field in a USED unit';
  ID_B = 'CONTROL B: an UNCONTESTED member from an unused unit still resolves';
  ID_C = 'CONTROL C: hovering the LHS type names the SAME unit as the member';
  COL_OFFSET = 4;

/// <summary>Source text with CRLF line ends.</summary>
function Src(const pLines: array of string): string;
begin
  Result:= '';
  for var L: string in pLines do
    Result:= Result + L + #13#10;
end;

/// <summary>ResolvedAt of the runner: typeat of the token on the first line holding pNeedle; '' when no Resolved: line.</summary>
function ResolvedAt(pFx: TC4Fx; const pFile, pNeedle, pToken, pAppDb, pLibDb: string): string;
begin
  Result:= '';
  var Ls: TArray<string>:= TFile.ReadAllLines(pFile);
  var Ln: Integer:= -1;
  for var I: Integer:= 0 to High(Ls) do
    if Ls[I].Contains(pNeedle) then
    begin
      Ln:= I + 1;
      Break;
    end;
  if Ln < 1 then
    Exit('<needle not found: ' + pNeedle + '>');
  var Col: Integer:= Ls[Ln - 1].IndexOf(pToken) + COL_OFFSET;
  var Out1: string:= TT3.Go(pFx, ['typeat', pFile + ':' + IntToStr(Ln) + ':' + IntToStr(Col), '--db', pAppDb, '--db', pLibDb]).StdOut;
  for var L: string in Out1.Split([#10]) do
  begin
    var M: TMatch:= TRegEx.Match(TrimRight(L), '^\s*Resolved:\s*(.+?)\s*$', [roIgnoreCase]);
    if M.Success then
      Result:= M.Groups[1].Value;
  end;
end;

procedure TDLT4cs1DottedLhsUsesScopeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs1dotted');
  try
    var LibDir: string:= Fx.P('lib');
    var AppDir: string:= Fx.P('app');
    TDirectory.CreateDirectory(LibDir);
    TDirectory.CreateDirectory(AppDir);
    // the DECOY unit: sorts first, indexes first, NEVER used by the probe
    TFile.WriteAllText(LibDir + '\aaaDecoyGui.pas', Src(['unit aaaDecoyGui;', '', 'interface', '', 'type', '  TPathX = class', '  public',
      '    procedure DrawShape;', '  end;', '', '  TSoloDecoyType = class', '  public', '    procedure SoloMemberX;', '  end;', '', 'implementation', '',
      'procedure TPathX.DrawShape;', 'begin', 'end;', '', 'procedure TSoloDecoyType.SoloMemberX;', 'begin', 'end;', '', 'end.']), TEncoding.ASCII);
    // the CORRECT owner: same type NAME, in a unit the probe DOES use
    TFile.WriteAllText(LibDir + '\zzzIoLike.pas', Src(['unit zzzIoLike;', '', 'interface', '', 'type', '  TPathX = record', '  public',
      '    class function GetDirectoryNameX(const APath: string): string; static;', '  end;', '', '  TDecoyHolder = class', '  public',
      '    FSharedFieldX: Integer;', '  end;', '', 'implementation', '', 'class function TPathX.GetDirectoryNameX(const APath: string): string;',
      'begin', '  Result := APath;', 'end;', '', 'end.']), TEncoding.ASCII);
    // the probe: uses zzzIoLike ONLY, and declares its OWN FSharedFieldX
    var Probe: string:= AppDir + '\uProbeDotted.pas';
    TFile.WriteAllText(Probe, Src(['unit uProbeDotted;', '', 'interface', '', 'uses', '  zzzIoLike;', '', 'type', '  TRealThing = class', '  public',
      '    procedure DoRealWorkX;', '  end;', '', '  TOwnerX = class', '  public', '    FSharedFieldX: TRealThing;', '    procedure Run;', '  end;', '',
      'implementation', '', 'procedure TRealThing.DoRealWorkX;', 'begin', 'end;', '', 'procedure TOwnerX.Run;', 'var', '  Fnm: string;', 'begin',
      '  Fnm := TPathX.GetDirectoryNameX(Fnm);', '  FSharedFieldX.DoRealWorkX;', 'end;', '', 'end.']), TEncoding.ASCII);
    // CONTROL B probe: a type that exists ONLY in the unused decoy unit
    var Solo: string:= AppDir + '\uSoloDotted.pas';
    TFile.WriteAllText(Solo, Src(['unit uSoloDotted;', '', 'interface', '', 'uses', '  zzzIoLike;', '', 'procedure Go;', '', 'implementation', '',
      'procedure Go;', 'begin', '  TSoloDecoyType.SoloMemberX;', 'end;', '', 'end.']), TEncoding.ASCII);

    var LibDb: string:= Fx.P('lib.sqlite');
    var AppDb: string:= Fx.P('app.sqlite');
    TT3.Go(Fx, ['index', LibDir, '--db', LibDb]);
    TT3.Go(Fx, ['index', AppDir, '--db', AppDb]);
    FRec.Add(ID_BUILT, TFile.Exists(LibDb) and TFile.Exists(AppDb));

    var Got: string:= ResolvedAt(Fx, Probe, 'TPathX.GetDirectoryNameX(Fnm)', 'GetDirectoryNameX', AppDb, LibDb);
    FRec.Add(ID_USED, Got = 'zzzIoLike.TPathX.GetDirectoryNameX', 'resolved=''' + Got + '''');
    FRec.Add(ID_NOT_DECOY, not TT4cs1.Rx(Got, 'aaaDecoyGui'), 'resolved=''' + Got + '''');
    var GotA: string:= ResolvedAt(Fx, Probe, 'FSharedFieldX.DoRealWorkX', 'DoRealWorkX', AppDb, LibDb);
    FRec.Add(ID_A, GotA = 'uProbeDotted.TRealThing.DoRealWorkX', 'resolved=''' + GotA + '''');
    var GotB: string:= ResolvedAt(Fx, Solo, 'TSoloDecoyType.SoloMemberX', 'SoloMemberX', AppDb, LibDb);
    FRec.Add(ID_B, TT4cs1.Rx(GotB, 'SoloMemberX'), 'resolved=''' + GotB + '''');
    var GotC: string:= ResolvedAt(Fx, Probe, 'TPathX.GetDirectoryNameX(Fnm)', 'TPathX', AppDb, LibDb);
    FRec.Add(ID_C, TT4cs1.Rx(GotC, 'zzzIoLike'), 'resolved=''' + GotC + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs1DottedLhsUsesScopeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs1DottedLhsUsesScopeGuardTest.T1DottedLhsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1DottedLhsCheck', [ID_BUILT, ID_USED, ID_NOT_DECOY, ID_A, ID_B, ID_C]);
  TDUnitX.RegisterTestFixture(TDLT4cs1DottedLhsUsesScopeGuardTest);

end.
