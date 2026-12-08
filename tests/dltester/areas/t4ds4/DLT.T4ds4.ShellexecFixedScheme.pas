unit DLT.T4ds4.ShellexecFixedScheme;

/// <summary>Twin of run_shellexec_fixed_scheme.ps1: unsafe-shellexecute: a hardcoded non-file URI scheme (obsidian:// via a local, https:// inline) stays silent; a runtime lpFile with nil lpParameters (file:// + data, a bare variable, a reassigned local) is silent since the 2026-08-27 owner ruling; "cmd.exe /c " + data STILL fires (the control).</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner Check names with the fixture lines 13 / 18 / 25 / 30 / 37 / 45). Fixture unit written in Delphi, call-site lines located from it; one spawned engine lint (stdout only). Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shellexec_fixed_scheme.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4ShellexecFixedSchemeTest = class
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
    procedure T1SchemeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..6] of string = (
    'all six fixture call sites located',
    'obsidian:// via a local (line 13)',
    'https:// concatenated inline (line 18)',
    'file:// + data (line 25) is now silent',
    'a bare variable (line 30) is now silent',
    'reassigned after a safe value (line 45) is now silent',
    '''cmd.exe /c '' + data (line 37) STILL fires');
  PROCS: array[0..5] of string = ('Safe_FixedScheme', 'Safe_HttpsInline', 'Unsafe_FileScheme', 'Unsafe_BareVariable', 'Unsafe_ExeConcat', 'Unsafe_Reassigned');
  SRC_TEXT =
    'unit uShellScheme;'#10'interface'#10'implementation'#10'uses Winapi.Windows, Winapi.ShellAPI, System.NetEncoding;'#10 +
    'procedure Safe_FixedScheme(const Name: string);'#10'var Uri: string;'#10'begin'#10'  Uri := ''obsidian://open?vault='' + TNetEncoding.URL.Encode(Name);'#10 +
    '  ShellExecute(0, ''open'', PChar(Uri), nil, nil, SW_SHOWNORMAL);'#10'end;'#10 +
    'procedure Safe_HttpsInline(const Q: string);'#10'begin'#10'  ShellExecute(0, ''open'', PChar(''https://example.com/?q='' + Q), nil, nil, SW_SHOWNORMAL);'#10'end;'#10 +
    'procedure Unsafe_FileScheme(const P: string);'#10'var Uri: string;'#10'begin'#10'  Uri := ''file://'' + P;'#10 +
    '  ShellExecute(0, ''open'', PChar(Uri), nil, nil, SW_SHOWNORMAL);'#10'end;'#10 +
    'procedure Unsafe_BareVariable(const P: string);'#10'begin'#10'  ShellExecute(0, ''open'', PChar(P), nil, nil, SW_SHOWNORMAL);'#10'end;'#10 +
    'procedure Unsafe_ExeConcat(const P: string);'#10'var Cmd: string;'#10'begin'#10'  Cmd := ''cmd.exe /c '' + P;'#10 +
    '  ShellExecute(0, ''open'', PChar(Cmd), nil, nil, SW_SHOWNORMAL);'#10'end;'#10 +
    'procedure Unsafe_Reassigned(const P: string);'#10'var Uri: string;'#10'begin'#10'  Uri := ''obsidian://open?vault=x'';'#10'  Uri := P;'#10 +
    '  ShellExecute(0, ''open'', PChar(Uri), nil, nil, SW_SHOWNORMAL);'#10'end;'#10'end.'#10;

/// <summary>The runner's ShellLineIn: the 1-based line of the first ShellExecute( at or after the procedure header; -1 when missing.</summary>
function ShellLineIn(const pLines: TArray<string>; const pProc: string): Integer;
begin
  Result:= -1;
  var Start: Integer:= -1;
  for var I: Integer:= 0 to High(pLines) do
    if TRegEx.IsMatch(pLines[I], '^procedure ' + TRegEx.Escape(pProc) + '\b', [roIgnoreCase]) then
    begin
      Start:= I;
      Break;
    end;
  if Start < 0 then
    Exit;
  for var I: Integer:= Start to High(pLines) do
    if pLines[I].Contains('ShellExecute(') then
      Exit(I + 1);
end;

procedure TDLT4ds4ShellexecFixedSchemeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4shellscheme');
  try
    var Src: string:= Fx.P('uShellScheme.pas');
    TT4s4.Put(Src, SRC_TEXT);
    var Lines: TArray<string>:= Fx.Text('uShellScheme.pas').Split([#13#10]);
    var Ln: array[0..5] of Integer;
    var Located: Boolean:= True;
    for var I: Integer:= 0 to High(PROCS) do
    begin
      Ln[I]:= ShellLineIn(Lines, PROCS[I]);
      Located:= Located and (Ln[I] <> -1);
    end;
    FRec.Add(IDS[0], Located, '');
    var Fired: TArray<Integer>:= nil;
    for var L: string in TT3.Go(Fx, ['lint', Src]).StdOut.Split([#10]) do
      if L.Contains('unsafe-shellexecute') then
      begin
        var M: TMatch:= TRegEx.Match(L, ':(\d+):');
        if M.Success then
          Fired:= Fired + [StrToInt(M.Groups[1].Value)];
      end;
    FRec.Add(IDS[1], not TT3.Has(Fired, Ln[0]), 'the real DoObsidian shape -- routine-scoped single assignment');
    FRec.Add(IDS[2], not TT3.Has(Fired, Ln[1]), '');
    FRec.Add(IDS[3], not TT3.Has(Fired, Ln[2]), 'a runtime path with nil lpParameters carries no command line');
    FRec.Add(IDS[4], not TT3.Has(Fired, Ln[3]), '');
    FRec.Add(IDS[5], not TT3.Has(Fired, Ln[5]), 'the scheme exemption no longer decides anything for lpFile');
    FRec.Add(IDS[6], TT3.Has(Fired, Ln[4]), 'lpFile names an interpreter, so the arguments are inside it');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4ShellexecFixedSchemeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4ShellexecFixedSchemeTest.T1SchemeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SchemeCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4ShellexecFixedSchemeTest);

end.
