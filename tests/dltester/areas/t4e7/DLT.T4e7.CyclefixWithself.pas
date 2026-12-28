unit DLT.T4e7.CyclefixWithself;

/// <summary>Twin of run_cyclefix_withself.ps1: a Self-qualified member inside `with X as TClass do` does not refuse recipe R2
/// (with-member), also for an uncarried ancestor member (Self.Name); positive control: an unqualified method (Ping) there is
/// refused; with RAD Studio, the compile-gated `cycles --fix --apply` breaks the cycle and the program still prints the
/// consumer's InBuf.</summary>
/// <remarks>FIXDCC + ENGDCC: index / `cycles --plan` on the process route (TT4e7Fx, scratch DBs, a STUB library indexed in the
/// scratch folder, never a real library); `cycles --fix --apply` (the engine compiles) through TT4eDcc.GatedRun. The runner
/// skips only part (c) without rsvars.bat; so does the twin (those 4 tests pass with the SKIP text).
/// 13 checks -> 13 tests. Category t4e7.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_cyclefix_withself.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e7')]
  TDLT4e7CyclefixWithselfTest = class
  strict private
    FRec: TC4Rec;
    FSkipC: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e7CyclefixWithselfCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e7.Common;

type
  /// <summary>New-Copy's result.</summary>
  TWsCopy = record
    Dir, Dproj, Db: string;
    IndexExit: Integer;
  end;

  /// <summary>Get-Plan's result.</summary>
  TWsPlan = record
    Exit_: Integer;
    Text: string;
  end;

const
  TAIL_LINES = 4;
  CRLF = #13#10;
  FIXTURE = 'tests\fixtures\cyclefix\withself';
  BODY = '  with pPort as TDemoGagePort do' + CRLF + '    Log.Add(''data '' + Self.InBuf);';
  HANDOVER = 'by **member hand-over through an extracted interface**';
  REFUSED_WM = 'refused: with-member';
  STUB_SYSTEM = 'unit System;'#10#10'interface'#10#10'type'#10'  TObject = class'#10'  end;'#10#10'  IInterface = interface'#10 +
    '  end;'#10#10'implementation'#10#10'end.'#10;
  STUB_CLASSES = 'unit System.Classes;'#10#10'interface'#10#10'type'#10'  TPersistent = class(TObject)'#10'  end;'#10#10 +
    '  TComponent = class(TPersistent, IInterface)'#10'  private'#10'    FName: string;'#10'  public'#10'    procedure Ping;'#10 +
    '    property Name: string read FName;'#10'  end;'#10#10'  TStrings = class(TPersistent)'#10'  end;'#10#10 +
    'implementation'#10#10'end.'#10;
  C_S0 = 's0 the stub library was indexed';
  C_A0 = 'a0 indexed';
  C_A1 = 'a1 plan exit 0';
  C_A2 = 'a2 no with-member refusal';
  C_A3 = 'a3 cut by member hand-over';
  C_A4 = 'a4 Self.Name (an uncarried ancestor member, qualified) proceeds too';
  C_B0 = 'b0 indexed';
  C_B1 = 'b1 refused: with-member naming Ping';
  C_B2 = 'b2 not cut by member hand-over';
  C_C0 = 'c0 indexed';
  C_C1 = 'c1 --fix --apply exit 0 (compile gate passed)';
  C_C2 = 'c2 re-indexed: No circular unit dependencies found.';
  C_C3 = 'c3 the program still prints the consumer''s InBuf';
  PART_C: array[0..3] of string = (C_C0, C_C1, C_C2, C_C3);

function Ids: TArray<string>;
begin
  Result:= [C_S0, C_A0, C_A1, C_A2, C_A3, C_A4, C_B0, C_B1, C_B2, C_C0, C_C1, C_C2, C_C3];
end;

procedure SetText(const pPath, pText: string);
begin
  TFile.WriteAllText(pPath, TRegEx.Replace(pText, '\r?\n', CRLF), TEncoding.ASCII);
end;

function NewCopy(pFx: TT4e7Fx; const pTag, pNewBody: string): TWsCopy;
begin
  Result.Dir:= pFx.P(pTag);
  TDirectory.CreateDirectory(Result.Dir);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE)) do
  begin
    var Ext: string:= TPath.GetExtension(F);
    if SameText(Ext, '.pas') or SameText(Ext, '.dpr') or SameText(Ext, '.dproj') then
      TFile.Copy(F, TPath.Combine(Result.Dir, TPath.GetFileName(F)), True);
  end;
  if pNewBody <> '' then
  begin
    var P: string:= TPath.Combine(Result.Dir, 'DemoUIConnect.pas');
    var T: string:= TFile.ReadAllText(P);
    if not T.Contains(BODY) then
      raise ET4e7.Create('anchor not found in ' + P);
    TFile.WriteAllText(P, T.Replace(BODY, pNewBody), TEncoding.ASCII);
  end;
  Result.Dproj:= TPath.Combine(Result.Dir, 'WithSelf.dproj');
  Result.Db:= pFx.P(pTag + '.sqlite');
  Result.IndexExit:= pFx.IndexProj(Result.Dproj, Result.Db, []).Code;
end;

function GetPlan(pFx: TT4e7Fx; const pC: TWsCopy; const pStub: string): TWsPlan;
begin
  pFx.OutOnly:= True;
  try
    var R: TC4Res:= pFx.Run(['cycles', '--db', pC.Db, '--plan', '--library-db', pStub]);
    Result.Exit_:= R.Code;
    Result.Text:= R.Out;
  finally
    pFx.OutOnly:= False;
  end;
end;

procedure TDLT4e7CyclefixWithselfTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkipC:= '';
  var Fx: TT4e7Fx:= TT4e7Fx.Create('t4e7withself');
  try
    try
      var StubDir: string:= Fx.P('stublib');
      TDirectory.CreateDirectory(StubDir);
      SetText(TPath.Combine(StubDir, 'System.pas'), STUB_SYSTEM);
      SetText(TPath.Combine(StubDir, 'System.Classes.pas'), STUB_CLASSES);
      var Stub: string:= Fx.P('stub-library.sqlite');
      var S: TC4Res:= Fx.Run(['index', StubDir, '--db', Stub]);
      FRec.Add(C_S0, (S.Code = 0) and TFile.Exists(Stub), 'exit=' + S.Code.ToString);

      var A: TWsCopy:= NewCopy(Fx, 'a', '');
      FRec.Add(C_A0, A.IndexExit = 0, 'exit=' + A.IndexExit.ToString);
      var Pa: TWsPlan:= GetPlan(Fx, A, Stub);
      FRec.Add(C_A1, Pa.Exit_ = 0, 'exit=' + Pa.Exit_.ToString);
      FRec.Add(C_A2, not Pa.Text.Contains(REFUSED_WM));
      FRec.Add(C_A3, Pa.Text.Contains(HANDOVER));

      var A4: TWsCopy:= NewCopy(Fx, 'a4', '  with pPort as TDemoGagePort do' + CRLF +
        '    Log.Add(''data '' + Self.InBuf + Self.Name);');
      var P4: TWsPlan:= GetPlan(Fx, A4, Stub);
      FRec.Add(C_A4, (P4.Exit_ = 0) and P4.Text.Contains(HANDOVER) and not P4.Text.Contains(REFUSED_WM),
        'exit=' + P4.Exit_.ToString);

      var B: TWsCopy:= NewCopy(Fx, 'b', '  with pPort as TDemoGagePort do' + CRLF + '  begin' + CRLF +
        '    Log.Add(''data '' + Self.InBuf);' + CRLF + '    Ping;' + CRLF + '  end;');
      FRec.Add(C_B0, B.IndexExit = 0, 'exit=' + B.IndexExit.ToString);
      var Pb: TWsPlan:= GetPlan(Fx, B, Stub);
      FRec.Add(C_B1, C4Rx(Pb.Text, 'refused: with-member -- inside `with \.\.\. as TDemoGagePort do`, `Ping` is a method'));
      FRec.Add(C_B2, not Pb.Text.Contains(HANDOVER));

      if not TT4eDcc.Available then
      begin
        FSkipC:= 'SKIP (c): RAD Studio not installed';
        Exit;
      end;
      var C: TWsCopy:= NewCopy(Fx, 'c', '');
      FRec.Add(C_C0, C.IndexExit = 0, 'exit=' + C.IndexExit.ToString);
      var F: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['cycles', '--fix', '--build-timeout', '1800', '--project',
        C.Dproj, '--db', C.Db, '--library-db', Stub, '--cycle', '1', '--apply', '--build-in-project', '--no-backup', '--shadow-out', Fx.P('c-shadow')],
        Fx.Work);
      FRec.Add(C_C1, F.ExitCode = 0, 'exit=' + F.ExitCode.ToString + ' ' + TT4e7.Tail(F.Both, TAIL_LINES));
      Fx.IndexProj(C.Dproj, C.Db, []);
      Fx.OutOnly:= True;
      var After: string:= Fx.Run(['cycles', '--db', C.Db]).Out;
      Fx.OutOnly:= False;
      FRec.Add(C_C2, After.Contains('No circular unit dependencies found.'), TT4e7.OneLine(After));
      var ExeP: string:= TPath.Combine(C.Dir, 'Win64\Debug\WithSelf.exe');
      if TFile.Exists(ExeP) then
      begin
        var Out: string:= TDLProcess.Run(ExeP, [], C.Dir).StdOut;
        FRec.Add(C_C3, Out.Contains('[gageport] data 42') and not Out.Contains('port-raw'), TT4e7.OneLine(Out));
      end
      else
        FRec.Add(C_C3, False, 'the compile gate left no built program to run: ' + ExeP);
    except
      on E: Exception do
        TT4e7.NotReached(FRec, Ids, FRec.Count, E.ClassName + ': ' + E.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e7CyclefixWithselfTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e7CyclefixWithselfTest.TT4e7CyclefixWithselfCheck(const pId: string);
begin
  if FSkipC <> '' then
    for var Id: string in PART_C do
      if Id = pId then
        Assert.Pass(FSkipC);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e7CyclefixWithselfCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e7CyclefixWithselfTest);

end.
