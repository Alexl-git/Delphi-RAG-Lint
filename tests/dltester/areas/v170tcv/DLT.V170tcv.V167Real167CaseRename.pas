unit DLT.V170tcv.V167Real167CaseRename;

/// <summary>Twin of run_v167_REAL167_case_rename.ps1 (1.67 INTFIX, since fe460376d STORE-CASE): a case-only rename is not a collision with itself. TRenameRefactoring.ConflictReason asked the index for a sibling named like the new name with a NOCASE lookup, so renaming Station_Name to STATION_NAME found the symbol ITSELF and refused with "already exists in the same scope". Cases: C1 the case-only rename plans clean; C2 positive control: a different symbol of that name (Other_Name) is still refused; C3 positive control: the case-variant OTHER_NAME of a different symbol is still refused.</summary>
/// <remarks>Check for check with the runner (3 checks). The runner's DRAGLINT_RENAME_TEST_UNGATED=1 is set for the fixture's lifetime and restored. The plan output is stdout and stderr merged as the runner's 2&gt;&amp;1. Category V170tcv.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_REAL167_case_rename.ps1 twin.</summary>
  [TestFixture]
  [Category('V170tcv')]
  TDLV170tcvV167Real167CaseRenameTest = class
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
    procedure T1Real167CaseRenameCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common;

const
  IdC1 = 'C1 Station_Name -> STATION_NAME plans without "already exists"';
  IdC2 = 'C2 positive control: Station_Name -> Other_Name (a different symbol) is refused';
  IdC3 = 'C3 positive control: Station_Name -> OTHER_NAME (case-variant of a different symbol) is refused';
  UngatedVar = 'DRAGLINT_RENAME_TEST_UNGATED';
  SrcUnit = 'unit uCaseRen;'#10#10'interface'#10#10'const'#10'  Station_Name = 2;'#10'  Other_Name = 3;'#10#10'function Total: Integer;'#10#10
    + 'implementation'#10#10'function Total: Integer;'#10'begin'#10'  Result:= Station_Name + Other_Name;'#10'end;'#10#10'end.'#10;
  SrcDpr = 'program CaseRen;'#10'uses'#10'  uCaseRen in ''uCaseRen.pas'';'#10'begin'#10'end.'#10;

procedure TDLV170tcvV167Real167CaseRenameTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v170tcv-real167');
  SetEnvironmentVariable(UngatedVar, '1');
  try
    Fx.Put('uCaseRen.pas', SrcUnit);
    Fx.Put('CaseRen.dpr', SrcDpr);
    var Db: string:= Fx.P('cr.sqlite');
    TT3.Go(Fx, ['index', '--project', Fx.P('CaseRen.dpr'), '--db', Db]);
    var O1: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'uCaseRen.Station_Name', '--to', 'STATION_NAME', '--plan', '--db', Db]).Both;
    FRec.Add(IdC1, not TRegEx.IsMatch(O1, 'already exists', [roIgnoreCase]) and not TRegEx.IsMatch(O1, 'refused \[', [roIgnoreCase]), O1.Trim);
    var O2: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'uCaseRen.Station_Name', '--to', 'Other_Name', '--plan', '--db', Db]).Both;
    FRec.Add(IdC2, TRegEx.IsMatch(O2, 'already exists', [roIgnoreCase]), O2.Trim);
    var O3: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'uCaseRen.Station_Name', '--to', 'OTHER_NAME', '--plan', '--db', Db]).Both;
    FRec.Add(IdC3, TRegEx.IsMatch(O3, 'already exists', [roIgnoreCase]), O3.Trim);
  finally
    SetEnvironmentVariable(UngatedVar, nil);
    Fx.Free;
  end;
end;

procedure TDLV170tcvV167Real167CaseRenameTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLV170tcvV167Real167CaseRenameTest.T1Real167CaseRenameCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1Real167CaseRenameCheck', [IdC1, IdC2, IdC3]);
  TDUnitX.RegisterTestFixture(TDLV170tcvV167Real167CaseRenameTest);

end.
