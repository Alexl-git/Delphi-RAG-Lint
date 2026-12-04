unit DLT.T2e2.DottedLhsRefKind;

/// <summary>The base of a dotted assignment target (R.K := 1) is a READ, the member is a member-access with the base as receiver, no 'write' row is emitted, and the flow / dead-code rules stay quiet on those lines while four control findings still fire.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (12 Checks -> 12 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_dotted_lhs_ref_kind.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e2')]
  TDLT2fDottedLhsRefKindTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The fixture indexes with exit 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Control: 'Obj := TObj.Create;' base is a write row.</summary>
    [Test] procedure ControlPlainBaseIsWrite;
    /// <summary>R.K := 1: base read, member-access K with receiver R, mode write, no write row.</summary>
    [Test] procedure RecordFieldCase;
    /// <summary>Obj.K := 1: base read, member-access K with receiver Obj, mode write, no write row.</summary>
    [Test] procedure ObjectFieldCase;
    /// <summary>FSet.K := 1: base read, member-access K with receiver FSet, mode write, no write row.</summary>
    [Test] procedure OwnFieldCase;
    /// <summary>R.Inner.K := 1: base read, member Inner with receiver R, no write row.</summary>
    [Test] procedure NestedCase;
    /// <summary>The leaf K of R.Inner.K has receiver R.Inner.</summary>
    [Test] procedure NestedLeafReceiver;
    /// <summary>Control: used-before-assignment fires on UseI(Y).</summary>
    [Test] procedure ControlUsedBeforeAssignmentFires;
    /// <summary>Control: overwrite-before-read fires on the dead X := 1.</summary>
    [Test] procedure ControlOverwriteBeforeReadFires;
    /// <summary>Control: unused-local fires on Unused.</summary>
    [Test] procedure ControlUnusedLocalFires;
    /// <summary>Control: referenced-never-set fires on FNever.</summary>
    [Test] procedure ControlReferencedNeverSetFires;
    /// <summary>No flow / dead-code finding on the dotted-write lines.</summary>
    [Test] procedure QuietLinesHaveNoFindings;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

function LineOf(const pLines: TArray<string>; const pText: string): Integer;
begin
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Trim = pText then
      Exit(I + 1);
  Result:= -1;
end;

function FirstRef(const pDb: string; pLine: Integer): TDLSqlResult;
begin
  Result:= TT2e.Sql(pDb, 'select r.kind, r.name_text, coalesce(r.receiver_text,''<null>'') rcv, coalesce(ma.mode,''<none>'') mode ' +
    'from refs r left join member_accesses ma on ma.ref_id = r.id where r.start_line=' + IntToStr(pLine) +
    ' and r.kind <> ''write-through'' order by r.start_col');
end;

function MemberCase(const pDb: string; const pLines: TArray<string>; const pText, pBase, pMember, pMode: string; out pWhy: string): Boolean;
begin
  var Q: TDLSqlResult:= FirstRef(pDb, LineOf(pLines, pText));
  pWhy:= pText + ': rows=' + IntToStr(Q.RowCount);
  if Q.RowCount < 2 then
    Exit(False);
  if (Q.Cell(0, 'kind') <> 'read') or (Q.Cell(0, 'name_text') <> pBase) or (Q.Cell(0, 'rcv') <> '<null>') then
    Exit(False);
  var MemberRow: Integer:= -1;
  for var I: Integer:= 0 to Q.RowCount - 1 do
    if (Q.Cell(I, 'kind') = 'member-access') and (Q.Cell(I, 'name_text') = pMember) and (MemberRow < 0) then
      MemberRow:= I;
  if (MemberRow < 0) or (Q.Cell(MemberRow, 'rcv') <> pBase) then
    Exit(False);
  if (pMode <> '') and (Q.Cell(MemberRow, 'mode') <> pMode) then
    begin
      pWhy:= pText + ': mode=' + Q.Cell(MemberRow, 'mode');
      Exit(False);
    end;
  for var I: Integer:= 0 to Q.RowCount - 1 do
    if Q.Cell(I, 'kind') = 'write' then
      begin
        pWhy:= pText + ': emitted a write row';
        Exit(False);
      end;
  Result:= True;
end;

procedure TDLT2fDottedLhsRefKindTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('dotlhs');
  var Pas: string:= TPath.Combine(FWork, 'uDotLhs.pas');
  TT2e.Put(Pas, '''
    unit uDotLhs;
    interface
    type
      TInner = record
        K: Integer;
      end;
      TRec = record
        K: Integer;
        Inner: TInner;
      end;
      TObj = class
      private
        FNever: Integer;
        FSet: TRec;
      public
        K: Integer;
        function GetNever: Integer;
        function GetSet: Integer;
      end;
    procedure UseR(const pR: TRec);
    procedure UseO(pO: TObj);
    procedure UseI(pI: Integer);
    procedure RecLocal;
    procedure ObjLocal;
    procedure NestedLocal;
    procedure Controls;
    implementation
    procedure UseR(const pR: TRec);
    begin
      UseI(pR.K);
    end;
    procedure UseO(pO: TObj);
    begin
      UseI(pO.K);
    end;
    procedure UseI(pI: Integer);
    begin
      if pI > 0 then Exit;
    end;
    function TObj.GetNever: Integer;
    begin
      Result := FNever;
    end;
    function TObj.GetSet: Integer;
    begin
      FSet.K := 1;
      Result := FSet.K;
    end;
    procedure RecLocal;
    var
      R: TRec;
    begin
      R.K := 1;
      UseR(R);
    end;
    procedure ObjLocal;
    var
      Obj: TObj;
    begin
      Obj := TObj.Create;
      Obj.K := 1;
      UseO(Obj);
    end;
    procedure NestedLocal;
    var
      R: TRec;
    begin
      R.Inner.K := 1;
      UseR(R);
    end;
    procedure Controls;
    var
      X, Y, Unused: Integer;
    begin
      UseI(Y);
      X := 1;
      X := 2;
      UseI(X);
    end;
    end.
    ''');
  var Lines: TArray<string>:= TFile.ReadAllLines(Pas);
  var Db: string:= TPath.Combine(FWork, 'dotted.sqlite');
  var Ix: TDLRunResult:= TT2e.Eng(['index', FWork, '--db', Db, '--library-db', 'none'], FWork);
  FO.Rec('IndexExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  var Q: TDLSqlResult:= FirstRef(Db, LineOf(Lines, 'Obj := TObj.Create;'));
  FO.Rec('ControlPlainBaseIsWrite', (Q.RowCount > 0) and (Q.Cell(0, 'kind') = 'write') and (Q.Cell(0, 'name_text') = 'Obj'), 'got ' + Q.Cell(0, 'kind') + '/' + Q.Cell(0, 'name_text'));
  var Why: string;
  FO.Rec('RecordFieldCase', MemberCase(Db, Lines, 'R.K := 1;', 'R', 'K', 'write', Why), Why);
  FO.Rec('ObjectFieldCase', MemberCase(Db, Lines, 'Obj.K := 1;', 'Obj', 'K', 'write', Why), Why);
  FO.Rec('OwnFieldCase', MemberCase(Db, Lines, 'FSet.K := 1;', 'FSet', 'K', 'write', Why), Why);
  FO.Rec('NestedCase', MemberCase(Db, Lines, 'R.Inner.K := 1;', 'R', 'Inner', '', Why), Why);
  Q:= FirstRef(Db, LineOf(Lines, 'R.Inner.K := 1;'));
  var Leaf: string:= '<none>';
  for var I: Integer:= Q.RowCount - 1 downto 0 do
    if (Q.Cell(I, 'kind') = 'member-access') and (Q.Cell(I, 'name_text') = 'K') then
      Leaf:= Q.Cell(I, 'rcv');
  FO.Rec('NestedLeafReceiver', Leaf = 'R.Inner', 'leaf receiver=' + Leaf);
  var F: TDLFindings:= TDLJson.Findings(TT2e.Eng(['lint', Pas, '--db', Db, '--json', '--enable',
    'used-before-assignment,overwrite-before-read,referenced-never-set,unused-local']).StdOut);
  FO.Rec('ControlUsedBeforeAssignmentFires', F.Has('used-before-assignment', LineOf(Lines, 'UseI(Y);')), F.Summary);
  FO.Rec('ControlOverwriteBeforeReadFires', F.Has('overwrite-before-read', LineOf(Lines, 'X := 1;')), F.Summary);
  FO.Rec('ControlUnusedLocalFires', F.Has('unused-local', LineOf(Lines, 'X, Y, Unused: Integer;')), F.Summary);
  FO.Rec('ControlReferencedNeverSetFires', F.Has('referenced-never-set', LineOf(Lines, 'FNever: Integer;')), F.Summary);
  var Bad: string:= '';
  for var T: string in ['R.K := 1;', 'UseR(R);', 'Obj := TObj.Create;', 'Obj.K := 1;', 'UseO(Obj);', 'R.Inner.K := 1;', 'FSet.K := 1;', 'FSet: TRec;', 'R: TRec;', 'Obj: TObj;'] do
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Trim = T then
        for var Rule: string in ['used-before-assignment', 'overwrite-before-read', 'referenced-never-set', 'unused-local'] do
          if F.Has(Rule, I + 1) then
            Bad:= Bad + Rule + '@' + IntToStr(I + 1) + ' ';
  FO.Rec('QuietLinesHaveNoFindings', Bad = '', 'findings: ' + Bad);
end;

procedure TDLT2fDottedLhsRefKindTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2fDottedLhsRefKindTest.IndexExitsZero;
begin
  FO.Expect('IndexExitsZero');
end;

procedure TDLT2fDottedLhsRefKindTest.ControlPlainBaseIsWrite;
begin
  FO.Expect('ControlPlainBaseIsWrite');
end;

procedure TDLT2fDottedLhsRefKindTest.RecordFieldCase;
begin
  FO.Expect('RecordFieldCase');
end;

procedure TDLT2fDottedLhsRefKindTest.ObjectFieldCase;
begin
  FO.Expect('ObjectFieldCase');
end;

procedure TDLT2fDottedLhsRefKindTest.OwnFieldCase;
begin
  FO.Expect('OwnFieldCase');
end;

procedure TDLT2fDottedLhsRefKindTest.NestedCase;
begin
  FO.Expect('NestedCase');
end;

procedure TDLT2fDottedLhsRefKindTest.NestedLeafReceiver;
begin
  FO.Expect('NestedLeafReceiver');
end;

procedure TDLT2fDottedLhsRefKindTest.ControlUsedBeforeAssignmentFires;
begin
  FO.Expect('ControlUsedBeforeAssignmentFires');
end;

procedure TDLT2fDottedLhsRefKindTest.ControlOverwriteBeforeReadFires;
begin
  FO.Expect('ControlOverwriteBeforeReadFires');
end;

procedure TDLT2fDottedLhsRefKindTest.ControlUnusedLocalFires;
begin
  FO.Expect('ControlUnusedLocalFires');
end;

procedure TDLT2fDottedLhsRefKindTest.ControlReferencedNeverSetFires;
begin
  FO.Expect('ControlReferencedNeverSetFires');
end;

procedure TDLT2fDottedLhsRefKindTest.QuietLinesHaveNoFindings;
begin
  FO.Expect('QuietLinesHaveNoFindings');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2fDottedLhsRefKindTest);

end.
