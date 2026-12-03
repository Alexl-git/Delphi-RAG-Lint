unit DLT.Misc.MspSplitArglist;

/// <summary>multiple-statements-per-line must not fire inside a call whose argument list is split across
/// lines (a wrapped CreateProcess), while genuine packing (two assignments, two calls on one line) still fires.</summary>
/// <remarks>Twin of tests\lint\run_msp_split_arglist.ps1 (3 checks -> 3 tests, same fixtures and expectations).
/// Category misc.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_msp_split_arglist.ps1 twin.</summary>
  [TestFixture]
  [Category('misc')]
  TDLMiscMspSplitArglistTest = class
  strict private
    FWork: string;
    function Fire(const pName: string; const pLines: array of string): TArray<string>;
  public
    /// <summary>Makes the scratch folder.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>THE DEFECT: no finding inside the wrapped CreateProcess call.</summary>
    [Test] procedure NoFindingInSplitArgList;
    /// <summary>POSITIVE CONTROL: assignment packing on line 11 fires.</summary>
    [Test] procedure AssignmentPackingFires;
    /// <summary>POSITIVE CONTROL: call packing on line 12 fires.</summary>
    [Test] procedure CallPackingFires;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.Misc,
  DLT.WorkDir;

function TDLMiscMspSplitArglistTest.Fire(const pName: string; const pLines: array of string): TArray<string>;
begin
  var F: string:= TPath.Combine(FWork, pName);
  TMisc.Put(F, TMisc.Crlf(pLines));
  Result:= nil;
  for var L: string in TDLEngine.Run(['lint', F, '--enable', 'multiple-statements-per-line'], FWork).Both.Split([#10]) do
    if L.Contains('multiple-statements-per-line') then
      Result:= Result + [L.Trim];
end;

procedure TDLMiscMspSplitArglistTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('mspsplit');
end;

procedure TDLMiscMspSplitArglistTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLMiscMspSplitArglistTest.NoFindingInSplitArgList;
begin
  var Hits: TArray<string>:= Fire('ArgList.pas', ['unit ArgList;', '', 'interface', '', 'implementation', '', 'uses',
    '  Winapi.Windows, System.SysUtils;', '', 'function RunTool(const AExeName, AArgs: string): Integer;', 'var',
    '  LStart: TStartupInfo       ;', '  LProc : TProcessInformation;', '  LExe  : string             ;',
    '  LCmd  : string             ;', '  LNul  : THandle            ;', 'begin', '  Result := -1;',
    '  LNul := INVALID_HANDLE_VALUE;', '  try', '    LStart.wShowWindow:= SW_HIDE;',
    '    if LNul <> INVALID_HANDLE_VALUE then', '    begin',
    '      LStart.dwFlags     := LStart.dwFlags or STARTF_USESTDHANDLES;', '      LStart.hStdInput   := LNul;',
    '    end; // if',
    '    if not CreateProcess(PChar(LExe), PChar(LCmd), nil, nil, LNul <> INVALID_HANDLE_VALUE,',
    '                         CREATE_NO_WINDOW, nil, nil, LStart, LProc) then', '      exit;', '  finally',
    '    if LNul <> INVALID_HANDLE_VALUE then', '      CloseHandle(LNul);', '  end;', 'end;', '', 'end.']);
  var Count: Integer:= Length(Hits);
  Assert.AreEqual(0, Count, TMisc.Join(Hits));
end;

procedure TDLMiscMspSplitArglistTest.AssignmentPackingFires;
begin
  var Hits: TArray<string>:= Fire('TruePos1.pas', ['unit TruePos;', '', 'interface', '', 'implementation', '', 'procedure P;',
    'var', '  A, B: Integer;', 'begin', '  A := 1; B := 2;', '  Writeln(A); Writeln(B);', 'end;', '', 'end.']);
  var Found: Boolean:= False;
  for var H: string in Hits do
    if H.Contains(':11:') then  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: expected finding line of the old runner check
      Found:= True;
  Assert.IsTrue(Found, TMisc.Join(Hits));
end;

procedure TDLMiscMspSplitArglistTest.CallPackingFires;
begin
  var Hits: TArray<string>:= Fire('TruePos2.pas', ['unit TruePos;', '', 'interface', '', 'implementation', '', 'procedure P;',
    'var', '  A, B: Integer;', 'begin', '  A := 1; B := 2;', '  Writeln(A); Writeln(B);', 'end;', '', 'end.']);
  var Found: Boolean:= False;
  for var H: string in Hits do
    if H.Contains(':12:') then  // dl:ok magic-literal -- REVIEWED 2026-12-03 DTEST1b: expected finding line of the old runner check
      Found:= True;
  Assert.IsTrue(Found, TMisc.Join(Hits));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLMiscMspSplitArglistTest);

end.
