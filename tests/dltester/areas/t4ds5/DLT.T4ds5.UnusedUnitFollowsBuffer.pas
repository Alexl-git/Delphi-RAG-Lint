unit DLT.T4ds5.UnusedUnitFollowsBuffer;

/// <summary>Twin of run_unused_unit_follows_buffer.ps1: unused-unit-in-uses follows the editor BUFFER in a single-file lint (--stand-in-for): an import commented out in the buffer is not reported although the index still lists it, the import still in the buffer is, and when the buffer pushes the uses clause down three lines the finding moves to the buffer line (10, indexed 7).</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). Spawned engine; fixture and the two buffer variants written in Delphi. Category t4ds5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_unused_unit_follows_buffer.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds5')]
  TDLT4ds5UnusedUnitFollowsBufferTest = class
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
    procedure T1UnusedUnitFollowsBufferCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4ds5.Common,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions;

const
  IDS: array[0..4] of string = (
    'fixture indexed',
    'P1 premise: both unused imports are reported for the unedited unit',
    'B1 an import commented out in the BUFFER is not reported (index still lists it)',
    'B2 CONTROL: the import still in the buffer IS reported',
    'L1 the finding follows the BUFFER line, not the indexed one');
  BUFFER_LINE = 10;

type
  TUnusedAt = record
    UnitName: string;
    Line: Integer;
  end;

function UnusedIn(pFx: TC4Fx; const pBuffer, pMain, pDb: string): TArray<TUnusedAt>;
begin
  Result:= nil;
  var Arr: TJSONArray:= TT5.JsonArray(pFx, ['lint', pBuffer, '--stand-in-for', pMain, '--db', pDb, '--rule', 'unused-unit-in-uses', '--json']);
  try
    if Arr = nil then
      Exit;
    for var E: TJSONValue in Arr do
      if TT5.Str(E, 'rule') = 'unused-unit-in-uses' then
      begin
        var R: TUnusedAt;
        R.UnitName:= TRegEx.Replace(TT5.Str(E, 'message'), '^Unit ''([^'']+)''.*', '$1', [roSingleLine]);
        R.Line:= StrToIntDef(TT5.Str(E, 'start_line'), 0);
        Result:= Result + [R];
      end;
  finally
    Arr.Free;
  end;
end;

function CountOf(const pRows: TArray<TUnusedAt>; const pName: string): Integer;
begin
  Result:= 0;
  for var R: TUnusedAt in pRows do
    if SameText(R.UnitName, pName) then
      Inc(Result);
end;

function Show(const pRows: TArray<TUnusedAt>): string;
begin
  Result:= '';
  for var R: TUnusedAt in pRows do
    Result:= Result + (if Result = '' then '' else ', ') + R.UnitName + '@' + IntToStr(R.Line);
end;

procedure TDLT4ds5UnusedUnitFollowsBufferTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds5unusedunitfo');
  try
    TT5.Put(Fx, 'src\uUbDeadA.pas', TT5.Src(['unit uUbDeadA;', 'interface', 'type', '  TUbA = class', '  end;', 'implementation', 'end.']));
    TT5.Put(Fx, 'src\uUbDeadB.pas', TT5.Src(['unit uUbDeadB;', 'interface', 'type', '  TUbB = class', '  end;', 'implementation', 'end.']));
    var MainText: string:= TT5.Src(['unit uUbMain;', '', 'interface', '', 'uses', '  uUbDeadA,', '  uUbDeadB;', '', 'type', '  TUbMain = class',
      '  end;', '', 'implementation', '', 'end.']);
    var Main: string:= Fx.P('src\uUbMain.pas');
    TT5.Put(Fx, 'src\uUbMain.pas', MainText);
    TT5.Put(Fx, 'src\App.dpr', TT5.Src(['program App;', 'uses', '  uUbMain in ''uUbMain.pas'',', '  uUbDeadA in ''uUbDeadA.pas'',',
      '  uUbDeadB in ''uUbDeadB.pas'';', 'begin', 'end.']));
    var Db: string:= Fx.P('ub.sqlite');
    TT5.Both(Fx, ['index', '--project', Fx.P('src\App.dpr'), '--db', Db]);
    FRec.Add(IDS[0], TFile.Exists(Db));
    var Base: TArray<TUnusedAt>:= UnusedIn(Fx, Main, Main, Db);
    FRec.Add(IDS[1], (CountOf(Base, 'uUbDeadA') = 1) and (CountOf(Base, 'uUbDeadB') = 1), 'got: ' + Show(Base));
    var Buf1: string:= Fx.P('drag-lint-live-1.pas');
    TT5.Put(Fx, 'drag-lint-live-1.pas', MainText.Replace('  uUbDeadA,', '  //uUbDeadA,'));
    var R1: TArray<TUnusedAt>:= UnusedIn(Fx, Buf1, Main, Db);
    FRec.Add(IDS[2], CountOf(R1, 'uUbDeadA') = 0, 'got: ' + Show(R1));
    FRec.Add(IDS[3], CountOf(R1, 'uUbDeadB') = 1, 'got: ' + Show(R1));
    var Buf2: string:= Fx.P('drag-lint-live-2.pas');
    TT5.Put(Fx, 'drag-lint-live-2.pas', TRegEx.Replace(MainText, 'interface', 'interface'#10#10'// added'#10, [roIgnoreCase]));
    var R2: TArray<TUnusedAt>:= UnusedIn(Fx, Buf2, Main, Db);
    var Line: Integer:= 0;
    for var R: TUnusedAt in R2 do
      if SameText(R.UnitName, 'uUbDeadB') then
        Line:= R.Line;
    FRec.Add(IDS[4], (CountOf(R2, 'uUbDeadB') = 1) and (Line = BUFFER_LINE), 'got line: ' + IntToStr(Line) + ' (indexed: 7)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds5UnusedUnitFollowsBufferTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds5UnusedUnitFollowsBufferTest.T1UnusedUnitFollowsBufferCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnusedUnitFollowsBufferCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds5UnusedUnitFollowsBufferTest);

end.