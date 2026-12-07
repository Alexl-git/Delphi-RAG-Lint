unit DLT.T4as4.V151Docu5TamperRescan;

/// <summary>Twin of run_v151_DOCU5_tamper_rescan.ps1: `document` (--unit, --qname, --project, document-all) detects a source tampered after the index (same size, same mtime) and rescans it with a WARN naming the file, exit 0; a second run is quiet.</summary>
/// <remarks>Same 9 checks as the runner, in the runner's order (each tamper changes the fixture); every engine call is spawned, stdout and stderr merged. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_DOCU5_tamper_rescan.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V151Docu5TamperRescanTest = class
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
    procedure T4TamperCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as1.Common,
  DLT.T4as4.Fixtures;

/// Replaces a text with another of the same length and restores the file's modification time.
procedure Tamper(const pPath, pFrom, pTo: string);
begin
  var When: TDateTime:= TFile.GetLastWriteTimeUtc(pPath);
  var Txt: string:= TFile.ReadAllText(pPath, TEncoding.ASCII);
  if Length(pFrom) <> Length(pTo) then
    raise Exception.Create('tamper must keep the size');  // dl:ok raise-bare-exception@bc1e -- REVIEWED 2026-12-07 DTEST4A: reviewed fixture/twin code
  TFile.WriteAllText(pPath, Txt.Replace(pFrom, pTo), TEncoding.ASCII);
  TFile.SetLastWriteTimeUtc(pPath, When);
end;

function Warns(const pText, pFile: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, 'WARN[^\r\n]*' + pFile, [roIgnoreCase]);
end;

procedure TDLT4as4V151Docu5TamperRescanTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4docu5');
  try
    Fx.Put('Core.pas', TT44Fix.V151Docu5TamperRescan1);
    Fx.Put('App.pas', TT44Fix.V151Docu5TamperRescan2);
    Fx.Put('Fx.dpr', TT44Fix.V151Docu5TamperRescan3);
    var Dpr: string:= Fx.P('Fx.dpr');
    var Core: string:= Fx.P('Core.pas');
    var App: string:= Fx.P('App.pas');
    var Ix: TDLProcResult:= TT4.Go(Fx, ['index', '--project', Dpr, '--db', Fx.Db]);
    if Ix.ExitCode <> 0 then
      raise Exception.Create('fixture index failed: ' + Ix.Both);  // dl:ok raise-bare-exception@109e -- REVIEWED 2026-12-07 DTEST4A: reviewed fixture/twin code
    var P1: TDLProcResult:= TT4.Go(Fx, ['document', '--unit', App, '--db', Fx.Db]);
    FRec.Add('P1 untouched: exit 0, no WARN', (P1.ExitCode = 0) and not P1.Both.Contains('WARN'), 'exit ' + IntToStr(P1.ExitCode));
    Tamper(Core, 'EAlpha', 'EAlphX');
    var T1: TDLProcResult:= TT4.Go(Fx, ['document', '--unit', App, '--db', Fx.Db]);
    FRec.Add('T1 callee tampered: exit 0', T1.ExitCode = 0, 'exit ' + IntToStr(T1.ExitCode));
    FRec.Add('T1 callee tampered: WARN names Core.pas', Warns(T1.Both, 'Core\.pas'), T1.Both);  // dl:ok duplicate-code@0b82 -- REVIEWED 2026-12-07 DTEST4A: reviewed fixture/twin code
    var T2: TDLProcResult:= TT4.Go(Fx, ['document', '--unit', App, '--db', Fx.Db]);
    FRec.Add('T2 after rescan: no WARN', (T2.ExitCode = 0) and not T2.Both.Contains('WARN'), 'exit ' + IntToStr(T2.ExitCode));
    Tamper(Core, 'EAlphX', 'EAlphY');
    var T4: TDLProcResult:= TT4.Go(Fx, ['document', '--qname', 'App.UseAlpha', '--db', Fx.Db]);
    FRec.Add('T4 --qname, callee tampered: WARN names Core.pas', Warns(T4.Both, 'Core\.pas'), 'exit ' + IntToStr(T4.ExitCode));
    Tamper(App, 'UseAlpha', 'UseAlphb');
    var T3: TDLProcResult:= TT4.Go(Fx, ['document', '--unit', App, '--db', Fx.Db]);
    FRec.Add('T3 own file tampered: exit 0, WARN names App.pas', (T3.ExitCode = 0) and Warns(T3.Both, 'App\.pas'), 'exit ' + IntToStr(T3.ExitCode));
    Tamper(Core, 'EAlphY', 'EAlphZ');
    var B1: TDLProcResult:= TT4.Go(Fx, ['document', '--project', Dpr, '--db', Fx.Db]);
    FRec.Add('B1 --project, callee tampered: exit 0, WARN names Core.pas', (B1.ExitCode = 0) and Warns(B1.Both, 'Core\.pas'), 'exit ' + IntToStr(B1.ExitCode));
    Tamper(Core, 'EAlphZ', 'EAlphW');
    var B2: TDLProcResult:= TT4.Go(Fx, ['document-all', '--db', Fx.Db]);
    FRec.Add('B2 document-all, callee tampered: exit 0, WARN names Core.pas', (B2.ExitCode = 0) and Warns(B2.Both, 'Core\.pas'), 'exit ' + IntToStr(B2.ExitCode));
    var B3: TDLProcResult:= TT4.Go(Fx, ['document-all', '--db', Fx.Db]);
    FRec.Add('B3 document-all after rescan: no WARN', (B3.ExitCode = 0) and not B3.Both.Contains('WARN'), 'exit ' + IntToStr(B3.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V151Docu5TamperRescanTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V151Docu5TamperRescanTest.T4TamperCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4TamperCheck', ['P1 untouched: exit 0, no WARN', 'T1 callee tampered: exit 0', 'T1 callee tampered: WARN names Core.pas', 'T2 after rescan: no WARN',
    'T4 --qname, callee tampered: WARN names Core.pas', 'T3 own file tampered: exit 0, WARN names App.pas', 'B1 --project, callee tampered: exit 0, WARN names Core.pas',
    'B2 document-all, callee tampered: exit 0, WARN names Core.pas', 'B3 document-all after rescan: no WARN']);
  TDUnitX.RegisterTestFixture(TDLT4as4V151Docu5TamperRescanTest);

end.
