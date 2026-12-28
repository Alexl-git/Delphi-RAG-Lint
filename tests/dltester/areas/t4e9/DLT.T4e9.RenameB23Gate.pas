unit DLT.T4e9.RenameB23Gate;

/// <summary>Twin of run_v1511_RENAME_b23_gate.ps1: B23: `rename --kind param --apply` on a method whose name another class shares edits only its own declaration, header and body, and the compile gate builds the result clean (no E2037, the exe prints 3).</summary>
/// <remarks>ENGDCC: the rename (the engine compiles through its gate) runs through TT4eDcc.GatedRun on TDLPaths.EngineExe; the index call on the process route (TT4e9Fx). Fixture written into a TC4Fx scratch folder. rsvars.bat missing -> the runner SKIP for every id. 3 checks -> 3 tests. Category t4e9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RENAME_b23_gate.ps1 twin.</summary>
  [TestFixture]
  [Category('t4e9')]
  TDLT4e9RenameB23GateTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TT4e9RenameB23GateCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Classes,
  System.Types,
  System.RegularExpressions,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.DateUtils,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,  // dl:ok uses-global-census@d704 -- REVIEWED 2026-12-08 DTEST4E-LINT: test twin: build helpers use t4e_rsvars / t4e_build_timeout_ms from DLT.T4e.Dcc by design, not a travels-together pair
  DLT.T4e9.Common;

const
  C_S1 = 's1 apply through the gate: exit 0; TA declaration, header and body renamed';
  C_S2 = 's2 TB.Go keeps pX in its declaration and header';
  C_S3 = 's3 no E2037; the gate built it and the exe prints 3';
  HEADER_COL = 16;
  BUILD_TIMEOUT_S = 600;

function UnitLines: TArray<string>;
begin
  Result:= ['unit uSame;', '', 'interface', '', 'type', '  TA = class', '  public', '    function Go(pX: Integer): Integer;',
    '  end;', '  TB = class', '  public', '    function Go(pX: Integer): Integer;', '  end;', '', 'function Run: Integer;', '',
    'implementation', '', 'function TA.Go(pX: Integer): Integer;', 'begin', '  Result:= pX + 1;', 'end;', '',
    'function TB.Go(pX: Integer): Integer;', 'begin', '  Result:= pX * 2;', 'end;', '', 'function Run: Integer;', 'var',
    '  A: TA;', '  B: TB;', 'begin', '  A:= TA.Create;', '  B:= TB.Create;', '  Result:= A.Go(0) + B.Go(1);', '  A.Free;',
    '  B.Free;', 'end;', '', 'end.'];
end;

function Ids: TArray<string>;
begin
  Result:= [C_S1, C_S2, C_S3];
end;

procedure WriteAscii(const pPath: string; const pLines: array of string);
begin
  TFile.WriteAllText(pPath, string.Join(#13#10, pLines) + #13#10, TEncoding.ASCII);
end;

procedure TDLT4e9RenameB23GateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if not TT4eDcc.Available then
  begin
    FSkip:= 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')';
    Exit;
  end;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t4e9b23');
  try
    try
      var Dir: string:= Fx.P('p');
      TDirectory.CreateDirectory(Dir);
      var X: string:= TFile.ReadAllText(TDLPaths.Repo('tests\fixtures\refactor\rename\PrecRen.dproj'));
      X:= X.Replace('PrecRen', 'Same').Replace('{6A1F3C52-91B7-4D3E-8E20-5C7A2B9D1E44}', '{C3C3C3C3-0000-4000-8000-000000000023}');
      X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnTypes\.pas"/>\r?\n', '');
      X:= TRegEx.Replace(X, '(?m)^\s*<DCCReference Include="RnUse\.pas"/>\r?\n', '');
      X:= X.Replace('<DelphiCompile ', '<DCCReference Include="uSame.pas"/>'#13#10'        <DelphiCompile ');
      var Proj: string:= TPath.Combine(Dir, 'Same.dproj');
      var Pas: string:= TPath.Combine(Dir, 'uSame.pas');
      TFile.WriteAllText(Proj, X, TEncoding.ASCII);
      WriteAscii(TPath.Combine(Dir, 'Same.dpr'), ['program Same;', '', '{$APPTYPE CONSOLE}', '', 'uses', '  uSame in ''uSame.pas'';',
        '', 'begin', '  Writeln(Run);', 'end.']);
      WriteAscii(Pas, UnitLines);
      var Db: string:= TPath.Combine(Dir, 'Same.sqlite');
      Fx.IndexProj(Proj, Db, ['--library-db', 'none']);
      var Hdr: Integer:= 0;
      var All: TArray<string>:= TFile.ReadAllLines(Pas);
      for var I: Integer:= 0 to High(All) do
        if All[I] = 'function TA.Go(pX: Integer): Integer;' then
          Hdr:= I + 1;
      var R: TDLProcResult:= TT4eDcc.GatedRun(TDLPaths.EngineExe, ['rename', '--kind', 'param', '--in', Pas, '--line', Hdr.ToString,
        '--col', HEADER_COL.ToString, '--to', 'pY', '--db', Db, '--project', Proj, '--build-timeout', BUILD_TIMEOUT_S.ToString,
        '--build-in-project', '--apply', '--no-backup'], Fx.Work);
      var T: string:= TFile.ReadAllText(Pas);
      FRec.Add(C_S1, (R.ExitCode = 0) and T.Contains('    function Go(pY: Integer): Integer;') and
        T.Contains('function TA.Go(pY: Integer): Integer;') and T.Contains('Result:= pY + 1;'), 'exit ' + R.ExitCode.ToString + ' ' + R.Both);
      FRec.Add(C_S2, T.Contains('function TB.Go(pX: Integer): Integer;') and T.Contains('Result:= pX * 2;') and
        (C4Cnt(T, 'function Go\(pX: Integer\)') = 1), T);
      var Exes: TArray<string>:= TDirectory.GetFiles(Dir, 'Same.exe', TSearchOption.soAllDirectories);
      var Printed: string:= '';
      if Length(Exes) > 0 then
      begin
        TArray.Sort<string>(Exes, TComparer<string>.Construct(
          function(const pA, pB: string): Integer
          begin
            Result:= CompareDateTime(TFile.GetLastWriteTime(pB), TFile.GetLastWriteTime(pA));
          end));
        Printed:= TDLProcess.Run(Exes[0], [], Dir).StdOut.Trim;
      end;
      FRec.Add(C_S3, not C4Rx(R.Both, 'E2037') and C4Rx(R.Both, 'compile gate') and (Printed = '3'), 'exe prints "' + Printed + '" ' + R.Both);
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4e9RenameB23GateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4e9RenameB23GateTest.TT4e9RenameB23GateCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TT4e9RenameB23GateCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT4e9RenameB23GateTest);

end.